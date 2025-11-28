public with sharing class LoginHistoryExportBatch implements Database.Batchable<sObject>, Database.Stateful {
    // Filters passed from controller
    private Date selectedDate;
    private String recordFilter;
    private String stateFilter;
    
    // Accumulators used across execute() chunks (stateful)
    private Map<Id, LoginHistory> globalLatest = new Map<Id, LoginHistory>();
    private List<LoginHistory> globalAllRecords = new List<LoginHistory>();  
    private Set<Id> allUserIds = new Set<Id>();                              
    
    // CSV header line (can add more header lines if needed)
    private List<String> csvLines = new List<String>();
    
    // Constructor
    public LoginHistoryExportBatch(Date selectedDate, String recordFilter, String stateFilter) {
        this.selectedDate = selectedDate;
        this.recordFilter = (recordFilter == null) ? 'AllRecords' : recordFilter;
        this.stateFilter = (stateFilter == null) ? 'All' : stateFilter;
        
        // Add CSV header
        csvLines.add('"Row","UserId","LoginTime","UserName","CommunityNickname","SourceIp","Application","Latitude","Longitude","City","PostalCode","State"');
    }
    
    // Build the QueryLocator based on filters
    public Database.QueryLocator start(Database.BatchableContext bc) {
        try {
            // Convert single date to DateTime range
            DateTime startDateTime = DateTime.newInstance(selectedDate.year(), selectedDate.month(), selectedDate.day());
            DateTime endDateTime = DateTime.newInstance(selectedDate.year(), selectedDate.month(), selectedDate.day(), 23, 59, 59);
            
            List<String> whereClauses = new List<String>();
            
            whereClauses.add('LoginGeo.Latitude != null');
            whereClauses.add('LoginGeo.Longitude != null');
            whereClauses.add('UserId IN (SELECT Id FROM User WHERE IsPartner = true)');
            
            // Add single date range filter
            whereClauses.add('LoginTime >= :startDateTime AND LoginTime <= :endDateTime');
            
            if (this.stateFilter != 'All' && String.isNotBlank(this.stateFilter)) {
                whereClauses.add('LoginGeo.Subdivision = \'' + String.escapeSingleQuotes(this.stateFilter) + '\'');
            }
            
            String whereClause = whereClauses.isEmpty() ? '' : ' WHERE ' + String.join(whereClauses, ' AND ');
            String query = 'SELECT Id, UserId, LoginTime, SourceIp, Application, ' +
                'LoginGeo.Latitude, LoginGeo.Longitude, LoginGeo.City, LoginGeo.PostalCode, LoginGeo.Subdivision ' +
                'FROM LoginHistory' + whereClause + ' ORDER BY LoginTime DESC';
            
            System.debug('LoginHistoryExportBatch.start - query: ' + query);
            // ✅ In tests, keep result ≤ batch size so only 1 chunk runs
            if (Test.isRunningTest()) {
                query += ' LIMIT 200';
            }
            return Database.getQueryLocator(query);
            
        } catch (Exception e) {
            System.debug('Error in batch start: ' + e.getMessage());
            throw new AuraHandledException('Error starting export batch: ' + e.getMessage());
        }
    }
    
    // Process each chunk
    public void execute(Database.BatchableContext bc, List<LoginHistory> scope) {
        
        if (scope == null || scope.isEmpty()) return;
        
        if (this.recordFilter == 'UniqueRecords') {
            // keep the latest LoginHistory per UserId
            for (LoginHistory lh : scope) {
                if (lh.UserId == null) continue;
                LoginHistory existing = globalLatest.get(lh.UserId);
                if (existing == null) {
                    globalLatest.put(lh.UserId, lh);
                } else {
                    // compare LoginTime; keep the later one
                    if (lh.LoginTime != null && (existing.LoginTime == null || lh.LoginTime > existing.LoginTime)) {
                        globalLatest.put(lh.UserId, lh);
                    }
                }
                allUserIds.add(lh.UserId);
            }
        } else {
            // collect all records
            for (LoginHistory lh : scope) {
                globalAllRecords.add(lh);
                if (lh.UserId != null) allUserIds.add(lh.UserId);
            }
        }
    }
    
    // finish: build CSV and email it
    public void finish(Database.BatchableContext bc) {
        try {
            // Query users once
            Map<Id, User> userMap = new Map<Id, User>();
            if (!allUserIds.isEmpty()) {
                for (User u : [SELECT Id, Name, CommunityNickname FROM User WHERE Id IN :allUserIds]) { 
                    userMap.put(u.Id, u);
                }
            }
            
            List<String> dataLines = new List<String>();
            Integer rowCounter = 1;
            
            if (this.recordFilter == 'UniqueRecords') {
                List<LoginHistory> uniques = new List<LoginHistory>();
                uniques.addAll(globalLatest.values());
                List<LoginHistoryComparableWrapper> wrappers = new List<LoginHistoryComparableWrapper>();
                for (LoginHistory lh : uniques) wrappers.add(new LoginHistoryComparableWrapper(lh));
                wrappers.sort();
                for (Integer i = wrappers.size() - 1; i >= 0; i--) { 
                    LoginHistory lh = wrappers[i].lh; 
                    User user = userMap.get(lh.UserId); 
                    dataLines.add(buildCsvLine(rowCounter++, lh, user));
                }
                
            } else {
                // For AllRecords: the QueryLocator used ORDER BY LoginTime DESC, and we appended records in that order,
                // so globalAllRecords should already be in descending order. Still, we will sort to be safe.
                List<LoginHistoryComparableWrapper> wrappers = new List<LoginHistoryComparableWrapper>();
                for (LoginHistory lh : globalAllRecords) wrappers.add(new LoginHistoryComparableWrapper(lh));
                wrappers.sort();
                for (Integer i = wrappers.size() - 1; i >= 0; i--) {
                    LoginHistory lh = wrappers[i].lh;
                    User user = userMap.get(lh.UserId);
                    dataLines.add(buildCsvLine(rowCounter++, lh, user));
                }
            }
            
            // Join header + data
            String csvContent = String.join(csvLines, '\n') + '\n' + String.join(dataLines, '\n');
            
            // Build attachment & send email
            Messaging.EmailFileAttachment attach = new Messaging.EmailFileAttachment();
            String safeDate = selectedDate != null ? String.valueOf(selectedDate).replace('-', '') : 'All';
            String safeRecordFilter = recordFilter != null ? recordFilter.replace(' ', '_') : 'All';
            String safeState = stateFilter != null ? stateFilter.replace(' ', '_') : 'All';
            
            String fileName = 'LoginHistory_' + safeDate + '_' + safeRecordFilter + '_' + safeState + '.csv';
            attach.setFileName(fileName);
            attach.setBody(Blob.valueOf(csvContent));
            attach.setContentType('text/csv');
            
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            mail.setSubject('Login History CSV Export: ' + selectedDate);
            
            String emailBody = 'Login History Export Completed Successfully.\n\n';
            emailBody += 'Date: ' + selectedDate + '\n';
            emailBody += 'Record Filter: ' + (recordFilter == 'UniqueRecords' ? 'Unique Records' : 'All Records') + '\n';
            emailBody += 'State Filter: ' + (stateFilter == 'All' ? 'All States' : stateFilter) + '\n';
            emailBody += 'Total Records: ' + dataLines.size() + '\n\n';
            emailBody += 'The CSV file is attached to this email.';
            
            mail.setPlainTextBody(emailBody);
            
            // Send to current user
            mail.setToAddresses(new String[] { 'jaanavi.cloud@gmail.com' });
            mail.setFileAttachments(new Messaging.EmailFileAttachment[] { attach });
            
            // Check email limits before sending
            if (Limits.getEmailInvocations() < Limits.getLimitEmailInvocations()) {
                Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });
                System.debug('LoginHistoryExportBatch.finish - email sent, rows: ' + dataLines.size());
            } else {
                System.debug('Email limit reached, could not send notification');
            }
            
        } catch (Exception e) {
            System.debug('LoginHistoryExportBatch.finish - ERROR: ' + e.getMessage() + '\n' + e.getStackTraceString());
        }
    }
    
    // Helper: build CSV line safely (escape quotes)
    public String buildCsvLine(Integer rowNumber, LoginHistory lh, User user) {
        String userName = (user != null && user.Name != null) ? user.Name.replace('"', '""') : 'Unknown';
        String communityNickname = (user != null && user.CommunityNickname != null) ? user.CommunityNickname.replace('"', '""') : 'Unknown';
        String loginTime = (lh.LoginTime != null) ? lh.LoginTime.format('dd-MM-yyyy HH:mm:ss', 'Asia/Kolkata') : 'N/A';
        String latitude = (lh.LoginGeo != null && lh.LoginGeo.Latitude != null) ? String.valueOf(lh.LoginGeo.Latitude) : '';
        String longitude = (lh.LoginGeo != null && lh.LoginGeo.Longitude != null) ? String.valueOf(lh.LoginGeo.Longitude) : '';
        String city = (lh.LoginGeo != null && lh.LoginGeo.City != null) ? lh.LoginGeo.City.replace('"', '""') : '';
        String postalCode = (lh.LoginGeo != null && lh.LoginGeo.PostalCode != null) ? lh.LoginGeo.PostalCode.replace('"', '""') : '';
        String state = (lh.LoginGeo != null && lh.LoginGeo.Subdivision != null) ? lh.LoginGeo.Subdivision.replace('"', '""') : '';
        
        String line = '"' + rowNumber + '","' + (lh.UserId != null ? lh.UserId : '') + '","' + loginTime + '","' + userName + '","' + communityNickname + '","' + (lh.SourceIp != null ? lh.SourceIp.replace('"','""') : '') + '","' +(lh.Application != null ? lh.Application.replace('"','""') : '') + '","' + latitude + '","' + longitude + '","' +city + '","' + postalCode + '","' + state + '"';
        return line;
    }
    
    // Wrapper implementing Comparable so we can sort by LoginTime
    public class LoginHistoryComparableWrapper implements Comparable {
        public LoginHistory lh;
        public LoginHistoryComparableWrapper(LoginHistory lh) { 
            this.lh = lh;
        }
        // Ascending compare; after .sort() we'll iterate reverse to get descending
        public Integer compareTo(Object compareTo) { 
            LoginHistoryComparableWrapper other = (LoginHistoryComparableWrapper) compareTo; 
            Datetime a = this.lh != null ? this.lh.LoginTime : null; 
            Datetime b = other.lh != null ? other.lh.LoginTime : null; 
            if (a == null && b == null) return 0; 
            if (a == null) return -1;
            if (b == null) return 1; 
            if (a > b) return 1; 
            if (a < b) return -1; 
            return 0;
        }
    }
}