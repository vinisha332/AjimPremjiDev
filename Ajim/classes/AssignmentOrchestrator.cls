global class AssignmentOrchestrator {

    /**
     * Entry point to initiate assignment of applications to L1 users,
     * based on district prioritization, L3 → L2 hierarchy, and L1 capacity.
     */
    public static void triggerDistrictAssignments() {
        System.debug('[Orch] Starting assignment run...');

        /* ============================================================
           1) Resolve buffer percentage from custom label
           ------------------------------------------------------------
           - Used to increase L1 weekly assignment target (e.g., +20%).
           - If label is missing or invalid, default to 0%.
        ============================================================ */
        Integer bufferPct = 0;
        try {
            bufferPct = Integer.valueOf(System.Label.Buffer_Traget_for_Assignment);
        } catch (Exception e) {
            System.debug('[Orch] Buffer label missing/invalid. Defaulting to 0.');
        }

        /* ============================================================
           2) Load prioritized districts (Zone_District__c)
           ------------------------------------------------------------
           - Only these districts are considered for assignment.
           - District names normalized to uppercase for consistency.
        ============================================================ */
        Set<String> prioritized = new Set<String>();
        for (Zone_District__c zd : [
            SELECT Name FROM Zone_District__c WHERE Is_Prioritized_District__c = true
        ]) {
            if (zd.Name != null) prioritized.add(zd.Name.trim().toUpperCase());
        }
        if (prioritized.isEmpty()) {
            System.debug('[Orch] No prioritized districts. Exiting.');
            return;
        }

        /* ============================================================
           3) Determine active Scholarship Round (mandatory context)
        ============================================================ */
        Scholarship_Round__c activeRound = [
            SELECT Id FROM Scholarship_Round__c WHERE Is_Active_Round__c = true LIMIT 1
        ];
        if (activeRound == null) {
            System.debug('[Orch] No active Scholarship_Round__c found. Exiting.');
            return;
        }
        Id scholarshipRoundId = activeRound.Id;
        System.debug('[Orch] Active Scholarship Round Id: ' + scholarshipRoundId);

        /* ============================================================
           4) Identify all active L3 users
        ============================================================ */
        Set<Id> l3Ids = new Set<Id>();
        for (User u : [
            SELECT Id FROM User 
            WHERE Profile.Name = 'SST L3 Profile' AND IsActive = true
        ]) {
            l3Ids.add(u.Id);
        }
        if (l3Ids.isEmpty()) {
            System.debug('[Orch] No active L3s found. Exiting.');
            return;
        }

        /* ============================================================
           5) Fetch active L2s under those L3s + their assigned districts
        ============================================================ */
        List<User_Hierarchy_Management__c> l2Recs = [
            SELECT User__c, User__r.Assigned_District__c
            FROM User_Hierarchy_Management__c
            WHERE Supervisor__c IN :l3Ids
              AND Active__c = true
        ];

        Set<Id> l2Ids = new Set<Id>();
        Set<String> l2Districts = new Set<String>();

        // Extract unique L2 user ids and normalize their districts
        for (User_Hierarchy_Management__c r : l2Recs) {
            l2Ids.add(r.User__c);
            if (String.isNotBlank(r.User__r.Assigned_District__c)) {
                for (String d : r.User__r.Assigned_District__c.split(';')) {
                    l2Districts.add(d.trim().toUpperCase());
                }
            }
        }

        /* ============================================================
           6) Determine prioritized districts that L2s actually cover
              → Only these districts will be processed.
        ============================================================ */
        Set<String> eligibleDistricts = new Set<String>();
        for (String d : prioritized) {
            if (l2Districts.contains(d)) eligibleDistricts.add(d);
        }
        if (eligibleDistricts.isEmpty()) {
            System.debug('[Orch] No prioritized districts covered by active L2s. Exiting.');
            return;
        }

        /* ============================================================
           7) Count unassigned applications per district (busiest-first)
           ------------------------------------------------------------
           Conditions:
           - Must match active round
           - Must have no L1 assigned
           - Status must be On Hold / To be Reviewed / Submitted
        ============================================================ */
        List<AggregateResult> agg = [
            SELECT Contact__r.Class_Twelve_Exam_Centre_District__c dist, COUNT(Id) cnt
            FROM Application__c
            WHERE Scholarship_Round__c = :scholarshipRoundId
              AND Assigned_To__c = null
              AND Application_Internal_Status__c IN ('On hold','To be Reviewed','Submitted')
              AND Contact__r.Class_Twelve_Exam_Centre_District__c IN :eligibleDistricts
            GROUP BY Contact__r.Class_Twelve_Exam_Centre_District__c
        ];

        Map<String,Integer> distToCount = new Map<String,Integer>();
        for (AggregateResult ar : agg) {
            String d = ((String) ar.get('dist')).trim().toUpperCase();
            Integer c = Integer.valueOf(String.valueOf(ar.get('cnt')));
            distToCount.put(d, c);
        }

        /* ============================================================
           8) Sort eligible districts by number of unassigned apps
              (descending — busiest district first).
        ============================================================ */
        List<DistrictWrapper> dwList = new List<DistrictWrapper>();
        for (String d : eligibleDistricts) {
            Integer c = distToCount.containsKey(d) ? distToCount.get(d) : 0;
            dwList.add(new DistrictWrapper(d, c));
        }
        dwList.sort(); // uses compareTo()

        List<String> orderedDistricts = new List<String>();
        for (DistrictWrapper w : dwList) orderedDistricts.add(w.districtName);

        System.debug('[Orch] Ordered districts (busiest-first): ' + orderedDistricts);

        if (orderedDistricts.isEmpty()) {
            System.debug('[Orch] No districts after ordering. Exiting.');
            return;
        }

        /* ============================================================
           9) Build global target map for all active L1s under those L2s
           ------------------------------------------------------------
           - We only calculate targets here.
           - Actual assignment uses district-specific L1s inside batch.
        ============================================================ */
        Map<Id, Integer> l1ToTarget = new Map<Id, Integer>();
        Map<Id, Integer> assignedCount = new Map<Id, Integer>();

        if (!l2Ids.isEmpty()) {
            List<User_Hierarchy_Management__c> l1Recs = [
                SELECT User__c, User__r.Weekly_Target_For_Assignment__c
                FROM User_Hierarchy_Management__c
                WHERE Supervisor__c IN :l2Ids
                  AND Active__c = true
                  AND User__r.Profile.Name = 'SST L1 Profile'
            ];

            for (User_Hierarchy_Management__c rec : l1Recs) {
                Id l1 = rec.User__c;

                // Calculate final target with buffer percentage
                if (!l1ToTarget.containsKey(l1)) {
                    Decimal base = (rec.User__r.Weekly_Target_For_Assignment__c == null)
                                ? 0
                                : rec.User__r.Weekly_Target_For_Assignment__c;

                    Decimal calc = base + (base * bufferPct) / 100;
                    Integer target = Integer.valueOf(Math.round(calc));

                    l1ToTarget.put(l1, target);
                    assignedCount.put(l1, 0);
                }
            }
        }

        System.debug('[Orch] L1 global target map size: ' + l1ToTarget.size());

        /* ============================================================
           10) Launch the district assignment batch
               → Batch is stateful and receives:
                 - Ordered districts
                 - Start index
                 - Buffer percentage
                 - L1 target map
                 - Global assignment counter
        ============================================================ */
        Database.executeBatch(
            new DistrictAssignmentBatch(
                orderedDistricts,
                0,            // start with first district
                bufferPct,
                l1ToTarget,
                assignedCount
            ),
            200
        );
    }

    /**
     * Wrapper used to sort districts by app volume.
     */
    public class DistrictWrapper implements Comparable {
        public String districtName;
        public Integer appCount;

        public DistrictWrapper(String d, Integer c) {
            districtName = d;
            appCount = c;
        }

        // Sort by descending app count (busiest first)
        public Integer compareTo(Object o) {
            DistrictWrapper other = (DistrictWrapper)o;
            return other.appCount - this.appCount;
        }
    }
}