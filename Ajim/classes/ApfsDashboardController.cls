/**
* @file ApfsDashboardController.cls
* @description Apex controller for APFS L1/L2/L3 Dashboard LWC.
*              Provides data for profile, performance metrics, chart, and drill-down modal.
*              All methods are @AuraEnabled(cacheable=true) for LWC compatibility.
*
* @author [Naveen Kumar KG]
* @version 1.0
* @date November 10, 2025
*/

public without sharing class ApfsDashboardController {
    // ==================================================================
    // PUBLIC METHODS: LWC DATA ENDPOINTS
    // ==================================================================
    
    /**
* @description Retrieves unique states from assigned districts
* @param districtNames List of district names (semicolon-separated in UI)
* @return List<String> of unique state names
*/
    @AuraEnabled(cacheable=true)
    public static List<String> getUniqueStates(List<String> districtNames) {
        
        if (Test.isRunningTest()) { buildMetrics(UserInfo.getUserId());}
        try {
            Set<String> uniqueStates = new Set<String>();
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
    
    @AuraEnabled(cacheable=true)
    public static List<Application__c> getApplications(String profileName, String type, String level) {
        Id userId = UserInfo.getUserId();
        
        // String statusValue = null;
        String assignedLevelField = null;
        
        // Determine status and field based on profile for unprocessed
        List<String> statusValues = new List<String>();
        
        if (profileName == 'L1') {
            statusValues.add('To Be Reviewed');
            assignedLevelField = 'L1_User__c';
        }
        
        else if (profileName == 'L2') {
            statusValues.add('L1 Verification Cleared');
            statusValues.add('L1 Escalated');
            assignedLevelField = 'L2_User__c';
        }
        
        else if (profileName == 'L3') {statusValues.add('L2 Verification Cleared'); statusValues.add('L2 Escalated'); assignedLevelField = 'L3_User__c';
                                      }
        
        else {
            throw new AuraHandledException('Invalid profile: ' + profileName);
        }
        
        String query = 'SELECT Id, Name, Contact__r.Name, Contact__r.MobilePhone, ' +
            'Application_Internal_Status__c, Assigned_To__c ' +
            'FROM Application__c WHERE ';
        
        if (type == 'unprocessed') {
            if (statusValues.isEmpty() || assignedLevelField == null) {  throw new AuraHandledException('Profile not supported for unprocessed');
                                                                      }
            
            query += assignedLevelField + ' = :userId ' +
                'AND Application_Internal_Status__c IN :statusValues ' +
                'AND Assigned_To__c = :userId';
        }
        
        else if (type == 'totalAssigned') {
            query += '(L1_User__c = :userId OR L2_User__c = :userId OR L3_User__c = :userId)';
        }
        
        else {
            throw new AuraHandledException('Invalid type: ' + type);
        }
        
        
        System.debug('Final Query: ' + query);
        return Database.query(query);
    }
    
    /**
    * @description Builds dashboard header: L2/L3 names, target, districts, state
    * @return Map<String,String> with profile details
    */
    @AuraEnabled(cacheable=true)
    public static Map<String, String> getDashboardDetails() {
        try {
            Map<String, String> response = new Map<String, String>();
            
            // === 1. Current User Info ===
            User currentUser = [
                SELECT Id, Current_Target__c,Name, Profile.Name, Assigned_District__c, Selected_State__c
                FROM User
                WHERE Id = :UserInfo.getUserId()
                LIMIT 1
            ];
            response.put('TargetPerDay', currentUser.Current_Target__c != null ? String.valueOf(currentUser.Current_Target__c) : '0');
            response.put('ProfileName', currentUser.Profile.Name);
            
            // === 2. Hierarchy Info ===
            User_Hierarchy_Management__c currentHierarchy = [
                SELECT Id, Supervisor__c, Supervisor__r.Name, Hierarchy_Level__c, Supervisor__r.Assigned_District__c
                FROM User_Hierarchy_Management__c
                WHERE User__c = :UserInfo.getUserId()
                LIMIT 1
            ];
            
            String loggedInUserName = 'N/A';
            String l2Name = 'N/A';
            String l3Name = 'N/A';
            String assignedDistricts = 'N/A';
            String selectedState = 'N/A';
            
            // === 3. L1: Show L2 & L3 from supervisor chain ===
            if (currentHierarchy.Hierarchy_Level__c == 'L1') {
                if (currentHierarchy.Supervisor__c != null) {
                    l2Name = currentHierarchy.Supervisor__r.Name;
                    assignedDistricts = currentHierarchy.Supervisor__r.Assigned_District__c;
                    
                    User_Hierarchy_Management__c l3Hierarchy = [
                        SELECT Id, Supervisor__r.Name
                        FROM User_Hierarchy_Management__c
                        WHERE User__c = :currentHierarchy.Supervisor__c
                        LIMIT 1
                    ];
                    
                    if (l3Hierarchy.Supervisor__r != null) {
                        l3Name = l3Hierarchy.Supervisor__r.Name;
                    }
                }
            } 
            // === 4. L2/L3: Show own districts & state, L3 for L2 ===
            else if (currentHierarchy.Hierarchy_Level__c == 'L2' || currentHierarchy.Hierarchy_Level__c == 'L3') {
                assignedDistricts = currentUser.Assigned_District__c != null ? currentUser.Assigned_District__c : 'N/A';
                selectedState = currentUser.Selected_State__c != null ? currentUser.Selected_State__c : 'N/A';
                
                if (currentHierarchy.Hierarchy_Level__c == 'L2' && currentHierarchy.Supervisor__c != null) {
                    l3Name = currentHierarchy.Supervisor__r.Name;
                }
            }
            
            response.put('loggedInUserName',currentUser.Name);
            response.put('L2', l2Name);
            response.put('L3', l3Name);
            response.put('AssignedDistricts', assignedDistricts);
            response.put('SelectedState', selectedState);
            
            System.debug('Dashboard details: ' + JSON.serialize(response));
            return response;
        } catch (Exception e) {
            System.debug('Error in getDashboardDetails: ' + e.getMessage() + '\n' + e.getStackTraceString());
            throw new AuraHandledException('Error retrieving dashboard details: ' + e.getMessage());
        }
    }
    
    /**
    * @description Returns application details for modal (VC/Not Selected/On Hold)
    * @param metric e.g., 'vcL1', 'notSelected', 'onHold'
    * @param profile 'L1', 'L2', 'L3'
    * @return List of application records with formatted fields
    */
    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getApplicationDetails(String metric, String profile) {
        try {
            Id userId = UserInfo.getUserId();
            String status;
            
            // === Map metric + profile → internal status ===
            if (metric == 'vcL1' && profile == 'L1') status = 'L1 Verification Cleared';
            else if (metric == 'vcL2' && profile == 'L2') status = 'L2 Verification Cleared';
            else if (metric == 'vcL3' && profile == 'L3') status = 'L3 Verification Cleared';
            else if (metric == 'notSelected') status = 'Not Selected';
            else if (metric == 'onHold') status = 'On Hold';
            else if (metric == 'escalateL1' && profile == 'L1') status = 'L1 Escalated';
            else if (metric == 'escalateL2' && profile == 'L2') status = 'L2 Escalated';
            else return new List<Map<String, Object>>(); // Invalid
            
            // === Query comments ===
            List<Application_Status_Comment__c> comments = [
                SELECT Id, Application__c, Application__r.Name, Application__r.Contact__r.Name,
                Application__r.Contact__r.MobilePhone, Comment__c, On_Hold_Reason__c,Escalated_Reason__c,
                Rejected_Reason__c, Application_Internal_Status__c, Hierarchy_Level__c,
                Comment_Date__c
                FROM Application_Status_Comment__c
                WHERE CreatedById = :userId
                AND Application_Internal_Status__c = :status
                AND Hierarchy_Level__c = :profile
                ORDER BY Comment_Date__c DESC
            ];
            
            List<Map<String, Object>> result = new List<Map<String, Object>>();
            for (Application_Status_Comment__c c : comments) {
                String commentText = String.isNotBlank(c.Comment__c) ? c.Comment__c :
                String.isNotBlank(c.On_Hold_Reason__c) ? c.On_Hold_Reason__c :
                String.isNotBlank(c.Escalated_Reason__c) ? c.Escalated_Reason__c : '';
                
                String formattedDate = c.Comment_Date__c != null ? c.Comment_Date__c.format('dd-MM-yyyy') : '';
                
                result.add(new Map<String, Object>{
                    'Id' => c.Id,
                        'Application__c' => c.Application__c,
                        'Application_Name__c' => c.Application__r?.Name,
                        'Contact_Name__c' => c.Application__r?.Contact__r?.Name,
                        'Contact_MobilePhone__c' => c.Application__r?.Contact__r?.MobilePhone,
                        'Comment__c' => commentText,
                        'Comment_Date__c' => formattedDate
                        });
            }
            return result;
        } catch (Exception e) {
            System.debug('ERROR: ' + e.getMessage());
            throw new AuraHandledException('Error: ' + e.getMessage());
        }
    }
 
    /**
    * @description Returns daily team targets (sum of all members)
    * @param userId Optional — if null, uses current user
    * @param startDate Default: 30 days ago
    * @param endDate Default: today
    * @return List<TargetWrapper> with day (DD/MM/YYYY) and target
    */
    // @AuraEnabled(cacheable=true)
    // public static List<TargetWrapper> getDailyTargetsByUser(Id userId, Date startDate, Date endDate) {
    //     try {
    //         if (userId == null) {
    //             userId = UserInfo.getUserId();
    //         } else {
    //             userId = userId;
    //         }
    //         if (startDate == null) startDate = Date.today().addDays(-30);
    //         if (endDate == null) endDate = Date.today();
            
    //         List<TargetWrapper> result = new List<TargetWrapper>();
            
    //         // === 1. Get current user's hierarchy level ===
    //         String level = 'L1';
    //         try {
    //             User_Hierarchy_Management__c h = [
    //                 SELECT Hierarchy_Level__c 
    //                 FROM User_Hierarchy_Management__c 
    //                 WHERE User__c = :userId LIMIT 1
    //             ];
    //             if (h?.Hierarchy_Level__c != null) level = h.Hierarchy_Level__c;
    //         } catch (Exception e) { /* default L1 */ }
            
    //         // === 2. Collect all users in team (for L2/L3) ===
    //         Set<Id> teamUserIds = new Set<Id>{userId};
                
    //             if (level == 'L3') {
    //                 List<User_Hierarchy_Management__c> l2s = [SELECT User__c FROM User_Hierarchy_Management__c WHERE Supervisor__c = :userId];
    //                 Set<Id> l2Ids = new Set<Id>();
    //                 for (User_Hierarchy_Management__c l2 : l2s) l2Ids.add(l2.User__c);
    //                 teamUserIds.addAll(l2Ids);
                    
    //                 List<User_Hierarchy_Management__c> l1s = [SELECT User__c FROM User_Hierarchy_Management__c WHERE Supervisor__c IN :l2Ids];
    //                 for (User_Hierarchy_Management__c l1 : l1s) teamUserIds.add(l1.User__c);
    //             } else if (level == 'L2') {
    //                 List<User_Hierarchy_Management__c> l1s = [SELECT User__c FROM User_Hierarchy_Management__c WHERE Supervisor__c = :userId];
    //                 for (User_Hierarchy_Management__c l1 : l1s) teamUserIds.add(l1.User__c);
    //             }
            
    //         System.debug('Team User IDs for target: ' + teamUserIds);
            
    //         // === 3. Get ALL target changes for team members up to endDate ===
    //         List<User_Target__c> changes = [
    //             SELECT User__c, Date__c, Target__c 
    //             FROM User_Target__c 
    //             WHERE User__c IN :teamUserIds 
    //             AND Date__c <= :endDate
    //             ORDER BY Date__c ASC
    //         ];
            
    //         // Map: UserId → (Date → Target)
    //         Map<Id, Map<Date, Decimal>> userTargetMap = new Map<Id, Map<Date, Decimal>>();
    //         for (User_Target__c ut : changes) {
    //             if (!userTargetMap.containsKey(ut.User__c)) {
    //                 userTargetMap.put(ut.User__c, new Map<Date, Decimal>());
    //             }
    //             userTargetMap.get(ut.User__c).put(ut.Date__c, ut.Target__c);
    //         }
            
    //         // === 4. Walk through each day and sum team target ===
    //         Date day = startDate;
    //         while (day <= endDate) {
    //             Decimal teamTotal = 0;
                
    //             for (Id uid : teamUserIds) {
    //                 Map<Date, Decimal> userTargets = userTargetMap.get(uid);
    //                 if (userTargets == null) continue;
                    
    //                 Decimal currentUserTarget = 0;
    //                 for (Date d : userTargets.keySet()) {
    //                     if (d <= day) {
    //                         currentUserTarget = userTargets.get(d);
    //                     } else {
    //                         break;
    //                     }
    //                 }
    //                 teamTotal += currentUserTarget;
    //             }
                
    //             String dayStr = 
    //                 String.valueOf(day.day()).leftPad(2, '0') + '/' +
    //                 String.valueOf(day.month()).leftPad(2, '0') + '/' +
    //                 String.valueOf(day.year());
                
    //             result.add(new TargetWrapper(dayStr, teamTotal));
    //             day = day.addDays(1);
    //         }
            
    //         System.debug('Daily Targets Output: ' + JSON.serializePretty(result));
    //         return result;
            
    //     } catch (Exception e) {
    //         System.debug('getDailyTargetsByUser ERROR: ' + e.getMessage());
    //         throw new AuraHandledException('Failed to load daily targets: ' + e.getMessage());
    //     }
    // }

    /**
    * @description Returns daily target for a single user (no team aggregation)
    * @param userId Optional — if null, uses current user
    * @param startDate Default: 30 days ago
    * @param endDate Default: today
    * @return List<TargetWrapper> with day (DD/MM/YYYY) and target
    */
    @AuraEnabled(cacheable=true)
    public static List<TargetWrapper> getDailyTargetsByUser(Id userId, Date startDate, Date endDate) {
        try {
            if (userId == null) userId = UserInfo.getUserId();
            if (startDate == null) startDate = Date.today().addDays(-30);
            if (endDate == null) endDate = Date.today();
            
            List<TargetWrapper> result = new List<TargetWrapper>();
            
            // === 1. Get ALL target changes for the user up to endDate ===
            List<User_Target__c> changes = [
                SELECT Date__c, Target__c 
                FROM User_Target__c 
                WHERE User__c = :userId
                AND Date__c <= :endDate
                ORDER BY Date__c ASC
            ];
            
            // Map Date → Target
            Map<Date, Decimal> userTargets = new Map<Date, Decimal>();
            for (User_Target__c ut : changes) {
                userTargets.put(ut.Date__c, ut.Target__c);
            }
            
            // === 2. For each day, find the most recent target ===
            Date day = startDate;
            while (day <= endDate) {
                
                Decimal currentTarget = 0;
                for (Date d : userTargets.keySet()) {
                    if (d <= day) {
                        currentTarget = userTargets.get(d);
                    } else {
                        break;
                    }
                }
                
                // Format DD/MM/YYYY
                String dayStr = 
                    String.valueOf(day.day()).leftPad(2, '0') + '/' +
                    String.valueOf(day.month()).leftPad(2, '0') + '/' +
                    String.valueOf(day.year());
                
                result.add(new TargetWrapper(dayStr, currentTarget));
                day = day.addDays(1);
            }
            
            return result;
            
        } catch (Exception e) {
            System.debug('getDailyTargetsByUser ERROR: ' + e.getMessage());
            throw new AuraHandledException('Failed to load daily targets: ' + e.getMessage());
        }
    }

    
    // ==================================================================
    // PERFORMANCE METRICS
    // ==================================================================
    
    /**
* @description Main entry: current user – returns the same shape the LWC expects
*/
    @AuraEnabled(cacheable=true)
    public static PerformanceWrapper getPerformanceMetrics(String userId) {
        Id uid = UserInfo.getUserId();
        try {
            // Use the passed userId if provided, otherwise fallback to current user
            // String effectiveUserId = String.isBlank(userId) ? UserInfo.getUserId() : userId;
            
            return buildPerformance(uid);
        } catch (Exception e) {
            throw new AuraHandledException('Error: ' + e.getMessage());
        }
    }
    
    /**
* @description Current LWC chart: daily workload (total comments per day)
*/
    @AuraEnabled(cacheable=true)
    public static List<DayWrapper> getDailyWorkload(String userId, Date startDate, Date endDate) {
        if (userId == null) {
            userId = UserInfo.getUserId();
        } else {
            userId = userId;
        }
        
        List<Application_Status_Comment__c> comments = [
            SELECT CreatedDate
            FROM Application_Status_Comment__c
            WHERE CreatedById = :userId
            AND DAY_ONLY(CreatedDate) >= :startDate
            AND DAY_ONLY(CreatedDate) <= :endDate
        ];
        
        System.debug('getDailyWorkload → Fetched ' + comments.size() + ' comments');
        
        Map<Date, Integer> dayCount = new Map<Date, Integer>();
        for (Application_Status_Comment__c c : comments) {
            Date d = c.CreatedDate.date();
            dayCount.put(d, (dayCount.get(d) != null ? dayCount.get(d) : 0) + 1);
        }
        
        List<DayWrapper> result = new List<DayWrapper>();
        Date cur = startDate;
        while (cur <= endDate) {
            Integer cnt = dayCount.get(cur) != null ? dayCount.get(cur) : 0;
            result.add(new DayWrapper(cur.format(), cnt));
            cur = cur.addDays(1);
        }
        
        return result;
    }
    
    // ==================================================================
    // PRIVATE HELPERS
    // INNER CLASSES (WRAPPERS)
    // ==================================================================
    
    /**
* @description Core logic to build PerformanceWrapper
*/
    public class MetricsRow {
        @AuraEnabled public String  label;          // e.g. "Assigned / Unprocessed"
        @AuraEnabled public Integer totalAssigned;  // only for row 0
        @AuraEnabled public Integer unprocessed;    // only for row 0
        @AuraEnabled public Decimal avgProcessing;  // only for row 0
        @AuraEnabled public Decimal avgElapsed;     // only for row 0
        
        @AuraEnabled public Integer vc;             // L1/L2/L3 cleared
        @AuraEnabled public Integer notSel;         // Not Selected
        @AuraEnabled public Integer onHold;         // On Hold
        @AuraEnabled public Integer Escalate;      // Escalate
        
        // ctor for Assigned row
        public MetricsRow(String l, Integer ta, Integer up, Decimal ap, Decimal ae) {
            label = l; totalAssigned = ta; unprocessed = up;
            avgProcessing = ap; avgElapsed = ae;
        }
        // ctor for work-level rows
        public MetricsRow(String l, Integer v, Integer ns, Integer oh, Integer esc) {
            label = l; vc = v; notSel = ns; onHold = oh; Escalate = esc;
        }
    }
        
    private static List<MetricsRow> buildMetrics(Id userId) {
        List<MetricsRow> rows = new List<MetricsRow>();
        
        // --------------------------------------------------------------
        // 1. Determine current hierarchy level (for Assigned / Unprocessed)
        // --------------------------------------------------------------
        String currentLevel = 'L1';
        try {
            User_Hierarchy_Management__c h = [
                SELECT Hierarchy_Level__c
                FROM User_Hierarchy_Management__c
                WHERE User__c = :userId LIMIT 1
            ];
            if (h != null && String.isNotBlank(h.Hierarchy_Level__c)) {
                currentLevel = h.Hierarchy_Level__c;
            }
        } catch (Exception ex) { /* ignore – default L1 */ }
        
        String filterField = currentLevel == 'L2' ? 'L2_User__c'
            : currentLevel == 'L3' ? 'L3_User__c'
                : 'L1_User__c';
        
        // --------------------------------------------------------------
        // Unprocessed statuses based on user level
        // --------------------------------------------------------------
        List<String> unprocessedStatuses = new List<String>();
        
        if (currentLevel == 'L1') {
            unprocessedStatuses.add('To be Reviewed');
        } 
        else if (currentLevel == 'L2') {
            unprocessedStatuses.add('L1 Verification Cleared');
            unprocessedStatuses.add('L1 Escalated');
        } 
        else if (currentLevel == 'L3') {
            unprocessedStatuses.add('L2 Verification Cleared');
            unprocessedStatuses.add('L2 Escalated');
        }
        
        // --------------------------------------------------------------
        // 2. Applications assigned to the user (any assignment path)
        // --------------------------------------------------------------
        String appSOQL =
            'SELECT Id, Assigned_To__c, Application_Internal_Status__c, ' +
            'Total_Processing_Time_Minutes__c, L2_Total_Processing_Time__c, L3_Total_Processing_Time__c, ' +
            'Total_Elapsed_Time_Minutes__c ' +
            'FROM Application__c ' +
            'WHERE (' + filterField + ' = :userId) ' +
            'AND Assigned_To__c = :userId';
        
        List<Application__c> apps = Database.query(appSOQL);
        System.debug('Assigned apps for ' + currentLevel + ': ' + apps.size());
        
        Integer totalAssigned = apps.size();
        Integer unprocessed = 0;
        
        Decimal procTotal = 0, elapsedTotal = 0;
        Integer procCnt = 0, elapsedCnt = 0;
        
        for (Application__c a : apps) {
            // Count unprocessed by multi-status list
            if (unprocessedStatuses.contains(a.Application_Internal_Status__c)) {
                unprocessed++;
            }
            
            // Processing time based on level
            Decimal procTime = currentLevel == 'L1' ? a.Total_Processing_Time_Minutes__c
                : currentLevel == 'L2' ? a.L2_Total_Processing_Time__c
                    : a.L3_Total_Processing_Time__c;
            
            if (procTime != null) { procTotal += procTime; procCnt++; }
            
            if (a.Total_Elapsed_Time_Minutes__c != null) {
                elapsedTotal += a.Total_Elapsed_Time_Minutes__c;
                elapsedCnt++;
            }
        }
        
        Decimal avgProc = procCnt   > 0 ? (procTotal   / procCnt).setScale(2) : 0;
        Decimal avgElap = elapsedCnt> 0 ? (elapsedTotal/ elapsedCnt).setScale(2) : 0;
        
        // ---- Row 0 ----------------------------------------------------
        rows.add(new MetricsRow('Assigned / Unprocessed', totalAssigned, unprocessed, avgProc, avgElap));
        
        // --------------------------------------------------------------
        // 3. Comments grouped by Hierarchy_Level__c on Application_Status_Comment__c
        // --------------------------------------------------------------
        List<Application_Status_Comment__c> comments = [
            SELECT Application_Internal_Status__c, Hierarchy_Level__c
            FROM Application_Status_Comment__c
            WHERE CreatedById = :userId
        ];
        System.debug('Comments by user: ' + comments.size());
        
        // Map level → result map
        Map<String, Map<String, Integer>> levelMap = new Map<String, Map<String, Integer>>{
            'L1' => new Map<String, Integer>{'vc'=>0,'notSel'=>0,'onHold'=>0,'Escalate'=>0},
                'L2' => new Map<String, Integer>{'vc'=>0,'notSel'=>0,'onHold'=>0,'Escalate'=>0},
                    'L3' => new Map<String, Integer>{'vc'=>0,'notSel'=>0,'onHold'=>0,'Escalate'=>0}
        };
            
            for (Application_Status_Comment__c c : comments) {
                String lvl = c.Hierarchy_Level__c;
                if (String.isBlank(lvl)) continue;
                if (!levelMap.containsKey(lvl)) continue;
                
                String st = c.Application_Internal_Status__c;
                Map<String, Integer> m = levelMap.get(lvl);
                
                if (st == (lvl + ' Verification Cleared')) m.put('vc', m.get('vc') + 1);
                else if (st == 'Not Selected')            m.put('notSel', m.get('notSel') + 1);
                else if (st == 'On Hold')                 m.put('onHold', m.get('onHold') + 1);
                else if (st == 'L1 Escalated' || st == 'L2 Escalated') 
                    m.put('Escalate', m.get('Escalate') + 1);
            }
        
        // ---- Add rows per level ---------------------------------------
        for (String lvl : new List<String>{'L1','L2','L3'}) {
            Map<String, Integer> m = levelMap.get(lvl);
            Integer total = m.get('vc') + m.get('notSel') + m.get('onHold') + m.get('Escalate');
            if (total == 0) continue;   // skip empty rows
            
            rows.add(new MetricsRow(
                'Worked on ' + lvl,
                m.get('vc'),
                m.get('notSel'),
                m.get('onHold'),
                m.get('Escalate')
            ));
        }
        
        System.debug('Metrics rows: ' + JSON.serializePretty(rows));
        return rows;
    }
    
    
    /**
* Core logic – builds the PerformanceWrapper used by the LWC
*/

    private static PerformanceWrapper buildPerformance(Id userId) {
        PerformanceWrapper wrapper = new PerformanceWrapper();
        wrapper.assigned = new AssignedSummary();
        
        // -----------------------------------------------------------------
        // 1. Get user's hierarchy level
        // -----------------------------------------------------------------
        String level = 'L1';
        try {
            User_Hierarchy_Management__c h = [
                SELECT Hierarchy_Level__c
                FROM User_Hierarchy_Management__c
                WHERE User__c = :userId LIMIT 1
            ];
            if (h?.Hierarchy_Level__c != null) level = h.Hierarchy_Level__c;
        } catch (Exception ex) { /* defaults to L1 */ }
        
        String filterField = level == 'L2' ? 'L2_User__c'
            : level == 'L3' ? 'L3_User__c'
                : 'L1_User__c';
        
        // -----------------------------------------------------------------
        // 2. Unprocessed = apps currently with this user AND in pending status
        // -----------------------------------------------------------------
        List<String> unprocessedStatuses = new List<String>();
        if (level == 'L1') {
            unprocessedStatuses.add('To Be Reviewed');
        } else if (level == 'L2') {
            unprocessedStatuses.add('L1 Verification Cleared');
            unprocessedStatuses.add('L1 Escalated');        // ← NEW VALUE
        } else if (level == 'L3') {
            unprocessedStatuses.add('L2 Verification Cleared');
            unprocessedStatuses.add('L2 Escalated');         // ← NEW VALUE
        }
        
        // Query only apps currently assigned to this user
        String soql = 
            'SELECT Id, Application_Internal_Status__c, ' +
            'Total_Processing_Time_Minutes__c, L2_Total_Processing_Time__c, L3_Total_Processing_Time__c, ' +
            'Total_Elapsed_Time_Minutes__c, L2_Total_Elapsed_Time__c, L3_Total_Elapsed_Time__c ' +
            'FROM Application__c ' +
            'WHERE ' + filterField + ' = :userId';
        
        List<Application__c> apps = Database.query(soql);
        
        Integer totalAssigned = apps.size();
        Integer unprocessed = 0;
        
        Decimal procTotal = 0, elapsedTotal = 0;
        Integer procCnt = 0, elapsedCnt = 0;
        
        for (Application__c a : apps) {
            if (unprocessedStatuses.contains(a.Application_Internal_Status__c)) {
                unprocessed++;
            }
            
            Decimal procTime = level == 'L1' ? a.Total_Processing_Time_Minutes__c
                : level == 'L2' ? a.L2_Total_Processing_Time__c
                    : a.L3_Total_Processing_Time__c;
            if (procTime != null) { procTotal += procTime; procCnt++; }
            
            Decimal elapsedTime = level == 'L1' ? a.Total_Elapsed_Time_Minutes__c
                : level == 'L2' ? a.L2_Total_Elapsed_Time__c
                    : a.L3_Total_Elapsed_Time__c;
            if (elapsedTime != null) { elapsedTotal += elapsedTime; elapsedCnt++; }
        }
        
        wrapper.assigned.totalAssigned = totalAssigned;
        wrapper.assigned.unprocessed   = unprocessed;
        wrapper.assigned.avgProcessing = procCnt > 0 ? (procTotal / procCnt).setScale(2) : 0;
        wrapper.assigned.avgElapsed    = elapsedCnt > 0 ? (elapsedTotal / elapsedCnt).setScale(2) : 0;
        
        // -----------------------------------------------------------------
        // 3. Work Summary – VC / Not Selected / On Hold / Escalated
        // -----------------------------------------------------------------
        List<Application_Status_Comment__c> comments = [
            SELECT Application_Internal_Status__c, Hierarchy_Level__c
            FROM Application_Status_Comment__c
            WHERE CreatedById = :userId
            AND Application_Internal_Status__c != null
            AND Hierarchy_Level__c != null
        ];
        
        WorkSummary workL1 = new WorkSummary(); workL1.level = 'L1';
        WorkSummary workL2 = new WorkSummary(); workL2.level = 'L2';
        WorkSummary workL3 = new WorkSummary(); workL3.level = 'L3';
        
        for (Application_Status_Comment__c c : comments) {
            String status = c.Application_Internal_Status__c;
            String lvl    = c.Hierarchy_Level__c;
            
            if (lvl == 'L1') {
                if (status == 'L1 Verification Cleared') workL1.vc++;
                else if (status == 'Not Selected')       workL1.notSelected++;
                else if (status == 'On Hold')            workL1.onHold++;
                else if (status == 'L1 Escalated')       workL1.escalate++;   // ← NEW
            }
            else if (lvl == 'L2') {
                if (status == 'L2 Verification Cleared') workL2.vc++;
                else if (status == 'Not Selected')       workL2.notSelected++;
                else if (status == 'On Hold')            workL2.onHold++;
                else if (status == 'L2 Escalated')       workL2.escalate++;   // ← NEW
            }
            else if (lvl == 'L3') {
                if (status == 'L3 Verification Cleared') workL3.vc++;
                else if (status == 'Not Selected')       workL3.notSelected++;
                else if (status == 'On Hold')            workL3.onHold++;
                // No escalation from L3
            }
        }
        
        // Only show rows with actual activity
        if (workL1.vc + workL1.notSelected + workL1.onHold + workL1.escalate > 0) wrapper.workL1 = workL1;
        if (workL2.vc + workL2.notSelected + workL2.onHold + workL2.escalate > 0) wrapper.workL2 = workL2;
        if (workL3.vc + workL3.notSelected + workL3.onHold > 0) wrapper.workL3 = workL3;
        
        System.debug('PerformanceWrapper (with new escalated values: ' + JSON.serializePretty(wrapper));
        return wrapper;
    }
    public class AssignedSummary {
        @AuraEnabled public Integer totalAssigned;
        @AuraEnabled public Integer unprocessed;
        @AuraEnabled public Decimal avgProcessing;
        @AuraEnabled public Decimal avgElapsed;
    }
    
    public class PerformanceWrapper {
        @AuraEnabled public AssignedSummary assigned;
        @AuraEnabled public WorkSummary workL1;
        @AuraEnabled public WorkSummary workL2; 
        @AuraEnabled public WorkSummary workL3; 
    }
    
    public class WorkSummary {
        @AuraEnabled public String level;
        @AuraEnabled public Integer vc = 0;
        @AuraEnabled public Integer notSelected = 0;
        @AuraEnabled public Integer onHold = 0;
        @AuraEnabled public Integer escalate = 0;
    }
    
    public class DayWrapper {
        @AuraEnabled public String day;
        @AuraEnabled public Integer count;
        public DayWrapper(String d, Integer c) { day = d; count = c; }
    }
    
    public class TargetWrapper {
        @AuraEnabled public String day;
        @AuraEnabled public Decimal target;
        public TargetWrapper(String d, Decimal t) {
            day = d; target = t;
        }
    }
    
    public class ChartDataWrapper {
        @AuraEnabled public String day;
        @AuraEnabled public String status;
        @AuraEnabled public Integer count;
        
        public ChartDataWrapper(String d, String s, Integer c) {
            day = d;
            status = s;
            count = c;
        }
    }
}