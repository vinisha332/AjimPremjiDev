/**
* APFS_CoReassignmentController
* Functionality:
*   - Get L1 users under current user
*   - Load all applications for L1s
*   - Filter by L1, District
*   - Reassign applications
*   - Includes detailed debug logging for troubleshooting
*/
public without sharing class APFS_CoReassignmentController {
    
    // ========================================================
    // WRAPPERS
    // ========================================================
    public class ApplicationWrapper {
        @AuraEnabled public String Id;
        @AuraEnabled public String Name;
        @AuraEnabled public String AssignedToId;
        @AuraEnabled public String ContactName;
        @AuraEnabled public String ContactMobilePhone;
        @AuraEnabled public String ExamCenterDistrict;
        @AuraEnabled public String AssignedToName;
        
        public ApplicationWrapper() {} // no-arg constructor (required for LWC)
        
        public ApplicationWrapper(String id, String name, String assignedToId, String contactName,String contactMobilePhone, String examCenterDistrict, String assignedToName) {
            this.Id = id;
            this.Name = name;
            this.AssignedToId = assignedToId;
            this.ContactName = contactName;
            this.ContactMobilePhone = contactMobilePhone;
            this.ExamCenterDistrict = examCenterDistrict;
            this.AssignedToName = assignedToName;
        }
    }
    
    public class UserWrapper {
        @AuraEnabled public String id;
        @AuraEnabled public String name;
        public UserWrapper(Id id, String name) {
            this.id = (id != null) ? String.valueOf(id) : null;
            this.name = name;
        }
    }
    
    // ========================================================
    // GET ALL L1 USERS UNDER CURRENT USER
    // ========================================================
    @AuraEnabled(cacheable=true)
    public static List<UserWrapper> getAllL1Users(String currentUserId) {
        System.debug('### getAllL1Users called with currentUserId = ' + currentUserId);
        List<UserWrapper> users = new List<UserWrapper>();
        try {
            Map<Id, List<User_Hierarchy_Management__c>> supMap = new Map<Id, List<User_Hierarchy_Management__c>>();
            Map<Id, String> l2ToDistrict = new Map<Id, String>();
            Set<Id> visited = new Set<Id>();
            Set<Id> supervisors = new Set<Id>{ currentUserId };
                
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
            
            collectL1(currentUserId, supMap, l2ToDistrict, '', users);
            System.debug('### getAllL1Users found total L1 users = ' + users.size()); } catch (Exception e) {
                System.debug('### ERROR in getAllL1Users: ' + e.getMessage()); throw new AuraHandledException('Error loading L1 users: ' + e.getMessage());
            }
        return users;
    }
    
    // ========================================================
    // GET ALL APPLICATIONS FOR L1 USERS
    // ========================================================
    @AuraEnabled(cacheable=true)
    public static List<ApplicationWrapper> getAllApplicationsForL1Users(List<String> l1UserIds) {
        System.debug('### getAllApplicationsForL1Users called with size = ' + (l1UserIds != null ? l1UserIds.size() : 0));
        List<ApplicationWrapper> result = new List<ApplicationWrapper>();
        if (l1UserIds == null || l1UserIds.isEmpty()) return result;
        
        try {
            for (Application__c app : [
                SELECT Id, Name, Assigned_To__c, Assigned_To__r.Name, Contact__r.Name, Contact__r.MobilePhone,
                    Assigned_To__r.Assigned_District__c,
                    Class_Twelve_Exam_Centre_District__c
                FROM Application__c
                WHERE Assigned_To__c IN :l1UserIds
                AND Application_Internal_Status__c IN ('To Be Reviewed', 'On Hold')
                ORDER BY Name
            ]) {
                if (app.Assigned_To__r != null) {
                    result.add(new ApplicationWrapper(
                        app.Id,
                        app.Name,
                        app.Assigned_To__r.Id,
                        app.Contact__r.Name,
                        app.Contact__r.MobilePhone,
                        app.Class_Twelve_Exam_Centre_District__c,
                        app.Assigned_To__r.Name
                    ));
                }
            }
            System.debug('### getAllApplicationsForL1Users returning count = ' + result.size()); } catch (Exception e) {
                System.debug('### ERROR in getAllApplicationsForL1Users: ' + e.getMessage()); throw new AuraHandledException('Error loading applications: ' + e.getMessage());
            }
        return result;
    }
    
    // ========================================================
    // GET DISTRICTS FROM APPLICATION IDs
    // ========================================================
    @AuraEnabled(cacheable=true)
    public static List<String> getDistrictsFromApps(List<Id> appIds) {
        System.debug('### getDistrictsFromApps called with appIds size = ' + (appIds != null ? appIds.size() : 0));
        Set<String> unique = new Set<String>();
        try {
            if (appIds == null || appIds.isEmpty()) return new List<String>();
            
            for (Application__c app : [
                SELECT Class_Twelve_Exam_Centre_District__c
                FROM Application__c
                WHERE Id IN :appIds
            ]) {
                if (String.isNotBlank(app.Class_Twelve_Exam_Centre_District__c)) {
                    unique.add(app.Class_Twelve_Exam_Centre_District__c);
                }
            } } catch (Exception e) {
                System.debug('### ERROR in getDistrictsFromApps: ' + e.getMessage()); throw new AuraHandledException('Error loading exam districts: ' + e.getMessage());
            }
        
        List<String> sorted = new List<String>(unique);
        sorted.sort();
        System.debug('### getDistrictsFromApps returning count = ' + sorted.size());
        return sorted;
    }
    
    // ========================================================
    // GET L1 USERS BY DISTRICT
    // ========================================================
    @AuraEnabled(cacheable=true)
    public static List<UserWrapper> getL1UsersByDistrict(String userId, String district) {
        System.debug('### getL1UsersByDistrict called: userId=' + userId + ', district=' + district);
        List<UserWrapper> users = new List<UserWrapper>();
        try {
            if (String.isBlank(district)) return users;
            
            Map<Id, List<User_Hierarchy_Management__c>> supMap = new Map<Id, List<User_Hierarchy_Management__c>>();
            Map<Id, String> l2ToDistrict = new Map<Id, String>();
            Set<Id> visited = new Set<Id>();
            Set<Id> supervisors = new Set<Id>{ userId };
                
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
            
            String filter = district.trim().toLowerCase();
            collectL1(userId, supMap, l2ToDistrict, filter, users);
            System.debug('### getL1UsersByDistrict found ' + users.size() + ' users'); } catch (Exception e) {
                System.debug('### ERROR in getL1UsersByDistrict: ' + e.getMessage()); throw new AuraHandledException('Error loading L1 users by district: ' + e.getMessage());
            }
        return users;
    }
    
    @AuraEnabled(cacheable=true) public static List<ApplicationWrapper> getApplicationsByL1User(String l1UserId) {
        List<ApplicationWrapper> result = new List<ApplicationWrapper>(); 
        if (String.isBlank(l1UserId)) 
            return result; 
        try {
        
                String query = 'SELECT Id, Name, Assigned_To__c, Assigned_To__r.Name, ' +
               'Contact__r.Name, Contact__r.MobilePhone, Class_Twelve_Exam_Centre_District__c ' +
               'FROM Application__c ' +
               'WHERE Assigned_To__c = :l1UserId ' +
               'AND Application_Internal_Status__c IN (\'To Be Reviewed\', \'On Hold\') ' +
               'ORDER BY Name';
            
            for (Application__c app : Database.query(query)) { if (app.Assigned_To__r != null) { result.add( new ApplicationWrapper( app.Id, app.Name, app.Assigned_To__c, app.Contact__r.Name, app.Contact__r.MobilePhone, app.Class_Twelve_Exam_Centre_District__c, app.Assigned_To__r.Name
                                                                                                                                   )
                                                                                                           );
                                                                                               } } } catch (Exception e) { throw new AuraHandledException('Error loading applications: ' + e.getMessage());
                                                                                                                         }
        
        return result;
    }
    // ========================================================
    // REASSIGN APPLICATIONS
    // ========================================================
    @AuraEnabled
    public static void reassignApplications(List<String> appIds, String newUserId) {
        System.debug('### reassignApplications called: appIds=' + (appIds != null ? appIds.size() : 0) + ', newUserId=' + newUserId);
        if (appIds == null || appIds.isEmpty() || String.isBlank(newUserId)) {
            throw new AuraHandledException('Invalid reassignment request.');
        }
        
        try {
            List<Application__c> toUpdate = new List<Application__c>();
            for (String appId : appIds) {
                toUpdate.add(new Application__c(Id = appId, Assigned_To__c = newUserId));
            }
            update toUpdate;
            System.debug('### reassignApplications updated ' + toUpdate.size() + ' records.'); } catch (Exception e) {
                System.debug('### ERROR in reassignApplications: ' + e.getMessage()); throw new AuraHandledException('Reassign failed: ' + e.getMessage());
            }
    }
    
    // ========================================================
    // HELPER: RECURSIVE L1 COLLECTION
    // ========================================================
    private static void collectL1(
        Id supId,
        Map<Id, List<User_Hierarchy_Management__c>> supMap,
        Map<Id, String> l2ToDistrict,
        String filter,
        List<UserWrapper> results
    ) {
        if (!supMap.containsKey(supId)) return;
        
        for (User_Hierarchy_Management__c r : supMap.get(supId)) {
            if (r == null) continue;
            
            if (r.Hierarchy_Level__c == 'L1') {
                String dist = l2ToDistrict.get(supId);
                String norm = (dist != null) ? dist.trim().toLowerCase() : '';
                if (String.isBlank(filter) || norm.contains(filter)) {
                    results.add(new UserWrapper(r.User__r.Id, r.User__r.Name));
                }
            }
            collectL1(r.User__r.Id, supMap, l2ToDistrict, filter, results);
        }
    }
}