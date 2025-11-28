/**
 * -----------------------------------------------------------------------------
 * CLASS: FlushBatch
 * PURPOSE:
 * Performs the "First Flush" — Unassigns all applications assigned to L1s
 *       with internal status = 'To be Reviewed' (unworked L1 apps).
 * Uses QueryLocator to handle >50k safely.
 * Chains the SecondFlushBatch once complete.
 * -----------------------------------------------------------------------------
 */
global class FlushBatch implements Database.Batchable<SObject>, Database.Stateful {

    // Track the total number of apps unassigned during this flush
    public Integer totalFirstFlushUnassigned = 0;

    // -----------------------------------------------------------------------------
    // STEP 1: Query all relevant applications for the first flush
    // -----------------------------------------------------------------------------
    global Database.QueryLocator start(Database.BatchableContext bc) {
        System.debug(' [FlushBatch] Starting First Flush...');
        System.debug(' [FlushBatch] Criteria: Assigned to L1 Profile + Status = To be Reviewed + Assigned_To__c != null');

        return Database.getQueryLocator([
            SELECT Id, Assigned_To__c, Application_Internal_Status__c
            FROM Application__c
            WHERE Assigned_To__r.Profile.Name = 'SST L1 Profile'
              AND Application_Internal_Status__c = 'To be Reviewed'
              AND Assigned_To__c != null
        ]);
    }

    // -----------------------------------------------------------------------------
    // STEP 2: Unassign applications in chunks of 200 (default batch size)
    // -----------------------------------------------------------------------------
    global void execute(Database.BatchableContext bc, List<SObject> scope) {
        List<Application__c> toUpdate = new List<Application__c>();

        for (SObject s : scope) {
            Application__c app = (Application__c)s;
            app.Assigned_To__c = null;
            toUpdate.add(app);
        }

        if (!toUpdate.isEmpty()) {
            Database.update(toUpdate, false);
            totalFirstFlushUnassigned += toUpdate.size();
            System.debug('[FlushBatch] Unassigned ' + toUpdate.size() + ' applications this chunk. Total so far: ' + totalFirstFlushUnassigned);
        } else {
            System.debug('[FlushBatch] No applications to unassign in this chunk.');
        }
    }

    // -----------------------------------------------------------------------------
    // STEP 3: Finish the First Flush → Trigger Second Flush Batch
    // -----------------------------------------------------------------------------
    global void finish(Database.BatchableContext bc) {
        System.debug(' [FlushBatch] Completed First Flush.');
        System.debug(' [FlushBatch] Total applications unassigned: ' + totalFirstFlushUnassigned);
        System.debug(' [FlushBatch] Starting SecondFlushBatch for district mismatch cleanup...');

        Database.executeBatch(new SecondFlushBatch(), 200);
    }
}