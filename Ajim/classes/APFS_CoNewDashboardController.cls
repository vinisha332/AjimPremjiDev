public without sharing class APFS_CoNewDashboardController {

    public class PerformanceWrapper {
        @AuraEnabled public AssignedSummary assignedL1;
        @AuraEnabled public AssignedSummary assignedL2;
        @AuraEnabled public WorkSummary workL1;
        @AuraEnabled public WorkSummary workL2;
        @AuraEnabled public WorkSummary workL3;
    }

    public class AssignedSummary {
        @AuraEnabled public String level;
        @AuraEnabled public Integer totalAssigned;
        @AuraEnabled public Integer unprocessed;
        @AuraEnabled public Decimal avgProcessing;
        @AuraEnabled public Decimal avgElapsed;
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
        public TargetWrapper(String d, Decimal t) { day = d; target = t; }
    }

    @AuraEnabled(cacheable=true)
    public static Map<String, String> getDashboardDetails(String userId) {
        try {
            Map<String, String> response = new Map<String, String>();
            User u = [SELECT Name, Current_Target__c, Profile.Name, Assigned_District__c, Selected_State__c FROM User WHERE Id = :userId LIMIT 1];
            response.put('TargetPerDay', u.Current_Target__c != null ? String.valueOf(u.Current_Target__c) : '0');
            response.put('loggedInUserName', u.Name);

            User_Hierarchy_Management__c h = [SELECT Supervisor__c, Supervisor__r.Name, Hierarchy_Level__c, Supervisor__r.Assigned_District__c FROM User_Hierarchy_Management__c WHERE User__c = :userId LIMIT 1];

            String l2 = 'N/A', l3 = 'N/A', districts = 'N/A', state = 'N/A';

            if (h.Hierarchy_Level__c == 'L1' && h.Supervisor__c != null) {
                l2 = h.Supervisor__r.Name;
                districts = h.Supervisor__r.Assigned_District__c;
                User_Hierarchy_Management__c l3h = [SELECT Supervisor__r.Name FROM User_Hierarchy_Management__c WHERE User__c = :h.Supervisor__c LIMIT 1];
                l3 = l3h.Supervisor__r?.Name ?? 'N/A';
            } else if (h.Hierarchy_Level__c == 'L2' || h.Hierarchy_Level__c == 'L3') {
                districts = u.Assigned_District__c;
                state = u.Selected_State__c;
                if (h.Hierarchy_Level__c == 'L2' && h.Supervisor__c != null) {
                    l3 = h.Supervisor__r.Name;
                }
            }

            response.put('L2', l2);
            response.put('L3', l3);
            response.put('AssignedDistricts', districts ?? 'N/A');
            response.put('SelectedState', state ?? 'N/A');
            return response;
        } catch (Exception e) {
            throw new AuraHandledException('Error: ' + e.getMessage());
        }
    }

    @AuraEnabled(cacheable=true)
    public static PerformanceWrapper getPerformanceMetrics(String userId) {
        try {
            return buildPerformance(userId);
        } catch (Exception e) {
            throw new AuraHandledException('Error: ' + e.getMessage());
        }
    }

    private static PerformanceWrapper buildPerformance(Id userId) {
        PerformanceWrapper w = new PerformanceWrapper();

        String level = 'L1';
        try {
            User_Hierarchy_Management__c h = [SELECT Hierarchy_Level__c FROM User_Hierarchy_Management__c WHERE User__c = :userId LIMIT 1];
            if (h?.Hierarchy_Level__c != null) level = h.Hierarchy_Level__c;
        } catch (Exception e) {}

        List<Application__c> l1Apps = [SELECT Application_Internal_Status__c, Total_Processing_Time_Minutes__c, Total_Elapsed_Time_Minutes__c FROM Application__c WHERE L1_User__c = :userId];
        if (!l1Apps.isEmpty()) w.assignedL1 = calcAssigned(l1Apps, 'L1');

        if (level == 'L2' || level == 'L3') {
            List<Application__c> l2Apps = [SELECT Application_Internal_Status__c, L2_Total_Processing_Time__c, L2_Total_Elapsed_Time__c FROM Application__c WHERE L2_User__c = :userId];
            if (!l2Apps.isEmpty()) w.assignedL2 = calcAssigned(l2Apps, 'L2');
        }

        List<Application_Status_Comment__c> comments = [SELECT Application_Internal_Status__c, Hierarchy_Level__c FROM Application_Status_Comment__c WHERE CreatedById = :userId AND Application_Internal_Status__c != null AND Hierarchy_Level__c != null];

        WorkSummary wl1 = new WorkSummary(); wl1.level = 'L1';
        WorkSummary wl2 = new WorkSummary(); wl2.level = 'L2';
        WorkSummary wl3 = new WorkSummary(); wl3.level = 'L3';

        for (Application_Status_Comment__c c : comments) {
            String s = c.Application_Internal_Status__c;
            String l = c.Hierarchy_Level__c;
            if (l == 'L1') {
                if (s == 'L1 Verification Cleared') wl1.vc++;
                else if (s == 'Not Selected') wl1.notSelected++;
                else if (s == 'On Hold') wl1.onHold++;
                else if (s == 'L1 Escalated') wl1.escalate++;
            } else if (l == 'L2') {
                if (s == 'L2 Verification Cleared') wl2.vc++;
                else if (s == 'Not Selected') wl2.notSelected++;
                else if (s == 'On Hold') wl2.onHold++;
                else if (s == 'L2 Escalated') wl2.escalate++;
            } else if (l == 'L3') {
                if (s == 'L3 Verification Cleared') wl3.vc++;
                else if (s == 'Not Selected') wl3.notSelected++;
                else if (s == 'On Hold') wl3.onHold++;
            }
        }

        if (wl1.vc + wl1.notSelected + wl1.onHold + wl1.escalate > 0) w.workL1 = wl1;
        if (wl2.vc + wl2.notSelected + wl2.onHold + wl2.escalate > 0) w.workL2 = wl2;
        if (wl3.vc + wl3.notSelected + wl3.onHold > 0) w.workL3 = wl3;

        return w;
    }

    private static AssignedSummary calcAssigned(List<Application__c> apps, String level) {
        AssignedSummary s = new AssignedSummary();
        s.level = level;
        Integer unproc = 0;
        Decimal procT = 0, elapT = 0;
        Integer procC = 0, elapC = 0;

        List<String> pending = level == 'L1' ? new List<String>{'To Be Reviewed'} : new List<String>{'L1 Verification Cleared', 'L1 Escalated'};

        for (Application__c a : apps) {
            if (pending.contains(a.Application_Internal_Status__c)) unproc++;
            Decimal p = level == 'L1' ? a.Total_Processing_Time_Minutes__c : a.L2_Total_Processing_Time__c;
            Decimal e = level == 'L1' ? a.Total_Elapsed_Time_Minutes__c : a.L2_Total_Elapsed_Time__c;
            if (p != null) { procT += p; procC++; }
            if (e != null) { elapT += e; elapC++; }
        }

        s.totalAssigned = apps.size();
        s.unprocessed = unproc;
        s.avgProcessing = procC > 0 ? (procT / procC).setScale(2) : 0;
        s.avgElapsed = elapC > 0 ? (elapT / elapC).setScale(2) : 0;
        return s;
    }

    @AuraEnabled(cacheable=true)
public static List<Application__c> getApplications(String userId, String profileName, String type) {
    
    String assignmentField;
    List<String> statusFilters = new List<String>();

    // Determine which field to use and which statuses mean "unprocessed"
    if (profileName == 'L1') {
        assignmentField = 'L1_User__c';
        if (type == 'unprocessed') {
            statusFilters.add('To Be Reviewed');
        }
    }
    else if (profileName == 'L2') {
        assignmentField = 'L2_User__c';
        if (type == 'unprocessed') {
            statusFilters.add('L1 Verification Cleared');
            statusFilters.add('L1 Escalated');
        }
    }
    else {
        throw new AuraHandledException('Invalid profileName: ' + profileName);
    }

    // Build dynamic query
    String query = 'SELECT Id, Name, Contact__r.Name, Contact__r.MobilePhone, Application_Internal_Status__c ' +
                   'FROM Application__c ' +
                   'WHERE ' + assignmentField + ' = :userId';

    // Add status filter only for unprocessed
    if (!statusFilters.isEmpty()) {
        query += ' AND Application_Internal_Status__c IN :statusFilters';
    }

    System.debug('getApplications Query: ' + query);
    return Database.query(query);
}

    @AuraEnabled(cacheable=true)
    public static List<String> getUniqueStates(List<String> districtNames) {
        Set<String> states = new Set<String>();
        for (Zone_District__c d : [SELECT State__c FROM Zone_District__c WHERE Name IN :districtNames AND State__c != null]) {
            states.add(d.State__c);
        }
        return new List<String>(states);
    }

    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getApplicationDetails(Id userId, String metric, String profile) {
        String status;
        if (metric.startsWith('vc')) status = profile + ' Verification Cleared';
        else if (metric == 'notSelected') status = 'Not Selected';
        else if (metric == 'onHold') status = 'On Hold';
        else if (metric.startsWith('escalate')) status = 'L' + profile.removeStart('L') + ' Escalated';
        else return new List<Map<String, Object>>();

        List<Application_Status_Comment__c> comments = [
            SELECT Application__r.Name, Application__r.Contact__r.Name, Application__r.Contact__r.MobilePhone,
                   Comment__c, On_Hold_Reason__c, Escalated_Reason__c, Comment_Date__c
            FROM Application_Status_Comment__c
            WHERE CreatedById = :userId AND Application_Internal_Status__c = :status AND Hierarchy_Level__c = :profile
            ORDER BY Comment_Date__c DESC
        ];

        List<Map<String, Object>> result = new List<Map<String, Object>>();
        for (Application_Status_Comment__c c : comments) {
            String comment = String.isNotBlank(c.Comment__c) ? c.Comment__c :
                            String.isNotBlank(c.On_Hold_Reason__c) ? c.On_Hold_Reason__c :
                            String.isNotBlank(c.Escalated_Reason__c) ? c.Escalated_Reason__c : '';

            result.add(new Map<String, Object>{
                'Application_Name__c' => c.Application__r.Name,
                'Contact_Name__c' => c.Application__r.Contact__r?.Name,
                'Contact_MobilePhone__c' => c.Application__r.Contact__r?.MobilePhone,
                'Comment__c' => comment,
                'Comment_Date__c' => c.Comment_Date__c != null ? c.Comment_Date__c.format('dd-MM-yyyy') : ''
            });
        }
        return result;
    }

    @AuraEnabled(cacheable=true)
    public static List<DayWrapper> getDailyWorkload(String userId, Date startDate, Date endDate) {
        if (startDate == null) startDate = Date.today().addDays(-30);
        if (endDate == null) endDate = Date.today();

        List<Application_Status_Comment__c> comments = [
            SELECT CreatedDate FROM Application_Status_Comment__c
            WHERE CreatedById = :userId AND DAY_ONLY(CreatedDate) >= :startDate AND DAY_ONLY(CreatedDate) <= :endDate
        ];

        Map<Date, Integer> counts = new Map<Date, Integer>();
        for (Application_Status_Comment__c c : comments) {
            Date d = c.CreatedDate.date();
            counts.put(d, (counts.get(d) ?? 0) + 1);
        }

        List<DayWrapper> result = new List<DayWrapper>();
        Date cur = startDate;
        while (cur <= endDate) {
            result.add(new DayWrapper(cur.format(), counts.get(cur) ?? 0));
            cur = cur.addDays(1);
        }
        return result;
    }

    @AuraEnabled(cacheable=true)
    public static List<TargetWrapper> getDailyTargetsByUser(Id userId, Date startDate, Date endDate) {
        if (startDate == null) startDate = Date.today().addDays(-30);
        if (endDate == null) endDate = Date.today();

        List<User_Target__c> changes = [SELECT Date__c, Target__c FROM User_Target__c WHERE User__c = :userId AND Date__c <= :endDate ORDER BY Date__c ASC];
        Map<Date, Decimal> mapTarget = new Map<Date, Decimal>();
        for (User_Target__c ut : changes) mapTarget.put(ut.Date__c, ut.Target__c);

        List<TargetWrapper> result = new List<TargetWrapper>();
        Date day = startDate;
        while (day <= endDate) {
            Decimal target = 0;
            for (Date d : mapTarget.keySet()) {
                if (d <= day) target = mapTarget.get(d);
                else break;
            }
            result.add(new TargetWrapper(
                String.valueOf(day.day()).leftPad(2,'0') + '/' +
                String.valueOf(day.month()).leftPad(2,'0') + '/' +
                String.valueOf(day.year()), target
            ));
            day = day.addDays(1);
        }
        return result;
    }
}