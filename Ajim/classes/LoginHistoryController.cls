public with sharing class LoginHistoryController {
    @AuraEnabled(cacheable=true)
    public static HistoryResponse getLoginHistories(String selectedDate, String recordFilter, String stateFilter, Integer pageSize, Integer pageNumber, String sortField, String sortDirection) {
        try {
            // Validate inputs
            if (pageSize <= 0 || pageNumber <= 0) {
                throw new AuraHandledException('Invalid page size or page number');
            }
            if (!new Set<String>{'ASC', 'DESC'}.contains(sortDirection.toUpperCase())) { 
                throw new AuraHandledException('Invalid sort direction');
            }
            if (String.isBlank(sortField)) { 
                sortField = 'LoginTime';
            }
            
            // Parse single date and convert to DateTime for proper filtering
            DateTime startDateTime;
            DateTime endDateTime;
            
            if (String.isNotBlank(selectedDate)) {
                Date dateObj = Date.valueOf(selectedDate);
                startDateTime = DateTime.newInstance(dateObj.year(), dateObj.month(), dateObj.day());
                endDateTime = DateTime.newInstance(dateObj.year(), dateObj.month(), dateObj.day(), 23, 59, 59);
            } else {
                Date today = Date.today();
                startDateTime = DateTime.newInstance(today.year(), today.month(), today.day());
                endDateTime = DateTime.newInstance(today.year(), today.month(), today.day(), 23, 59, 59);
            }
            
            // Build WHERE clauses
            List<String> whereClauses = new List<String>();
            whereClauses.add('LoginGeo.Latitude != null');
            whereClauses.add('LoginGeo.Longitude != null');
            whereClauses.add('UserId IN (SELECT Id FROM User WHERE IsPartner = true)');
            
            // Add single date filter using DateTime
            whereClauses.add('LoginTime >= :startDateTime AND LoginTime <= :endDateTime');
            
            if (stateFilter != 'All' && !String.isBlank(stateFilter)) {
                whereClauses.add('LoginGeo.Subdivision = :stateFilter');
            }
            
            String whereClause = whereClauses.isEmpty() ? '' : ' WHERE ' + String.join(whereClauses, ' AND ');
            
            // Count total records
            String countQuery = 'SELECT COUNT() FROM LoginHistory' + whereClause;
            Map<String, Object> countBindings = new Map<String, Object>{
                'startDateTime' => startDateTime,
                'endDateTime' => endDateTime
            };
            if (stateFilter != 'All' && !String.isBlank(stateFilter)) {
                countBindings.put('stateFilter', stateFilter);
            }
            Integer totalLogins = Database.countQueryWithBinds(countQuery, countBindings, AccessLevel.USER_MODE);
            
            // Count unique users using aggregate query
            String uniqueUsersQuery = 'SELECT COUNT_DISTINCT(UserId) uniqueUsers FROM LoginHistory' + whereClause;
            List<AggregateResult> uniqueUsersResult = Database.queryWithBinds(uniqueUsersQuery, countBindings, AccessLevel.USER_MODE);
            Integer totalUniqueUsers = (Integer) uniqueUsersResult[0].get('uniqueUsers');
            
            List<LoginHistoryWrapper> result = new List<LoginHistoryWrapper>();
            Integer offset = (pageNumber - 1) * pageSize;
            
            // Check for OFFSET limit
            if (offset > 2000) { 
                throw new AuraHandledException('Cannot paginate beyond 2000 records using OFFSET. Use filters to reduce the data size or download the full dataset.');
            }
            
            // Sanitize sortField to prevent SOQL injection
            Set<String> validSortFields = new Set<String>{
                'LoginTime', 'User.Name', 'User.CommunityNickname', 'SourceIp', 'Application',
                'LoginGeo.Latitude', 'LoginGeo.Longitude', 'LoginGeo.City', 'LoginGeo.PostalCode', 'LoginGeo.Subdivision'
            };
            if (!validSortFields.contains(sortField)) {
                sortField = 'LoginTime'; 
            }
            
            // Prepare query bindings
            Map<String, Object> queryBindings = new Map<String, Object>{
                'pageSize' => pageSize,
                'offset' => offset,
                'startDateTime' => startDateTime,
                'endDateTime' => endDateTime
            };
            if (stateFilter != 'All' && !String.isBlank(stateFilter)) {
                queryBindings.put('stateFilter', stateFilter);
            }
            
            // Fetch User data separately
            String userIdQuery = 'SELECT UserId FROM LoginHistory' + whereClause + ' LIMIT :pageSize OFFSET :offset';
            List<LoginHistory> userIdRecords = Database.queryWithBinds(userIdQuery, queryBindings, AccessLevel.USER_MODE);
            Set<Id> userIds = new Set<Id>();
            for (LoginHistory lh : userIdRecords) { 
                userIds.add(lh.UserId);
            }
            Map<Id, User> userMap = new Map<Id, User>([
                SELECT Id, Name, CommunityNickname 
                FROM User 
                WHERE Id IN :userIds
                WITH USER_MODE
            ]);
            
            if (recordFilter == 'UniqueRecords') {
                // Aggregate query to get latest login time per user
                String aggQuery = 'SELECT UserId, MAX(LoginTime) maxTime FROM LoginHistory' + whereClause +
                    ' GROUP BY UserId ORDER BY MAX(LoginTime) ' + sortDirection + ' LIMIT :pageSize OFFSET :offset';
                System.debug('Executing aggregate query: ' + aggQuery + ' with bindings: ' + queryBindings);
                List<AggregateResult> aggResults = Database.queryWithBinds(aggQuery, queryBindings, AccessLevel.USER_MODE);
                
                // Collect UserIds and their latest login times
                Map<Id, Datetime> userToMaxTime = new Map<Id, Datetime>();
                for (AggregateResult agg : aggResults) { 
                    Id userId = (Id) agg.get('UserId'); 
                    Datetime maxTime = (Datetime) agg.get('maxTime'); 
                    userToMaxTime.put(userId, maxTime);
                }
                
                // Query detailed records for the latest logins
                if (!userToMaxTime.isEmpty()) { 
                    String detailQuery = 'SELECT Id, SourceIp, Application, LoginGeo.Latitude, LoginGeo.Longitude, UserId, ' +
                        'LoginGeo.City, LoginGeo.PostalCode, LoginGeo.Subdivision, LoginTime ' +
                        'FROM LoginHistory WHERE UserId IN :userIds AND LoginTime IN :maxTimes' + 
                        (whereClause != '' ? ' AND ' + whereClause.removeStart(' WHERE ') : '') +
                        ' ORDER BY ' + sortField + ' ' + sortDirection;
                    queryBindings.put('userIds', userToMaxTime.keySet());
                    queryBindings.put('maxTimes', userToMaxTime.values());
                    System.debug('Executing detail query: ' + detailQuery + ' with bindings: ' + queryBindings);
                    List<LoginHistory> histories = Database.queryWithBinds(detailQuery, queryBindings, AccessLevel.USER_MODE);
                    
                    // Build result
                    for (LoginHistory lh : histories) {
                        User user = userMap.get(lh.UserId);
                        result.add(new LoginHistoryWrapper(lh, user?.Name ?? 'Unknown', user?.CommunityNickname ?? 'Unknown'));
                    }
                }
            } else {
                // Query for all records with pagination
                String query = 'SELECT Id, SourceIp, Application, LoginGeo.Latitude, LoginGeo.Longitude, UserId, ' +
                    'LoginGeo.City, LoginGeo.PostalCode, LoginGeo.Subdivision, LoginTime ' +
                    'FROM LoginHistory' + whereClause +
                    ' ORDER BY ' + sortField + ' ' + sortDirection + ' LIMIT :pageSize OFFSET :offset';
                System.debug('Executing query: ' + query + ' with bindings: ' + queryBindings);
                List<LoginHistory> histories = Database.queryWithBinds(query, queryBindings, AccessLevel.USER_MODE);
                
                // Build result
                for (LoginHistory lh : histories) { 
                    User user = userMap.get(lh.UserId); 
                    result.add(new LoginHistoryWrapper(lh, user?.Name ?? 'Unknown', user?.CommunityNickname ?? 'Unknown'));
                }
            }
            
            HistoryResponse response = new HistoryResponse();
            response.records = result;
            response.totalLogins = totalLogins;
            response.totalUniqueUsers = totalUniqueUsers;
            return response;
        } catch (Exception e) {
            System.debug('Error in getLoginHistories: ' + e.getMessage() + ', Stack Trace: ' + e.getStackTraceString());
            throw new AuraHandledException('Error fetching login histories: ' + e.getMessage());
        }
    }
    
    @AuraEnabled
    public static Id startExport(String selectedDate, String recordFilter, String stateFilter) {
        try {
            // Parse single date
            Date dateObj = String.isNotBlank(selectedDate) ? Date.valueOf(selectedDate) : Date.today();
            
            LoginHistoryExportBatch batch = new LoginHistoryExportBatch(dateObj, recordFilter, stateFilter);
            return Database.executeBatch(batch, 200);
        } catch (Exception e) {
            throw new AuraHandledException('Error starting export: ' + e.getMessage());
        }
    }
    
    public class HistoryResponse {
        @AuraEnabled public List<LoginHistoryWrapper> records;
        @AuraEnabled public Integer totalLogins;
        @AuraEnabled public Integer totalUniqueUsers;
    }
    
    public class LoginHistoryWrapper {
        @AuraEnabled public String Id;
        @AuraEnabled public Datetime LoginTime;
        @AuraEnabled public String UserName;
        @AuraEnabled public String CommunityNickname;
        @AuraEnabled public String UserId;
        @AuraEnabled public String SourceIp;
        @AuraEnabled public String Application;
        @AuraEnabled public Decimal LoginGeoLatitude;
        @AuraEnabled public Decimal LoginGeoLongitude;
        @AuraEnabled public String LoginGeoCity;
        @AuraEnabled public String LoginGeoPostalCode;
        @AuraEnabled public String State;
        
        public LoginHistoryWrapper(LoginHistory lh, String userName, String communityNickname) {
            this.Id = lh.Id;
            this.LoginTime = lh.LoginTime;
            this.UserName = userName;
            this.CommunityNickname = communityNickname;
            this.UserId = lh.UserId;
            this.SourceIp = lh.SourceIp;
            this.Application = lh.Application;
            this.LoginGeoLatitude = lh.LoginGeo?.Latitude;
            this.LoginGeoLongitude = lh.LoginGeo?.Longitude;
            this.LoginGeoCity = lh.LoginGeo?.City ?? '';
            this.LoginGeoPostalCode = lh.LoginGeo?.PostalCode ?? '';
            this.State = lh.LoginGeo?.Subdivision ?? '';
        }
    }
    
    @AuraEnabled(cacheable=true)
    public static List<String> getAvailableStates() {
        List<String> states = new List<String>{'All'};
        for (Scholarship_Available_States__mdt record : [SELECT State_Name__c FROM Scholarship_Available_States__mdt ORDER BY State_Name__c]) {
            states.add(record.State_Name__c);
        }
        return states;
    }
}