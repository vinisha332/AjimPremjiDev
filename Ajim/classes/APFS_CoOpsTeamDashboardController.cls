public without sharing class APFS_CoOpsTeamDashboardController {

    // =====================================================================
    // 1. PERFORMANCE METHOD – AGGREGATED COUNTS (TABLE) BY DATE
    // =====================================================================
    @AuraEnabled(cacheable=true)
    public static Map<String, Map<String, List<Map<String, Object>>>> getOpsTeamPerformance(
            List<String> selectedStates, Date startDate, Date endDate) {

        Map<String, Map<String, List<Map<String, Object>>>> result = new Map<String, Map<String, List<Map<String, Object>>>>();

        // Normalize states
        List<String> normalizedStates = new List<String>();
        for (String s : selectedStates) {
            if (String.isNotBlank(s)) {
                normalizedStates.add(s.toUpperCase().trim());
            }
        }

        if (normalizedStates.isEmpty()) {
            return result; // No states selected
        }

        // Build state → districts map
        Map<String, List<String>> stateDistricts = new Map<String, List<String>>();
        for (Zone_District__c zd : [
            SELECT State__c, Name FROM Zone_District__c WHERE State__c IN :normalizedStates
        ]) {
            String state = zd.State__c?.toUpperCase();
            String district = zd.Name?.toUpperCase();
            if (String.isNotBlank(state) && String.isNotBlank(district)) {
                if (!stateDistricts.containsKey(state)) {
                    stateDistricts.put(state, new List<String>());
                }
                stateDistricts.get(state).add(district);
            }
        }

        // Flatten districts for query
        Set<String> allDistricts = new Set<String>();
        for (List<String> districts : stateDistricts.values()) {
            allDistricts.addAll(districts);
        }

        // Aggregated: state → district → date → status → count
        Map<String, Map<String, Map<String, Map<String, Integer>>>> aggregated = 
            new Map<String, Map<String, Map<String, Map<String, Integer>>>>();

        // Base query with date filter
        String query = 
            'SELECT Id, Application_Internal_Status__c, Application_External_Status__c, Assigned_To__c, ' +
            'Class_12_Exam_Centre_State__c, Class_Twelve_Exam_Centre_District__c, CreatedDate, ' +
            '(SELECT Id FROM Bank_Document_Checks__r WHERE Extracted_Bank_Status__c != \'Transaction Approved\') ' +
            'FROM Application__c ' +
            'WHERE Class_12_Exam_Centre_State__c IN :normalizedStates ' +
            '  AND Class_Twelve_Exam_Centre_District__c IN :allDistricts';

        if (startDate != null) {
            query += ' AND CreatedDate >= :startDate';
        }
        if (endDate != null) {
            query += ' AND CreatedDate <= :endDate';
        }

        System.debug('Performance Query: ' + query);

        // --- Collect Assigned_To__c for On Hold ---
        Set<Id> ownerIds = new Set<Id>();
        for (Application__c app : Database.query(query)) {
            if (app.Application_Internal_Status__c == 'On Hold' && app.Assigned_To__c != null) {
                ownerIds.add(app.Assigned_To__c);
            }
        }

        Map<Id, String> ownerIdToProfile = new Map<Id, String>();
        if (!ownerIds.isEmpty()) {
            for (User u : [SELECT Id, Profile.Name FROM User WHERE Id IN :ownerIds]) {
                ownerIdToProfile.put(u.Id, u.Profile.Name);
            }
        }

        // --- Profile to Column Mapping ---
        Map<String, String> profileToColumn = new Map<String, String>{
            'SST L1 Profile' => 'On Hold L1',
            'SST L2 Profile' => 'On Hold L2',
            'SST L3 Profile' => 'On Hold L3'
        };

        // --- Aggregation Loop ---
        for (Application__c app : Database.query(query)) {
            String state = app.Class_12_Exam_Centre_State__c?.toUpperCase();
            String district = app.Class_Twelve_Exam_Centre_District__c?.toUpperCase();
            Date created = app.CreatedDate?.date();

            if (String.isBlank(state) || String.isBlank(district) || created == null) {
                continue;
            }

            String dateKey = String.valueOf(created);

            // Initialize nested maps
            if (!aggregated.containsKey(state)) {
                aggregated.put(state, new Map<String, Map<String, Map<String, Integer>>>());
            }
            if (!aggregated.get(state).containsKey(district)) {
                aggregated.get(state).put(district, new Map<String, Map<String, Integer>>());
            }
            if (!aggregated.get(state).get(district).containsKey(dateKey)) {
                aggregated.get(state).get(district).put(dateKey, new Map<String, Integer>());
            }
            Map<String, Integer> counts = aggregated.get(state).get(district).get(dateKey);

            String internal = app.Application_Internal_Status__c;
            String external = app.Application_External_Status__c;
            Id assignedTo = app.Assigned_To__c;

            Integer currentVal;

            // 1. Submitted
            if (external == 'Submitted') {
                currentVal = counts.containsKey('Submitted') ? counts.get('Submitted') : 0;
                counts.put('Submitted', currentVal + 1);
            }

            // 2. Unassigned
            if (internal == 'Submitted' && external == 'Submitted' && assignedTo == null) {
                currentVal = counts.containsKey('Unassigned') ? counts.get('Unassigned') : 0;
                counts.put('Unassigned', currentVal + 1);
            }

            // 3. To Be Reviewed
            if (internal == 'To Be Reviewed') {
                currentVal = counts.containsKey('To Be Reviewed') ? counts.get('To Be Reviewed') : 0;
                counts.put('To Be Reviewed', currentVal + 1);
            }

            // 4. On Hold (base)
            // if (internal == 'On Hold') {
            //     currentVal = counts.containsKey('On Hold') ? counts.get('On Hold') : 0;
            //     counts.put('On Hold', currentVal + 1);
            // }

            // 5. On Hold by Profile
            if (internal == 'On Hold' && assignedTo != null) {
                String profileName = ownerIdToProfile.get(assignedTo);
                if (String.isNotBlank(profileName) && profileToColumn.containsKey(profileName)) {
                    String column = profileToColumn.get(profileName);
                    currentVal = counts.containsKey(column) ? counts.get(column) : 0;
                    counts.put(column, currentVal + 1);
                }
            }

            // 6. Not Selected
            if (internal == 'Not Selected') {
                currentVal = counts.containsKey('Not Selected') ? counts.get('Not Selected') : 0;
                counts.put('Not Selected', currentVal + 1);
            }

            // 7. VCL1 Cleared
            if (internal == 'L1 Verification Cleared') {
                currentVal = counts.containsKey('VCL1 Cleared') ? counts.get('VCL1 Cleared') : 0;
                counts.put('VCL1 Cleared', currentVal + 1);
            }

            // 8. VCL2 Cleared
            if (internal == 'L2 Verification Cleared') {
                currentVal = counts.containsKey('VCL2 Cleared') ? counts.get('VCL2 Cleared') : 0;
                counts.put('VCL2 Cleared', currentVal + 1);
            }

            // 9. VCL3 Cleared
            if (internal == 'L3 Verification Cleared') {
                currentVal = counts.containsKey('VCL3 Cleared') ? counts.get('VCL3 Cleared') : 0;
                counts.put('VCL3 Cleared', currentVal + 1);
            }

            // 10. L1 Escalated
            if (internal == 'L1 Escalated') {
                currentVal = counts.containsKey('L1 Escalated') ? counts.get('L1 Escalated') : 0;
                counts.put('L1 Escalated', currentVal + 1);
            }

            // 11. L2 Escalated
            if (internal == 'L2 Escalated') {
                currentVal = counts.containsKey('L2 Escalated') ? counts.get('L2 Escalated') : 0;
                counts.put('L2 Escalated', currentVal + 1);
            }

            // 12. Offer Letter Approved
            if (internal == 'Offer Letter Approved') {
                currentVal = counts.containsKey('Offer Letter Approved') ? counts.get('Offer Letter Approved') : 0;
                counts.put('Offer Letter Approved', currentVal + 1);
            }

            // 13. Ready For Disbursal
            if (internal == 'Ready For Disbursal') {
                currentVal = counts.containsKey('Ready For Disbursal') ? counts.get('Ready For Disbursal') : 0;
                counts.put('Ready For Disbursal', currentVal + 1);
            }

            // 14. Invalid Bank Details
            if (app.Bank_Document_Checks__r != null && !app.Bank_Document_Checks__r.isEmpty()) {
                currentVal = counts.containsKey('Invalid Bank Details') ? counts.get('Invalid Bank Details') : 0;
                counts.put('Invalid Bank Details', currentVal + app.Bank_Document_Checks__r.size());
            }
        }

        // Build final result
        for (String state : stateDistricts.keySet()) {
            Map<String, List<Map<String, Object>>> districtsMap = new Map<String, List<Map<String, Object>>>();
            for (String district : stateDistricts.get(state)) {
                List<Map<String, Object>> records = new List<Map<String, Object>>();
                if (aggregated.containsKey(state) && aggregated.get(state).containsKey(district)) {
                    for (String dateKey : aggregated.get(state).get(district).keySet()) {
                        Map<String, Integer> statusMap = aggregated.get(state).get(district).get(dateKey);
                        for (String status : statusMap.keySet()) {
                            records.add(new Map<String, Object>{
                                'createdDate' => dateKey,
                                'status' => status,
                                'count' => statusMap.get(status)
                            });
                        }
                    }
                }
                districtsMap.put(district, records);
            }
            result.put(state, districtsMap);
        }

        System.debug('Performance Result: ' + JSON.serializePretty(result));
        return result;
    }

    // =====================================================================
    // 2. DETAILED RECORDS – MODAL DRILL-DOWN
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

        if (normalizedStates.isEmpty() || String.isBlank(normalizedDistrict) || String.isBlank(status)) {
            return new List<Map<String, String>>();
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

        if (!statusToInternal.containsKey(status)) {
            System.debug('Unknown status: ' + status);
            return result;
        }

        String query = 
            'SELECT Id, Name, Contact__r.Name, Contact__r.MobilePhone, ' +
            'Assigned_To__r.Name, Scholarship_Edition__c ' +
            'FROM Application__c ' +
            'WHERE Class_12_Exam_Centre_State__c IN :normalizedStates ' +
            '  AND Class_Twelve_Exam_Centre_District__c = :normalizedDistrict';

        String internalStatus = statusToInternal.get(status);

        if (status == 'Submitted') {
            query += ' AND Application_External_Status__c = \'Submitted\'';
        }
        else if (status == 'Unassigned') {
            query += ' AND Application_Internal_Status__c = \'Submitted\' ' +
                    ' AND Application_External_Status__c = \'Submitted\' ' +
                    ' AND Assigned_To__c = null';
        }
        else if (status == 'On Hold') {
            query += ' AND Application_Internal_Status__c = \'On Hold\'';
        }
        else {
            query += ' AND Application_Internal_Status__c = :internalStatus';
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
    // 3. CHART: Ready For Disbursal by Day
    // =====================================================================
    // =====================================================================
// 3. CHART: Ready For Disbursal by Day (FIXED & WORKING)
// =====================================================================
    // =====================================================================
// 3. CHART: Ready For Disbursal by Day (FULLY FIXED & TESTED)
// =====================================================================
@AuraEnabled(cacheable=true)
public static List<DailyStatusCount> getReadyForDisbursalByDay(Date startDate, Date endDate) {
    try {
        DateTime startDT = startDate != null 
            ? DateTime.newInstance(startDate, Time.newInstance(0, 0, 0, 0)) 
            : null;
        DateTime endDT = endDate != null 
            ? DateTime.newInstance(endDate, Time.newInstance(23, 59, 59, 999)) 
            : null;

        String query = 'SELECT DAY_ONLY(CreatedDate) day, COUNT(Id) cnt ' +
                       'FROM Application_Status_Comment__c ' +
                       'WHERE Application_Internal_Status__c = \'Ready for Disbursal\'';
        
        if (startDT != null) query += ' AND CreatedDate >= :startDT';
        if (endDT != null)   query += ' AND CreatedDate <= :endDT';
        
        query += ' GROUP BY DAY_ONLY(CreatedDate) ORDER BY DAY_ONLY(CreatedDate)';

        List<AggregateResult> results = Database.query(query);
        List<DailyStatusCount> dailyCounts = new List<DailyStatusCount>();

        // Pre-define month abbreviations to avoid any Date/DateTime issues
        Map<Integer, String> monthMap = new Map<Integer, String>{
            1 => 'Jan', 2 => 'Feb', 3 => 'Mar', 4 => 'Apr',
            5 => 'May', 6 => 'Jun', 7 => 'Jul', 8 => 'Aug',
            9 => 'Sep', 10 => 'Oct', 11 => 'Nov', 12 => 'Dec'
        };

        for (AggregateResult ar : results) {
            Date d = (Date)ar.get('day');
            Integer dayNum   = d.day();
            Integer monthNum = d.month();

            String dayLabel = dayNum + ' ' + monthMap.get(monthNum);
            // Example output → "19 Nov", "1 Dec", "25 Jan" — exactly what your JS expects

            dailyCounts.add(new DailyStatusCount(
                dayLabel,
                'Ready For Disbursal',
                (Integer)ar.get('cnt')
            ));
        }

        return dailyCounts;

    } catch (Exception e) {
        throw new AuraHandledException('Error in getReadyForDisbursalByDay: ' + e.getMessage());
    }
}

    // =====================================================================
    // 4. INNER CLASS
    // =====================================================================
    public class DailyStatusCount {
        @AuraEnabled public String day;
        @AuraEnabled public String status;
        @AuraEnabled public Integer count;
        public DailyStatusCount(String d, String s, Integer c) { 
            day = d; status = s; count = c; 
        }
    }
}