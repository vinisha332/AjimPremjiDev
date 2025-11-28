public without sharing class APFS_CoHierarchyController { 
    @AuraEnabled(cacheable=true) 
    public static List<Map<String, Object>> getFullHierarchy(String userId) { 
        if (String.isBlank(userId)) { 
            userId = UserInfo.getUserId(); 
        }
        
        List<User_Hierarchy_Management__c> allRecords = new List<User_Hierarchy_Management__c>();
        Set<Id> currentLevelSupervisors = new Set<Id>{userId};
        Set<Id> processedUsers = new Set<Id>();
        
        // Try to fetch the logged-in user's hierarchy record
        User_Hierarchy_Management__c rootHierarchy;
        List<User_Hierarchy_Management__c> rootRecords = [SELECT Id, User__c, Hierarchy_Level__c 
                                                         FROM User_Hierarchy_Management__c 
                                                         WHERE User__c = :userId
                                                         LIMIT 1];
        if (!rootRecords.isEmpty()) {
            rootHierarchy = rootRecords[0];
            processedUsers.add(userId);
        }
        
        // Fetch subordinates
        while (!currentLevelSupervisors.isEmpty()) {
            List<User_Hierarchy_Management__c> records = [SELECT Id, User__c, Supervisor__c, Hierarchy_Level__c 
                                                         FROM User_Hierarchy_Management__c 
                                                         WHERE Supervisor__c IN :currentLevelSupervisors
                                                         ORDER BY Hierarchy_Level__c ASC];
            
            if (records.isEmpty()) break;
            
            allRecords.addAll(records);
            
            List<Id> nextLevelSupervisors = new List<Id>();
            for (User_Hierarchy_Management__c record : records) {
                if (!processedUsers.contains(record.User__c)) {
                    nextLevelSupervisors.add(record.User__c);
                    processedUsers.add(record.User__c);
                }
            }
            currentLevelSupervisors = new Set<Id>(nextLevelSupervisors);
        }
        
        // Collect all User IDs
        Set<Id> allUserIds = new Set<Id>{userId};
        for (User_Hierarchy_Management__c record : allRecords) {
            allUserIds.add(record.User__c);
            if (record.Supervisor__c != null) {
                allUserIds.add(record.Supervisor__c);
            }
        }
        
        // Fetch all User details
        Map<Id, User> userDetailsMap = new Map<Id, User>([SELECT Id, Name, Profile.Name 
                                                         FROM User 
                                                         WHERE Id IN :allUserIds]);
        
        // Build the hierarchy
        List<Map<String, Object>> hierarchy = new List<Map<String, Object>>();
        
        // Add the logged-in user as root
        User rootUser = userDetailsMap.get(userId);
        String rootLevel = rootHierarchy != null && String.isNotBlank(rootHierarchy.Hierarchy_Level__c) 
            ? rootHierarchy.Hierarchy_Level__c : 'N/A';
        hierarchy.add(new Map<String, Object>{
            'Id' => userId,
            'User__c' => userId,
            'Name' => rootUser != null ? rootUser.Name : 'Unknown',
            'ProfileName' => rootUser != null ? rootUser.Profile.Name : 'N/A',
            'Supervisor__c' => null,
            'Hierarchy_Level__c' => rootLevel
        });
        
        // Add subordinates
        for (User_Hierarchy_Management__c record : allRecords) {
            User u = userDetailsMap.get(record.User__c);
            if (u != null) {
                hierarchy.add(new Map<String, Object>{
                    'Id' => record.Id,
                    'User__c' => record.User__c,
                    'Name' => u.Name,
                    'ProfileName' => u.Profile.Name,
                    'Supervisor__c' => record.Supervisor__c,
                    'Hierarchy_Level__c' => record.Hierarchy_Level__c != null ? record.Hierarchy_Level__c : 'N/A'
                });
            }
        }
        
        return hierarchy;
    }
}