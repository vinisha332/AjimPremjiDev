/********************************************************************************************
 * DISTRICT-BASED ASSIGNMENT BATCH
 * --------------------------------
 * - Receives an ORDERED list of prioritized districts (busiest-first)
 * - For each district:
 *      1. Finds only L2s whose Assigned_Districts include that district
 *      2. Finds only L1s under those L2s
 *      3. Assigns applications using round-robin to those L1s
 *      4. Honors global L1 target (weekly target + buffer%)
 *      5. Excludes apps with pending bank checks
 *
 * - Uses Database.Stateful to preserve global assignedCount across districts
 * - Launched by AssignmentOrchestrator
 ********************************************************************************************/
global class DistrictAssignmentBatch 
    implements Database.Batchable<SObject>, Database.Stateful {

    // INPUT PARAMS (passed from Orchestrator)
    private List<String> orderedDistricts; 
    private Integer index;                 
    private Integer bufferPct;             

    // GLOBAL STATE PERSISTED ACROSS DISTRICTS
    private Map<Id,Integer> l1ToTarget;     
    private Map<Id,Integer> assignedCount;  

    // PER-DISTRICT STATE
    private List<Id> l1List = new List<Id>();   
    private Integer assignedThisDistrict = 0;    

    // ----------------------------
    // CONSTRUCTORS
    // ----------------------------
    global DistrictAssignmentBatch(
        List<String> orderedDistricts,
        Integer index,
        Integer bufferPct,
        Map<Id,Integer> l1ToTarget,
        Map<Id,Integer> assignedCount
    ) {
        this.orderedDistricts = orderedDistricts;
        this.index = index;
        this.bufferPct = bufferPct;

        this.l1ToTarget = l1ToTarget == null ? new Map<Id,Integer>() : l1ToTarget;
        this.assignedCount = assignedCount == null ? new Map<Id,Integer>() : assignedCount;
    }


    // ----------------------------
    // START
    // ----------------------------
    global Database.QueryLocator start(Database.BatchableContext bc) {

        if (index >= orderedDistricts.size()) {
            return Database.getQueryLocator('SELECT Id FROM Application__c WHERE Id = null');
        }

        String district = orderedDistricts[index];
        System.debug('=== START district: ' + district + ' ===');

        // Build per-district L1 list (STRICT Supervisor + District filtering)
        buildEligibleL1sForDistrict(district);

        if (l1List.isEmpty()) {
            System.debug('⚠ No L1s cover district ' + district + '. Skipping.');
            return Database.getQueryLocator('SELECT Id FROM Application__c WHERE Id = null');
        }

        // Query all unassigned apps for this district
        return Database.getQueryLocator([
            SELECT Id, Application_Internal_Status__c, CreatedDate,
                   Contact__r.Class_Twelve_Exam_Centre_District__c,
                   (SELECT Id FROM Bank_Document_Checks__r
                        WHERE Extracted_Bank_Status__c != 'TRANSACTION APPROVED')
            FROM Application__c
            WHERE Scholarship_Round__c IN (SELECT Id FROM Scholarship_Round__c WHERE Is_Active_Round__c = true)
              AND Assigned_To__c = null
              AND Is_Renewal_Application__c = false
              AND Contact__r.Class_Twelve_Exam_Centre_District__c = :district
              AND Application_Internal_Status__c IN ('On hold','To be Reviewed','Submitted')
            ORDER BY CreatedDate ASC
        ]);
    }


    // ----------------------------
    // EXECUTE
    // ----------------------------
    global void execute(Database.BatchableContext bc, List<SObject> scope) {

        if (scope.isEmpty()) return;

        String district = orderedDistricts[index];
        System.debug('=== EXEC district: ' + district + ', chunk=' + scope.size() + ' ===');

        // Filter valid apps (exclude pending bank checks)
        List<Application__c> validApps = new List<Application__c>();
        for (SObject s : scope) {
            Application__c app = (Application__c)s;
            if (app.Bank_Document_Checks__r == null || app.Bank_Document_Checks__r.isEmpty()) {
                validApps.add(app);
            }
        }
        if (validApps.isEmpty()) return;

        // Priority sort
        validApps.sort(new ApplicationComparator());

        // Round-robin
        Integer appIdx = 0;
        while (appIdx < validApps.size()) {

            Boolean assignedThisRound = false;

            for (Id l1 : l1List) {

                Integer target = l1ToTarget.get(l1);
                Integer current = assignedCount.get(l1);

                if (current >= target) continue;

                Application__c app = validApps[appIdx];

                app.Assigned_To__c = l1;
                app.L1_User__c = l1;

                if (app.Application_Internal_Status__c == 'Submitted') {
                    app.Application_Internal_Status__c = 'To Be Reviewed';
                }

                assignedCount.put(l1, current + 1);
                assignedThisDistrict++;

                appIdx++;
                assignedThisRound = true;

                if (appIdx >= validApps.size()) break;
            }

            if (!assignedThisRound) {
                System.debug('⚠ All L1s reached global target. Stopping district ' + district);
                break;
            }
        }

        if (!validApps.isEmpty()) {
            Database.update(validApps, false);
        }

        System.debug('=== EXEC FINISHED district: ' + district + 
                     ', Assigned=' + assignedThisDistrict +
                     ', Global distribution=' + assignedCount);
    }


    // ----------------------------
    // FINISH → chain next district
    // ----------------------------
    global void finish(Database.BatchableContext bc) {

        String district = orderedDistricts[index];

        System.debug('=== FINISH district: ' + district +
                     ', Total Assigned=' + assignedThisDistrict +
                     ', GlobalMap=' + assignedCount + ' ===');

        Integer nextIndex = index + 1;

        if (nextIndex < orderedDistricts.size()) {

            Database.executeBatch(
                new DistrictAssignmentBatch(
                    orderedDistricts,
                    nextIndex,
                    bufferPct,
                    l1ToTarget,
                    assignedCount
                ),
                200
            );
        }
        else {
            System.debug('=== ALL DISTRICTS COMPLETED ===');
            System.debug('Final L1 Distribution: ' + assignedCount);
        }
    }

    /**************************************************************************************
     * STRICT BUILDING OF DISTRICT → L1 LIST
     **************************************************************************************/
    private void buildEligibleL1sForDistrict(String district) {

        l1List.clear();
        assignedThisDistrict = 0;

        String dist = district.trim().toUpperCase();

        // 1) Fetch ALL active L2s
        List<User_Hierarchy_Management__c> allL2 = [
            SELECT User__c, User__r.Assigned_District__c
            FROM User_Hierarchy_Management__c
            WHERE Active__c = true
              AND User__r.Profile.Name = 'SST L2 Profile'
        ];

        Set<Id> l2ForDistrict = new Set<Id>();

        // 2) Filter L2s whose district list includes THIS district
        for (User_Hierarchy_Management__c rec : allL2) {
            if (String.isBlank(rec.User__r.Assigned_District__c)) continue;

            for (String d : rec.User__r.Assigned_District__c.split(';')) {
                if (d.trim().toUpperCase() == dist) {
                    l2ForDistrict.add(rec.User__c);
                    break;
                }
            }
        }

        if (l2ForDistrict.isEmpty()) {
            System.debug('⚠ No L2s supervise district ' + district);
            return;
        }

        // 3) Fetch L1s whose Supervisor__c belongs to THIS district's L2 list
        List<User_Hierarchy_Management__c> l1Recs = [
            SELECT User__c, Supervisor__c, User__r.Weekly_Target_For_Assignment__c
            FROM User_Hierarchy_Management__c
            WHERE Active__c = true
              AND User__r.Profile.Name = 'SST L1 Profile'
              AND Supervisor__c IN :l2ForDistrict
            ORDER BY User__r.Name
        ];

        // 4) Strict supervisor validation + populate L1 list
        for (User_Hierarchy_Management__c rec : l1Recs) {

            Id l1 = rec.User__c;
            Id supervisor = rec.Supervisor__c;

            if (!l2ForDistrict.contains(supervisor)) continue;

            l1List.add(l1);

            // Ensure global target exists
            if (!l1ToTarget.containsKey(l1)) {
                Decimal base = rec.User__r.Weekly_Target_For_Assignment__c == null
                               ? 0 : rec.User__r.Weekly_Target_For_Assignment__c;
       
                Integer target = Integer.valueOf(Math.round(base + (base * bufferPct) / 100));
                l1ToTarget.put(l1, target);
            }

            if (!assignedCount.containsKey(l1)) assignedCount.put(l1, 0);
        }

        System.debug('L1s for district ' + district + ': ' + l1List);
    }


    /**************************************************************************************
     * APPLICATION PRIORITY COMPARATOR
     **************************************************************************************/
    public class ApplicationComparator implements Comparator<Application__c> {
        public Integer compare(Application__c a, Application__c b) {
            Integer diff = getOrder(a.Application_Internal_Status__c)
                         - getOrder(b.Application_Internal_Status__c);

            if (diff != 0) return diff;

            if (a.CreatedDate == b.CreatedDate) return 0;
            return a.CreatedDate < b.CreatedDate ? -1 : 1;
        }

        private Integer getOrder(String s) {
            if (s == 'On hold') return 1;
            if (s == 'To Be Reviewed' || s == 'To be Reviewed') return 2;
            if (s == 'Submitted') return 3;
            return 4;
        }
    }
}