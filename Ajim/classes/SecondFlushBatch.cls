/**
 * -----------------------------------------------------------------------------
 * CLASS: SecondFlushBatch
 * PURPOSE:
 *    Performs the "Second Flush" — Unassign applications if 
 *    L1’s supervisor district mismatches applicant’s district.
 * -----------------------------------------------------------------------------
 */
global class SecondFlushBatch implements Database.Batchable<SObject>, Database.Stateful {

    public Integer totalSecondFlushUnassigned = 0;

    // -----------------------------------------------------------------------------
    // STEP 1: Query all applications where L1 is active and in 'To be Reviewed' or 'On hold'
    // -----------------------------------------------------------------------------
    global Database.QueryLocator start(Database.BatchableContext bc) {
        System.debug(' [SecondFlushBatch] Starting Second Flush...');
        return Database.getQueryLocator([
            SELECT Id, Assigned_To__c, Contact__r.Class_Twelve_Exam_Centre_District__c
            FROM Application__c
            WHERE Assigned_To__r.Profile.Name = 'SST L1 Profile'
              AND Application_Internal_Status__c IN ('To be Reviewed', 'On hold')
        ]);
    }

    // -----------------------------------------------------------------------------
    // STEP 2: For each chunk, build mapping of L1 → Supervisor Districts
    // -----------------------------------------------------------------------------
    global void execute(Database.BatchableContext bc, List<SObject> scope) {
        Set<Id> l1Ids = new Set<Id>();
        for (SObject s : scope) l1Ids.add(((Application__c)s).Assigned_To__c);

        // Map L1 → Supervisor Districts
        Map<Id, Set<String>> l1ToSupDist = new Map<Id, Set<String>>();
        if (!l1Ids.isEmpty()) {
            for (User_Hierarchy_Management__c rec : [
                SELECT User__c, Supervisor__r.Assigned_District__c
                FROM User_Hierarchy_Management__c
                WHERE User__c IN :l1Ids AND Active__c = true
            ]) {
                Set<String> districtSet = new Set<String>();
                if (String.isNotBlank(rec.Supervisor__r?.Assigned_District__c)) {
                    for (String d : rec.Supervisor__r.Assigned_District__c.split(';'))
                        districtSet.add(d.trim().toUpperCase());
                }
                l1ToSupDist.put(rec.User__c, districtSet);
            }
        }

        List<Application__c> toUnassign = new List<Application__c>();

        // Unassign if supervisor district doesn’t match applicant’s district
        for (SObject s : scope) {
            Application__c app = (Application__c)s;
            String appDist = app.Contact__r?.Class_Twelve_Exam_Centre_District__c;
            Set<String> supDists = l1ToSupDist.get(app.Assigned_To__c);
            if (supDists == null || !supDists.contains(appDist)) {
                toUnassign.add(new Application__c(Id = app.Id, Assigned_To__c = null));
            }
        }

        if (!toUnassign.isEmpty()) {
            Database.update(toUnassign, false);
            totalSecondFlushUnassigned += toUnassign.size();
            System.debug(' [SecondFlushBatch] Unassigned ' + toUnassign.size() + ' mismatched applications.');
        }
    }

    // -----------------------------------------------------------------------------
    // STEP 3: Finish Second Flush → Trigger Assignment Orchestrator
    // -----------------------------------------------------------------------------
    global void finish(Database.BatchableContext bc) {
        System.debug('[SecondFlushBatch] Completed Second Flush. Total Unassigned: ' + totalSecondFlushUnassigned);
        System.debug(' [SecondFlushBatch] Triggering Assignment Orchestrator...');
        AssignmentOrchestrator.triggerDistrictAssignments();
    }
}