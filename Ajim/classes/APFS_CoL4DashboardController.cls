public without sharing class APFS_CoL4DashboardController {

    @AuraEnabled(cacheable=true)
    public static List<String> getUniqueStates(List<String> districtNames) {
        try {
            Set<String> uniqueStates = new Set<String>();
            if (districtNames == null || districtNames.isEmpty()) return new List<String>();

            List<Zone_District__c> districts = [
                SELECT State__c
                FROM Zone_District__c
                WHERE Name IN :districtNames
                AND State__c != null
            ];

            for (Zone_District__c district : districts) {
                uniqueStates.add(district.State__c);
            }
            System.debug('Unique states retrieved: ' + uniqueStates);
            return new List<String>(uniqueStates);
        } catch (Exception e) {
            System.debug('Error in getUniqueStates: ' + e.getMessage() + '\n' + e.getStackTraceString());
            throw new AuraHandledException('Error retrieving states: ' + e.getMessage());
        }
    }

    // =====================================================================
    // L4 PERFORMANCE - Aggregated counts (table) by date
    // Structure: Map<State, Map<District, List<{createdDate, status, count}>>>
    // Includes: Submitted, Unassigned, To Be Reviewed, On Hold, On Hold L1/L2/L3/L4,
    // Not Selected, VCL1/VCL2/VCL3 Cleared, Escalate to L2/L3, Offer Letter Approved,
    // Ready For Disbursal, Invalid Bank Details
    // =====================================================================
    @AuraEnabled(cacheable=true)
    public static Map<String, Map<String, List<Map<String, Object>>>> getL4Performance(
            List<String> selectedStates, Date startDate, Date endDate) {

        Map<String, Map<String, List<Map<String, Object>>>> result =
            new Map<String, Map<String, List<Map<String, Object>>>>();

        // Normalize selected states
        List<String> normalizedStates = new List<String>();
        if (selectedStates == null || selectedStates.isEmpty()) return result;
        for (String state : selectedStates) {
            if (String.isNotBlank(state)) normalizedStates.add(state.toUpperCase().trim());
        }
        if (normalizedStates.isEmpty()) return result;

        // Fetch districts for given states
        Map<String, List<String>> stateDistricts = new Map<String, List<String>>();
        for (Zone_District__c zd : [
            SELECT State__c, Name
            FROM Zone_District__c
            WHERE State__c IN :normalizedStates
        ]) {
            String upperState = zd.State__c?.toUpperCase();
            String upperDistrict = zd.Name?.toUpperCase();
            if (String.isNotBlank(upperState) && String.isNotBlank(upperDistrict)) {
                if (!stateDistricts.containsKey(upperState)) stateDistricts.put(upperState, new List<String>());
                stateDistricts.get(upperState).add(upperDistrict);
            }
        }

        // Flatten all districts
        Set<String> allDistricts = new Set<String>();
        for (List<String> dl : stateDistricts.values()) allDistricts.addAll(dl);
        if (allDistricts.isEmpty()) return result;

        // Aggregated nested map: state -> district -> date -> status -> count
        Map<String, Map<String, Map<String, Map<String, Integer>>>> aggregated =
            new Map<String, Map<String, Map<String, Map<String, Integer>>>>();

        // Build base query
        String baseQuery =
            'SELECT Id, Application_Internal_Status__c, Application_External_Status__c, Assigned_To__c, ' +
            'Class_12_Exam_Centre_State__c, Class_Twelve_Exam_Centre_District__c, CreatedDate, ' +
            '(SELECT Id FROM Bank_Document_Checks__r WHERE Extracted_Bank_Status__c != \'Transaction Approved\') ' +
            'FROM Application__c ' +
            'WHERE Class_12_Exam_Centre_State__c IN :normalizedStates ' +
            'AND Class_Twelve_Exam_Centre_District__c IN :allDistricts';

        if (startDate != null) baseQuery += ' AND CreatedDate >= :startDate';
        if (endDate != null) baseQuery += ' AND CreatedDate <= :endDate';

        System.debug('getL4Performance - Query: ' + baseQuery);

        // First pass: collect owner ids for On Hold apps to resolve profiles
        Set<Id> ownerIds = new Set<Id>();
        for (Application__c a : Database.query(baseQuery)) { if (a.Application_Internal_Status__c == 'On Hold' && a.Assigned_To__c != null) ownerIds.add(a.Assigned_To__c);
        }

        Map<Id, String> ownerIdToProfile = new Map<Id, String>();
        if (!ownerIds.isEmpty()) { for (User u : [SELECT Id, Profile.Name FROM User WHERE Id IN :ownerIds]) { ownerIdToProfile.put(u.Id, u.Profile.Name);
            }
        }

        // Profile -> column mapping (only L1-L3)
        Map<String, String> profileToColumn = new Map<String, String>{
            'SST L1 Profile' => 'On Hold L1',
            'SST L2 Profile' => 'On Hold L2',
            'SST L3 Profile' => 'On Hold L3'
        };

        // Second pass: aggregation
        for (Application__c app : Database.query(baseQuery)) {
            String state = app.Class_12_Exam_Centre_State__c?.toUpperCase();
            String district = app.Class_Twelve_Exam_Centre_District__c?.toUpperCase();
            Date created = app.CreatedDate != null ? app.CreatedDate.date() : null;
            if (String.isBlank(state) || String.isBlank(district) || created == null) continue;

            // init nested maps
            if (!aggregated.containsKey(state)) aggregated.put(state, new Map<String, Map<String, Map<String, Integer>>>());
            if (!aggregated.get(state).containsKey(district)) aggregated.get(state).put(district, new Map<String, Map<String, Integer>>());
            String dateKey = String.valueOf(created);
            if (!aggregated.get(state).get(district).containsKey(dateKey)) aggregated.get(state).get(district).put(dateKey, new Map<String, Integer>());
            Map<String, Integer> counts = aggregated.get(state).get(district).get(dateKey);

            String internal = app.Application_Internal_Status__c;
            String external = app.Application_External_Status__c;
            Id assignedTo = app.Assigned_To__c;

            Integer cur;
            // Submitted (external)
            if (external == 'Submitted') {
                cur = counts.containsKey('Submitted') ? counts.get('Submitted') : 0;
                counts.put('Submitted', cur + 1);
            }
            // Unassigned
            if (internal == 'Submitted' && external == 'Submitted' && assignedTo == null) {
                cur = counts.containsKey('Unassigned') ? counts.get('Unassigned') : 0;
                counts.put('Unassigned', cur + 1);
            }
            // To Be Reviewed
            if (internal == 'To Be Reviewed') {
                cur = counts.containsKey('To Be Reviewed') ? counts.get('To Be Reviewed') : 0;
                counts.put('To Be Reviewed', cur + 1);
            }
            // On Hold (base)
            if (internal == 'On Hold') {
                cur = counts.containsKey('On Hold') ? counts.get('On Hold') : 0;
                counts.put('On Hold', cur + 1);
            }
            // On Hold by profile (L1-L3 only)
            if (internal == 'On Hold' && assignedTo != null) {
                String prof = ownerIdToProfile.get(assignedTo);
                if (String.isNotBlank(prof) && profileToColumn.containsKey(prof)) {
                    String col = profileToColumn.get(prof);
                    cur = counts.containsKey(col) ? counts.get(col) : 0;
                    counts.put(col, cur + 1);
                }
            }
            // Not Selected
            if (internal == 'Not Selected') {
                cur = counts.containsKey('Not Selected') ? counts.get('Not Selected') : 0;
                counts.put('Not Selected', cur + 1);
            }
            // VCL1 Cleared
            if (internal == 'L1 Verification Cleared') {
                cur = counts.containsKey('VCL1 Cleared') ? counts.get('VCL1 Cleared') : 0;
                counts.put('VCL1 Cleared', cur + 1);
            }
            // VCL2 Cleared
            if (internal == 'L2 Verification Cleared') {
                cur = counts.containsKey('VCL2 Cleared') ? counts.get('VCL2 Cleared') : 0;
                counts.put('VCL2 Cleared', cur + 1);
            }
            // VCL3 Cleared
            if (internal == 'L3 Verification Cleared') {
                cur = counts.containsKey('VCL3 Cleared') ? counts.get('VCL3 Cleared') : 0;
                counts.put('VCL3 Cleared', cur + 1);
            }
            // 10. L1 Escalated
            if (internal == 'L1 Escalated') {
                cur = counts.containsKey('L1 Escalated') ? counts.get('L1 Escalated') : 0;
                counts.put('L1 Escalated', cur + 1);
            }

            // 11. L2 Escalated
            if (internal == 'L2 Escalated') {
                cur = counts.containsKey('L2 Escalated') ? counts.get('L2 Escalated') : 0;
                counts.put('L2 Escalated', cur + 1);
            }
            // Offer Letter Approved
            if (internal == 'Offer Letter Approved') {
                cur = counts.containsKey('Offer Letter Approved') ? counts.get('Offer Letter Approved') : 0;
                counts.put('Offer Letter Approved', cur + 1);
            }
            // Ready For Disbursal
            if (internal == 'Ready For Disbursal') {
                cur = counts.containsKey('Ready For Disbursal') ? counts.get('Ready For Disbursal') : 0;
                counts.put('Ready For Disbursal', cur + 1);
            }
            // Invalid Bank Details (subquery)
            if (app.Bank_Document_Checks__r != null && !app.Bank_Document_Checks__r.isEmpty()) {
                cur = counts.containsKey('Invalid Bank Details') ? counts.get('Invalid Bank Details') : 0;
                counts.put('Invalid Bank Details', cur + app.Bank_Document_Checks__r.size());
            }
        }

        // Build final structure
        for (String state : stateDistricts.keySet()) {
            Map<String, List<Map<String, Object>>> stateMap = new Map<String, List<Map<String, Object>>>();
            for (String district : stateDistricts.get(state)) {
                List<Map<String, Object>> records = new List<Map<String, Object>>();
                if (aggregated.containsKey(state) && aggregated.get(state).containsKey(district)) {
                    for (String dateKey : aggregated.get(state).get(district).keySet()) {
                        Map<String, Integer> statusCounts = aggregated.get(state).get(district).get(dateKey);
                        for (String status : statusCounts.keySet()) {
                            records.add(new Map<String, Object>{
                                'createdDate' => dateKey,
                                'status' => status,
                                'count' => statusCounts.get(status)
                            });
                        }
                    }
                }
                stateMap.put(district, records);
            }
            result.put(state, stateMap);
        }

        System.debug('getL4Performance - Result: ' + JSON.serializePretty(result));
        return result;
    }

    // =====================================================================
    // Detailed records (modal drill-down) - returns list of maps with string values
    // =====================================================================
    @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> getDetailedRecords(List<String> states, String district, String status, Date startDate, Date endDate) {
        System.debug('>>> getDetailedRecords: status=' + status + ', district=' + district);

        // === INPUT NORMALIZATION ===
        List<String> normalizedStates = new List<String>();
        for (String s : states) {
            if (String.isNotBlank(s)) normalizedStates.add(s.toUpperCase().trim());
        }
        String normalizedDistrict = String.isNotBlank(district) ? district.toUpperCase().trim() : null;

        if (normalizedStates.isEmpty() || String.isBlank(normalizedDistrict) || String.isBlank(status)) { return new List<Map<String, String>>();
        }

        List<Map<String, String>> result = new List<Map<String, String>>();

        // === 1. ON HOLD L1 & L2 (Profile-Based) ===
        Map<String, String> onHoldProfileMap = new Map<String, String>{
            'On Hold L1' => 'SST L1 Profile',
            'On Hold L2' => 'SST L2 Profile',
            'On Hold L3' => 'SST L3 Profile'
        };

        if (onHoldProfileMap.containsKey(status)) {
            String profileName = onHoldProfileMap.get(status);
            String query = 
                'SELECT Id, Name, Contact__r.Name, Contact__r.MobilePhone, ' +
                'Assigned_To__r.Name, Scholarship_Edition__c ' +
                'FROM Application__c ' +
                'WHERE Class_12_Exam_Centre_State__c IN :normalizedStates ' +
                '  AND Class_Twelve_Exam_Centre_District__c = :normalizedDistrict ' +
                '  AND Application_Internal_Status__c = \'On Hold\' ' +
                '  AND Assigned_To__r.Profile.Name = :profileName';

            if (startDate != null) query += ' AND CreatedDate >= :startDate';
            if (endDate != null) query += ' AND CreatedDate <= :endDate';

            System.debug('On Hold Query: ' + query);
            for (Application__c app : Database.query(query)) {
                result.add(new Map<String, String>{
                    'Id' => app.Id,
                    'Name' => app.Name ?? 'N/A',
                    'ContactName' => app.Contact__r?.Name ?? 'N/A',
                    'MobilePhone' => app.Contact__r?.MobilePhone ?? 'N/A',
                    'AssignedTo' => app.Assigned_To__r?.Name ?? '-',
                    'Status' => status,
                    'ScholarshipEdition' => app.Scholarship_Edition__c ?? 'N/A'
                });
            }
            return result;
        }

        // === 2. INVALID BANK DETAILS ===
        if (status == 'Invalid Bank Details') {
            String query = 
                'SELECT Id, Name, Contact__r.Name, Contact__r.MobilePhone, ' +
                'Scholarship_Edition__c ' +
                'FROM Application__c ' +
                'WHERE Class_12_Exam_Centre_State__c IN :normalizedStates ' +
                '  AND Class_Twelve_Exam_Centre_District__c = :normalizedDistrict ' +
                '  AND Id IN (SELECT Application__c FROM Bank_Document_Check__c ' +
                '             WHERE Extracted_Bank_Status__c != \'Transaction Approved\')';
            if (startDate != null) query += ' AND CreatedDate >= :startDate';
            if (endDate != null) query += ' AND CreatedDate <= :endDate';

            System.debug('Invalid Bank Query: ' + query);
            for (Application__c app : Database.query(query)) {
                result.add(new Map<String, String>{
                    'Id' => app.Id,
                    'Name' => app.Name ?? 'N/A',
                    'ContactName' => app.Contact__r?.Name ?? 'N/A',
                    'MobilePhone' => app.Contact__r?.MobilePhone ?? 'N/A',
                    'Status' => status,
                    'ScholarshipEdition' => app.Scholarship_Edition__c ?? 'N/A'
                });
            }
            return result;
        }

        // === 3. ALL OTHER STATUSES ===
        Map<String, String> statusToInternal = new Map<String, String>{
            'Submitted' => 'Submitted', // External
            'Unassigned' => 'Submitted', // Special
            'To Be Reviewed' => 'To Be Reviewed',
            'Not Selected' => 'Not Selected',
            'VCL1 Cleared' => 'L1 Verification Cleared',
            'VCL2 Cleared' => 'L2 Verification Cleared',
            'VCL3 Cleared' => 'L3 Verification Cleared',
            'L1 Escalated' => 'L1 Escalated',
            'L2 Escalated' => 'L2 Escalated',
            'Offer Letter Approved' => 'Offer Letter Approved',
            'Ready for Disbursal' => 'Ready For Disbursal',
            'On Hold' => 'On Hold' // Base On Hold (no profile)
        };

        if (!statusToInternal.containsKey(status)) { System.debug('Unknown status: ' + status); return result;
        }

        String query = 
            'SELECT Id, Name, Contact__r.Name, Contact__r.MobilePhone, ' +
            'Assigned_To__r.Name, Scholarship_Edition__c ' +
            'FROM Application__c ' +
            'WHERE Class_12_Exam_Centre_State__c IN :normalizedStates ' +
            '  AND Class_Twelve_Exam_Centre_District__c = :normalizedDistrict';

        String internalStatus = statusToInternal.get(status);

        if (status == 'Submitted') { query += ' AND Application_External_Status__c = \'Submitted\'';
        }
        else if (status == 'Unassigned') {
            query += ' AND Application_Internal_Status__c = \'Submitted\' ' +
                    ' AND Application_External_Status__c = \'Submitted\' ' +
                    ' AND Assigned_To__c = null';
        } else if (status == 'On Hold') { query += ' AND Application_Internal_Status__c = \'On Hold\'';
        }
        else { query += ' AND Application_Internal_Status__c = :internalStatus';
        }

        if (startDate != null) query += ' AND CreatedDate >= :startDate';
        if (endDate != null) query += ' AND CreatedDate <= :endDate';

        System.debug('Standard Query: ' + query);
        for (Application__c app : Database.query(query)) {
            result.add(new Map<String, String>{
                'Id' => app.Id,
                'Name' => app.Name ?? 'N/A',
                'ContactName' => app.Contact__r?.Name ?? 'N/A',
                'MobilePhone' => app.Contact__r?.MobilePhone ?? 'N/A',
                'AssignedTo' => app.Assigned_To__r?.Name ?? '-',
                'Status' => status,
                'ScholarshipEdition' => app.Scholarship_Edition__c ?? 'N/A'
            });
        }

        System.debug('Returning ' + result.size() + ' records for status: ' + status);
        return result;
    }

    // =====================================================================
    // Chart: Offer Letter Approved by Day (reused from original, adjusted naming)
    // =====================================================================
    @AuraEnabled(cacheable=true)
    public static List<DailyStatusCount> getOfferLetterApprovedByDay(Date startDate, Date endDate) {
        try {
            DateTime startDateTime = DateTime.newInstance(startDate, Time.newInstance(0,0,0,0));
            DateTime endDateTime = DateTime.newInstance(endDate, Time.newInstance(23,59,59,999));

            List<AggregateResult> results = [
                SELECT DAY_ONLY(CreatedDate) day, COUNT(Id) recordCount
                FROM Application_Status_Comment__c
                WHERE Application_Internal_Status__c = 'Offer Letter Approved'
                AND CreatedDate >= :startDateTime
                AND CreatedDate <= :endDateTime
                GROUP BY DAY_ONLY(CreatedDate)
                ORDER BY DAY_ONLY(CreatedDate)
            ];

            List<DailyStatusCount> dailyCounts = new List<DailyStatusCount>();
            for (AggregateResult ar : results) {
                Date day = (Date)ar.get('day');
                String formattedDay = DateTime.newInstance(day, Time.newInstance(0,0,0,0)).format('dd/MM/yyyy');
                dailyCounts.add(new DailyStatusCount(formattedDay, 'Offer Letter Approved', (Integer)ar.get('recordCount')));
            }
            return dailyCounts;
       } catch (Exception e) {
            System.debug('>>> getOfferLetterApprovedByDay - Error: ' + e.getMessage()); throw new AuraHandledException('Error retrieving data: ' + e.getMessage());
        }
    }

    // Inner wrapper
    public class DailyStatusCount {
        @AuraEnabled public String day;
        @AuraEnabled public String status;
        @AuraEnabled public Integer count;
        public DailyStatusCount(String day, String status, Integer count) { this.day = day; this.status = status; this.count = count; }
    }

}