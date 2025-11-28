public without sharing class APFS_CoL3TeamDashboardController {
    
    /* --------------------------------------------------------------- */
    /* 1. TEAM SUMMARY – Based on the people Hierarchy                                   */
    /* --------------------------------------------------------------- */
    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getL3TeamDashboardData() {
        try {
            User cur = [SELECT Assigned_District__c FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
            
            List<User_Hierarchy_Management__c> l2Recs = [
                SELECT User__c FROM User_Hierarchy_Management__c
                WHERE Supervisor__c = :UserInfo.getUserId()
            ];
            Set<Id> l2Ids = new Set<Id>();
            for (User_Hierarchy_Management__c r : l2Recs) l2Ids.add(r.User__c);
            
            Integer l1Cnt = 0;
            if (!l2Ids.isEmpty()) {
                l1Cnt = [SELECT COUNT() FROM User_Hierarchy_Management__c WHERE Supervisor__c IN :l2Ids];
            }
            
            return new Map<String, Object>{
                'AssignedDistricts' => cur.Assigned_District__c,
                    'L2Count'           => l2Ids.size(),
                    'L1Count'           => l1Cnt
                    };
                        } catch (Exception e) {throw new AuraHandledException('Error retrieving team data: ' + e.getMessage());}
    }
    
    /* --------------------------------------------------------------- */
    /* 2. PERFORMANCE – BASED ON L1_User__c & L2_User__c FIELDS         */
    /* --------------------------------------------------------------- */
    @AuraEnabled(cacheable=true)
    public static Map<String, List<Map<String, Object>>> getL3TeamPerformance() {
        try {
            Id l3Id = UserInfo.getUserId();
            
            // 1. Get districts assigned to L3 user
            User l3User = [SELECT Assigned_District__c FROM User WHERE Id = :l3Id LIMIT 1];
            Set<String> districtSet = new Set<String>();
            if (String.isNotBlank(l3User.Assigned_District__c)) {
                for (String d : l3User.Assigned_District__c.split(';')) {
                    if (String.isNotBlank(d)) districtSet.add(d.trim());
                }
            }
            if (districtSet.isEmpty()) return emptyResult();
            
            // Initialize performance containers
            Map<Id, Map<String, Object>> l1PerfMap = new Map<Id, Map<String, Object>>();
            Map<Id, Map<String, Object>> l2PerfMap = new Map<Id, Map<String, Object>>();
            Set<Id> allUserIds = new Set<Id>();
            
            // 2. Process each district separately
            for (String district : districtSet) {
                
                // 2a. Query Applications for this district only
                List<Application__c> apps = [
                    SELECT Id, Application_Internal_Status__c, L1_User__c, L2_User__c
                    FROM Application__c
                    WHERE Contact__r.Class_Twelve_Exam_Centre_District__c = :district
                ];
                if (apps.isEmpty()) continue;
                
                Set<Id> appIds = new Set<Id>();
                Set<Id> l1UserIds = new Set<Id>();
                Set<Id> l2UserIds = new Set<Id>();
                
                for (Application__c a : apps) {
                    appIds.add(a.Id);
                    if (a.L1_User__c != null) l1UserIds.add(a.L1_User__c);
                    if (a.L2_User__c != null) l2UserIds.add(a.L2_User__c);
                }
                
                allUserIds.addAll(l1UserIds);
                allUserIds.addAll(l2UserIds);
                
                // 2b. Aggregate Application_Status_Comment__c to avoid too many rows
                List<AggregateResult> commentAgg = [
                    SELECT CreatedById, Hierarchy_Level__c, Application_Internal_Status__c, COUNT(Id) cnt
                    FROM Application_Status_Comment__c
                    WHERE Application__c IN :appIds
                    GROUP BY CreatedById, Hierarchy_Level__c, Application_Internal_Status__c
                ];
                
                // Map to store counts per user & status
                Map<String, Map<String, Integer>> userStatusCounts = new Map<String, Map<String, Integer>>();
                for (AggregateResult ar : commentAgg) {
                    Id userId = (Id) ar.get('CreatedById');
                    String level = (String) ar.get('Hierarchy_Level__c');
                    String status = (String) ar.get('Application_Internal_Status__c');
                    Integer cnt = (Integer) ar.get('cnt');
                    
                    String key = userId + ':' + level;
                    if (!userStatusCounts.containsKey(key)) userStatusCounts.put(key, new Map<String, Integer>());
                    Map<String, Integer> mapStatus = userStatusCounts.get(key);
                    mapStatus.put(status, cnt);
                }
                
                // 2c. Calculate performance for L1 users
                for (Id uid : l1UserIds) {
                    Map<String, Object> p = l1PerfMap.containsKey(uid) ? l1PerfMap.get(uid) : new Map<String, Object>{
                        'TotalAssigned' => 0, 'VC' => 0, 'NotSelected' => 0, 'OnHold' => 0, 'Unprocessed' => 0, 'Escalated' => 0
                            };
                                // Count assigned apps
                                Integer assigned = 0;
                    for (Application__c a : apps) if (a.L1_User__c == uid) assigned++;
                    p.put('TotalAssigned', ((Integer)p.get('TotalAssigned')) + assigned);
                    
                    // Count from comments
                    String key = uid + ':L1';
                    if (userStatusCounts.containsKey(key)) {
                        Map<String, Integer> mapStatus = userStatusCounts.get(key);
                        p.put('VC', ((Integer)p.get('VC')) + (mapStatus.containsKey('L1 Verification Cleared') ? mapStatus.get('L1 Verification Cleared') : 0));
                        p.put('NotSelected', ((Integer)p.get('NotSelected')) + (mapStatus.containsKey('Not Selected') ? mapStatus.get('Not Selected') : 0));
                        p.put('OnHold', ((Integer)p.get('OnHold')) + (mapStatus.containsKey('On Hold') ? mapStatus.get('On Hold') : 0));
                        p.put('Escalated', ((Integer)p.get('Escalated')) + (mapStatus.containsKey('L1 Escalated') ? mapStatus.get('L1 Escalated') : 0));
                    }
                    
                    // Unprocessed apps
                    Integer unprocessed = 0;
                    for (Application__c a : apps) if (a.L1_User__c == uid && a.Application_Internal_Status__c == 'To Be Reviewed') unprocessed++;
                    p.put('Unprocessed', ((Integer)p.get('Unprocessed')) + unprocessed);
                    
                    l1PerfMap.put(uid, p);
                }
                
                // 2d. Calculate performance for L2 users
                for (Id uid : l2UserIds) {
                    Map<String, Object> p = l2PerfMap.containsKey(uid) ? l2PerfMap.get(uid) : new Map<String, Object>{
                        'TotalAssigned' => 0, 'VC' => 0, 'NotSelected' => 0, 'OnHold' => 0, 'Unprocessed' => 0, 'Escalated' => 0
                            };
                                // Count assigned apps
                                Integer assigned = 0;
                    for (Application__c a : apps) if (a.L2_User__c == uid) assigned++;
                    p.put('TotalAssigned', ((Integer)p.get('TotalAssigned')) + assigned);
                    
                    // Count from comments
                    String key = uid + ':L2';
                    if (userStatusCounts.containsKey(key)) {
                        Map<String, Integer> mapStatus = userStatusCounts.get(key);
                        p.put('VC', ((Integer)p.get('VC')) + (mapStatus.containsKey('L2 Verification Cleared') ? mapStatus.get('L2 Verification Cleared') : 0));
                        p.put('NotSelected', ((Integer)p.get('NotSelected')) + (mapStatus.containsKey('Not Selected') ? mapStatus.get('Not Selected') : 0));
                        p.put('OnHold', ((Integer)p.get('OnHold')) + (mapStatus.containsKey('On Hold') ? mapStatus.get('On Hold') : 0));
                        p.put('Escalated', ((Integer)p.get('Escalated')) + (mapStatus.containsKey('L2 Escalated') ? mapStatus.get('L2 Escalated') : 0));
                    }
                    
                    // Unprocessed apps
                    Integer unprocessed = 0;
                    for (Application__c a : apps) if (a.L2_User__c == uid && a.Application_Internal_Status__c == 'L1 Verification Cleared') unprocessed++;
                    p.put('Unprocessed', ((Integer)p.get('Unprocessed')) + unprocessed);
                    
                    l2PerfMap.put(uid, p);
                }
            }
            
            // 3. Get user names
            Map<Id, String> userNameMap = new Map<Id, String>();
            if (!allUserIds.isEmpty()) {
                for (User u : [SELECT Id, Name FROM User WHERE Id IN :allUserIds]) {
                    userNameMap.put(u.Id, u.Name);
                }
            }
            
            // 4. Build final response
            List<Map<String, Object>> l1PerfList = new List<Map<String, Object>>();
            List<Map<String, Object>> l2PerfList = new List<Map<String, Object>>();
            
            for (Id uid : l1PerfMap.keySet()) {
                Map<String, Object> p = l1PerfMap.get(uid);
                p.put('Name', userNameMap.get(uid));
                p.put('UserId', uid);
                l1PerfList.add(p);
            }
            
            for (Id uid : l2PerfMap.keySet()) {
                Map<String, Object> p = l2PerfMap.get(uid);
                p.put('Name', userNameMap.get(uid));
                p.put('UserId', uid);
                l2PerfList.add(p);
            }
            
            return new Map<String, List<Map<String, Object>>>{
                'L1' => l1PerfList,
                    'L2' => l2PerfList
                    };
                        
                        } catch (Exception e) {throw new AuraHandledException('Error retrieving performance: ' + e.getMessage());}
    }
    
    // Helper: Return empty result when no districts
    private static Map<String, List<Map<String, Object>>> emptyResult() {
        return new Map<String, List<Map<String, Object>>>{
            'L1' => new List<Map<String, Object>>(),
                'L2' => new List<Map<String, Object>>()
                };
                    }
    
    /* --------------------------------------------------------------- */
    /* Helper: Calculate performance for a user at a level             */
    /* --------------------------------------------------------------- */
    private static Map<String, Object> calculateUserPerformance(
        Id userId, String level,
        List<Application__c> allApps,
        List<Application_Status_Comment__c> allComments) {
            
            Integer totalAssigned = 0;
            List<Application__c> userApps = new List<Application__c>();
            
            for (Application__c a : allApps) {Boolean isAssigned = (level == 'L1' && a.L1_User__c == userId) || (level == 'L2' && a.L2_User__c == userId); if (isAssigned) {userApps.add(a);totalAssigned++;}}
            
            // VC / Not Selected / On Hold / Escalated – from comments
            Integer vc = 0, notSel = 0, onHold = 0, escalated = 0;
            String vcStatus = level == 'L1' ? 'L1 Verification Cleared' : 'L2 Verification Cleared';
            String escalatedStatus = level == 'L1' ? 'L1 Escalated' : 'L2 Escalated';
            
            for (Application_Status_Comment__c c : allComments) {
                if (c.CreatedById != userId) continue;
                
                if (c.Application_Internal_Status__c == vcStatus && c.Hierarchy_Level__c == level) vc++;
                if (c.Application_Internal_Status__c == 'Not Selected' && c.Hierarchy_Level__c == level) notSel++;
                if (c.Application_Internal_Status__c == 'On Hold' && c.Hierarchy_Level__c == level) onHold++;
                if (c.Application_Internal_Status__c == escalatedStatus && c.Hierarchy_Level__c == level) escalated++;
            }
            
            // Unprocessed
            Integer unprocessed = 0;
            
            for (Application__c a : userApps) {
                String cur = a.Application_Internal_Status__c;
                if (level == 'L1' && cur == 'To Be Reviewed')               unprocessed++;
                if (level == 'L2' && cur == 'L1 Verification Cleared')      unprocessed++;
            }
            
            return new Map<String, Object>{ 'TotalAssigned' => totalAssigned,'VC' => vc, 'NotSelected'=> notSel, 'OnHold'=> onHold,'Unprocessed' => unprocessed,'Escalated'=> escalated};}
    
    
    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getApplicationsByDay(Date startDate, Date endDate, String profile) {
        try {
            Id l3Id = UserInfo.getUserId();
            
            // 1. Get districts
            User l3User = [SELECT Assigned_District__c FROM User WHERE Id = :l3Id LIMIT 1];
            Set<String> districtSet = new Set<String>();
            if (String.isNotBlank(l3User.Assigned_District__c)) {
                for (String d : l3User.Assigned_District__c.split(';')) {
                    if (String.isNotBlank(d)) districtSet.add(d.trim());
                }
            }
            if (districtSet.isEmpty()) return new List<Map<String, Object>>();
            
            // 2. Get applications under these districts
            List<Application__c> apps = [
                SELECT Id, L1_User__c, L2_User__c
                FROM Application__c
                WHERE Contact__r.Class_Twelve_Exam_Centre_District__c IN :districtSet
            ];
            if (apps.isEmpty()) return new List<Map<String, Object>>();
            
            // 3. Collect users based on profile level
            Set<Id> userIds = new Set<Id>();
            for (Application__c a : apps) {
                if (profile == 'L1' && a.L1_User__c != null) userIds.add(a.L1_User__c);
                if (profile == 'L2' && a.L2_User__c != null) userIds.add(a.L2_User__c);
            }
            if (userIds.isEmpty()) return new List<Map<String, Object>>();
            
            // 4. Define status filters
            Set<String> relevantStatuses = new Set<String>();
            if (profile == 'L1') {
                relevantStatuses.addAll(new List<String>{
                    'L1 Verification Cleared','Not Selected','On Hold','L1 Escalated'
                        });
            } else if (profile == 'L2') {
                relevantStatuses.addAll(new List<String>{
                    'L2 Verification Cleared','Not Selected','On Hold','L2 Escalated'
                        });
            }
            
            // Convert Date → full-day Datetime
            Datetime startDT = Datetime.newInstance(startDate.year(), startDate.month(), startDate.day());
            Datetime endDT   = Datetime.newInstance(endDate.year(), endDate.month(), endDate.day(), 23, 59, 59);
            
            // 5. GROUPED QUERY — prevents row limit issues
            List<AggregateResult> aggResults = [
                SELECT DAY_ONLY(CreatedDate) day, COUNT(Id) cnt
                FROM Application_Status_Comment__c
                WHERE CreatedById IN :userIds
                AND Application_Internal_Status__c IN :relevantStatuses
                AND Hierarchy_Level__c = :profile
                AND CreatedDate >= :startDT
                AND CreatedDate <= :endDT
                GROUP BY DAY_ONLY(CreatedDate)
                ORDER BY DAY_ONLY(CreatedDate)
            ];
            
            // 6. Build response
            List<Map<String, Object>> result = new List<Map<String, Object>>();
            for (AggregateResult ar : aggResults) {
                Date d = (Date) ar.get('day');
                Datetime dt = Datetime.newInstance(d, Time.newInstance(0, 0, 0, 0));
                
                result.add(new Map<String, Object>{
                    'day'   => dt.format('dd/MM/yyyy'),
                        'status'=> 'Processed Applications',
                        'count' => (Integer) ar.get('cnt')
                        });
            }
            
            return result;
            
        } catch (Exception e) {
            throw new AuraHandledException('Error retrieving chart data: ' + e.getMessage());
        }
    }
    
    
    
}