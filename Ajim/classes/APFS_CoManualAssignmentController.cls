public with sharing class APFS_CoManualAssignmentController {

    @AuraEnabled(cacheable=true)
    public static List<Application__c> getApplicationsByDistrict(String district) {
        try {
            Id scholarshipId = [SELECT Id FROM Scholarship__c WHERE Is_Active__c = true].Id;

            String editionName = [
                SELECT Name 
                FROM Scholarship_edition__c 
                WHERE Is_active_edition__c = true 
                AND Scholarship__c = :scholarshipId 
                LIMIT 1
            ].Name;

            // Case-insensitive value for comparison
            String bankStatus = 'Transaction Approved';

            String query =
                'SELECT Id, Name, Class_Twelve_Exam_Centre_District__c, ' +
                'Contact__r.Name, Contact__r.MobilePhone, ' +
                'Application_Internal_Status__c, Application_External_Status__c, Assigned_To__r.Name ' +
                'FROM Application__c ' +
                'WHERE Application_Internal_Status__c = \'Submitted\' ' +
                'AND Application_External_Status__c = \'Submitted\' ' +
                'AND Assigned_To__c = null ' +
                'AND Scholarship_Edition__c = :editionName ' +
                'AND Id IN (SELECT Application__c FROM Bank_document_Check__c ' +
                '           WHERE Extracted_Bank_Status__c = :bankStatus)';

            if (String.isNotBlank(district)) {
                query += ' AND Class_Twelve_Exam_Centre_District__c = :district';
            }

            return Database.query(query);

        } catch (Exception e) {
            throw new AuraHandledException('Error: ' + e.getMessage());
        }
    }
    
    // Get L1 users under current user, filtered by district
    @AuraEnabled
    public static List<UserWrapper> getL1UsersByDistrict(String district) {
        try {
            Id rootId = UserInfo.getUserId();
            String filter = String.isBlank(district) ? '' : district.trim().toLowerCase();

            Map<Id, List<User_Hierarchy_Management__c>> supMap = new Map<Id, List<User_Hierarchy_Management__c>>();
            Map<Id, String> l2ToDistrict = new Map<Id, String>();
            Set<Id> visited = new Set<Id>();
            Set<Id> supervisors = new Set<Id>{ rootId };

            Integer depth = 0;
            while (!supervisors.isEmpty() && depth++ < 10) {
                List<User_Hierarchy_Management__c> records = [
                    SELECT User__r.Id, User__r.Name, User__r.Assigned_District__c,
                           Hierarchy_Level__c, Supervisor__r.Id
                    FROM User_Hierarchy_Management__c
                    WHERE Supervisor__c IN :supervisors
                    AND User__r.Id NOT IN :visited
                ];

                if (records.isEmpty()) break;

                Set<Id> next = new Set<Id>();
                for (User_Hierarchy_Management__c r : records) {
                    Id supId = r.Supervisor__r.Id;
                    if (!supMap.containsKey(supId)) supMap.put(supId, new List<User_Hierarchy_Management__c>());
                    supMap.get(supId).add(r);
                    visited.add(r.User__r.Id);
                    next.add(r.User__r.Id);

                    if (r.Hierarchy_Level__c == 'L2') {
                        l2ToDistrict.put(r.User__r.Id, r.User__r.Assigned_District__c);
                    }
                }
                supervisors = next;
            }

            List<UserWrapper> l1Users = new List<UserWrapper>();
            collectL1(rootId, supMap, l2ToDistrict, filter, l1Users);
            return l1Users; } catch (Exception e) { throw new AuraHandledException('Error: ' + e.getMessage());
        }
    }

    private static void collectL1(
        Id supId, Map<Id, List<User_Hierarchy_Management__c>> supMap,
        Map<Id, String> l2ToDistrict, String filter, List<UserWrapper> results
    ) {
        if (!supMap.containsKey(supId)) return;

        for (User_Hierarchy_Management__c r : supMap.get(supId)) {
            if (r.Hierarchy_Level__c == 'L1') {
                String dist = l2ToDistrict.get(supId); // L2 supervisor
                String norm = (dist != null) ? dist.trim().toLowerCase() : '';
                if (String.isBlank(filter) || norm.contains(filter)) {
                    results.add(new UserWrapper(r.User__r.Id, r.User__r.Name));
                }
            }
            collectL1(r.User__r.Id, supMap, l2ToDistrict, filter, results);
        }
    }

    // Assign applications to user
    @AuraEnabled
    public static void assignApplicationsToUser(List<Id> applicationIds, Id assignedUserId) {
        if (applicationIds == null || applicationIds.isEmpty()) {
            throw new AuraHandledException('No applications selected.');
        }
        if (assignedUserId == null) {
            throw new AuraHandledException('No user selected.');
        }

        List<Application__c> apps = new List<Application__c>();
        for (Id appId : applicationIds) {
            apps.add(new Application__c(Id = appId,Application_Internal_Status__c = 'To Be Reviewed', Assigned_To__c = assignedUserId, L1_User__c = assignedUserId));
        }

        try {
            update apps; } catch (Exception e) { throw new AuraHandledException('Assignment failed: ' + e.getMessage());
        }
    }

    // Wrapper for L1 users
    public class UserWrapper {
        @AuraEnabled public String id;
        @AuraEnabled public String name;
        public UserWrapper(Id id, String name) {
            this.id = id;
            this.name = name;
        }
    }
}