/**
* @description Unified controller for ApfsCoTargetSetting LWC
*              - Full recursive hierarchy (L1, L2, L3)
*              - District filter (case-insensitive, trimmed)
*              - Save with history
* Author       - Naveen Kumar KG
* Created Date - 05-11-2025
*/
public without sharing class ApfsCoTargetSettingsController {
    
    /**
    * Returns ALL users in the hierarchy under the logged-in user
    * with district filtering (case-insensitive, trimmed)
    */
    @AuraEnabled
    public static List<UserTargetWrapper> getHierarchyUsers(String district) {
        try {
            Id rootUserId = UserInfo.getUserId();
            String filter = String.isBlank(district) ? '' : district.trim().toLowerCase();
            
            // === PHASE 1: Build full hierarchy + district map ===
            Map<Id, List<User_Hierarchy_Management__c>> supervisorMap = new Map<Id, List<User_Hierarchy_Management__c>>();
            Map<Id, String> userIdToDistrict = new Map<Id, String>(); // L2/L3 → district
            Set<Id> allUserIds = new Set<Id>();
            Set<Id> currentSupervisors = new Set<Id>{ rootUserId };
                
                Integer depth = 0;
            Integer maxDepth = 10;
            
            while (!currentSupervisors.isEmpty() && depth < maxDepth) {
                depth++;
                List<User_Hierarchy_Management__c> records = [
                    SELECT Id, User__r.Id, User__r.Name, User__r.Current_Target__c,
                    User__r.Assigned_District__c, Hierarchy_Level__c,
                    Supervisor__r.Id
                    FROM User_Hierarchy_Management__c
                    WHERE Supervisor__c IN :currentSupervisors
                    AND User__r.Id NOT IN :allUserIds AND Active__c = true
                ];
                
                if (records.isEmpty()) break;
                
                Set<Id> nextSupervisors = new Set<Id>();
                for (User_Hierarchy_Management__c r : records) {
                    Id supId = r.Supervisor__r.Id;
                    if (!supervisorMap.containsKey(supId)) {
                        supervisorMap.put(supId, new List<User_Hierarchy_Management__c>());
                    }
                    supervisorMap.get(supId).add(r);
                    allUserIds.add(r.User__r.Id);
                    nextSupervisors.add(r.User__r.Id);
                    
                    // Store district for L2/L3
                    if (r.Hierarchy_Level__c == 'L2' || r.Hierarchy_Level__c == 'L3') {
                        userIdToDistrict.put(r.User__r.Id, r.User__r.Assigned_District__c);
                    }
                }
                currentSupervisors = nextSupervisors;
            }
            
            // === PHASE 2: Traverse and assign inherited district to L1 ===
            List<UserTargetWrapper> results = new List<UserTargetWrapper>();
            Set<Id> visited = new Set<Id>();
            collectWithInheritedDistrict(rootUserId, supervisorMap, userIdToDistrict, filter, visited, results);
            
            return results;
            
        } catch (Exception e) {
            throw new AuraHandledException('Error: ' + e.getMessage());
        }
    }
    
    /**
    * Recursively collect users matching district (case-insensitive, trimmed)
    */
    private static void collectWithInheritedDistrict(
        Id supervisorId,
        Map<Id, List<User_Hierarchy_Management__c>> supervisorMap,
        Map<Id, String> userIdToDistrict,
        String filter,
        Set<Id> visited,
        List<UserTargetWrapper> results
    ) {
        if (!supervisorMap.containsKey(supervisorId)) return;
        
        for (User_Hierarchy_Management__c r : supervisorMap.get(supervisorId)) {
            Id userId = r.User__r.Id;
            if (visited.contains(userId)) continue;
            
            String effectiveDistrict = '';
            String level = r.Hierarchy_Level__c;
            
            if (level == 'L1') {
                // L1: inherit from L2 supervisor
                effectiveDistrict = userIdToDistrict.get(supervisorId); // supervisorId = L2
            } else {
                // L2 or L3: use own district
                effectiveDistrict = r.User__r.Assigned_District__c;
            }
            
            String normalized = (effectiveDistrict != null) ? effectiveDistrict.trim().toLowerCase() : '';
            Boolean matches = String.isBlank(filter) || normalized.contains(filter);
            
            if (matches) {
                visited.add(userId);
                results.add(new UserTargetWrapper(
                    userId,
                    r.User__r.Name,
                    level,
                    r.User__r.Current_Target__c
                ));
            }
            
            // Always go deeper
            collectWithInheritedDistrict(userId, supervisorMap, userIdToDistrict, filter, visited, results);
        }
    }
    
    /**
    * Save revised targets + create history
    */
    @AuraEnabled
    public static String saveUserTargets(String targetsJson) {
        SavePoint sp = Database.setSavepoint();
        try {
            List<SaveTargetWrapper> targets = (List<SaveTargetWrapper>) JSON.deserialize(targetsJson, List<SaveTargetWrapper>.class);
            List<User> usersToUpdate = new List<User>();
            List<User_Target__c> historyToInsert = new List<User_Target__c>();
            Set<Id> userIds = new Set<Id>();
            
            for (SaveTargetWrapper w : targets) {
                if (String.isBlank(w.revisedDay)) continue;
                
                Decimal val;
                try {
                    val = Decimal.valueOf(w.revisedDay.trim()).setScale(0);
                    if (val < 0) {
                        throw new AuraHandledException('Target cannot be negative for user: ' + w.id);
                    }
                } catch (Exception e) {
                    throw new AuraHandledException('Invalid number for user: ' + w.id);
                }
                
                usersToUpdate.add(new User(Id = w.id, Current_Target__c = val));
                userIds.add(w.id);
            }
            
            if (usersToUpdate.isEmpty()) return 'No changes';
            
            Map<Id, User> oldMap = new Map<Id, User>([SELECT Id, Current_Target__c FROM User WHERE Id IN :userIds]);
            for (User u : usersToUpdate) {
                User old = oldMap.get(u.Id);
                if (old != null) {
                    historyToInsert.add(new User_Target__c(
                        User__c = u.Id,
                        Previous_Target__c = old.Current_Target__c,
                        Target__c = u.Current_Target__c,
                        Date__c = Date.today()
                    ));
                }
            }
            
            Database.update(usersToUpdate, false);
            Database.insert(historyToInsert, false);
            return 'Success';
            
        } catch (Exception e) {
            Database.rollback(sp);
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled(cacheable=false)
    public static Map<String, Boolean> getBatchStatus() {
        try {
            List<String> batchClasses = new List<String>{
                'DistrictAssignmentBatch',
                'SecondFlushBatch',
                'FlushBatch',
                'ApplicationAssignmentBatchScheduler'
            };
            List<AsyncApexJob> jobs = [
                SELECT Id, Status, ApexClass.Name
                FROM AsyncApexJob 
                WHERE ApexClass.Name IN :batchClasses
                AND Status IN ('Preparing', 'Processing','Queued') 
                LIMIT 1
            ];
            return new Map<String, Boolean>{ 'isRunning' => !jobs.isEmpty() };
        } catch (Exception e) {
            throw new AuraHandledException('Error checking batch status: ' + e.getMessage());
        }
}
    
    // ─────────────────────────────────────────────────────────────────────
    // Wrapper Classes
    // ─────────────────────────────────────────────────────────────────────
    public class UserTargetWrapper {
        @AuraEnabled public String id;
        @AuraEnabled public String name;
        @AuraEnabled public String hierarchyLevel;
        @AuraEnabled public Decimal currentTarget;
        
        public UserTargetWrapper(String id, String name, String level, Decimal target) {
            this.id = id;
            this.name = name;
            this.hierarchyLevel = level;
            this.currentTarget = target;
        }
    }
    
    public class SaveTargetWrapper {
        @AuraEnabled public String id;
        @AuraEnabled public String revisedDay = '';
    }
}