/**
 * @description       : This batch class processes the newly inserted or updated Disbursement__c records
 *                      passed from the trigger. If Transaction_Successful__c is true, it updates the 
 *                      Application__c records' External and Internal Status fields to 'Disbursement Complete'.
 *                      If Transaction_Successful__c is false, it updates the Is_Send_To_Disbursal__c 
 *                      field on Application__c to false.
 * @author            : owais.ahanger@cloudodyssey.co
 * @last modified on  : 21-09-2024
 * @last modified by  : owais.ahanger@cloudodyssey.co
 * 
 * @test class        : APFS_DisbursementBatchControllerTest
 * 
 */
global class APFS_DisbursementBatchController implements Database.Batchable<SObject>, Database.Stateful {

    // Lists to track disbursements to process IDs
    private List<Disbursement__c> disbursementsToProcess;
    

    /**
     * @description       : Constructor to initialize the batch with a list of Disbursement__c records
     *                      that were passed from the trigger (Trigger.new).
     * 
     * @param disbursements : List of Disbursement__c records from the trigger.
     */
    public APFS_DisbursementBatchController(List<Disbursement__c> disbursements) {
        System.debug('APFS_DisbursementBatchController - Initializing batch with ' + disbursements.size() + ' Disbursement__c records.');
        this.disbursementsToProcess = disbursements;
    }

    /**
     * @description       : The start method defines the scope of the batch job by using the records passed
     *                      from the trigger (Trigger.new). It filters only the Disbursement__c records 
     *                      where Application__c and Offer__c is not null.
     * 
     * @param bc          : Represents the batch context, passed automatically by the system.
     * @return            : Returns an iterable list of Disbursement__c records to be processed in the batch.
     */
    global Iterable<Disbursement__c> start(Database.BatchableContext bc) {
        System.debug('APFS_DisbursementBatchController.start - Filtering records where Application__c and Offer_c is not null.');
        
        // Filter only records where Application__c and Offer__c is not null
        List<Disbursement__c> filteredDisbursements = new List<Disbursement__c>();
        for (Disbursement__c disbursement : disbursementsToProcess) {
            if (disbursement.Application__c != null && disbursement.Offer__c != null) {
                filteredDisbursements.add(disbursement);
            }
        }
        System.debug('APFS_DisbursementBatchController.start - Filtered ' + filteredDisbursements.size() + ' records to process.');
        return filteredDisbursements;
    }

    /**
     * @description       : This method processes each batch of Disbursement__c records. It collects the related
     *                      Application__c IDs and updates the fields based on Transaction_Successful__c status.
     *                      If Transaction_Successful__c is true, it sets the status to 'Disbursement Complete'.
     *                      If Transaction_Successful__c is false, it sets Is_Send_To_Disbursal__c to false.
     * 
     * @param bc          : Represents the batch context, passed automatically by the system.
     * @param scope       : A list of Disbursement__c records representing the current batch.
     */
    global void execute(Database.BatchableContext bc, List<Disbursement__c> scope) {
        System.debug('APFS_DisbursementBatchController.execute - Processing a batch of ' + scope.size() + ' Disbursement__c records.');

        Set<Id> successfulTransactionApplicationIds = new Set<Id>();
        Set<Id> unsuccessfulTransactionApplicationIds = new Set<Id>();

        // Collect Application__c IDs for success and failure scenarios
        for (Disbursement__c disbursement : scope) {
            if (disbursement.Transaction_Successful__c) {
                successfulTransactionApplicationIds.add(disbursement.Application__c);
            } else {
                unsuccessfulTransactionApplicationIds.add(disbursement.Application__c);
            }
        }

        // Update status fields for successful transactions
        if (!successfulTransactionApplicationIds.isEmpty()) {
            System.debug('APFS_DisbursementBatchController.execute - Found ' + successfulTransactionApplicationIds.size() + ' Application__c records with successful transactions to update status.');
            try {
                List<Application__c> applicationsToUpdate = [SELECT Id FROM Application__c WHERE Id IN :successfulTransactionApplicationIds];
                for (Application__c app : applicationsToUpdate) {
                    app.Application_External_Status__c = 'Disbursement Complete';
                    app.Application_Internal_Status__c = 'Disbursement Complete';
                }
                update applicationsToUpdate;
                System.debug('APFS_DisbursementBatchController.execute - Successfully updated status for Application__c records.');
            } catch (Exception e) {
                System.debug('APFS_DisbursementBatchController.execute - Error updating Application status: ' + e.getMessage());
                APFS_DebugLogUtility.logError('Batch Class', 'APFS_DisbursementBatchController', 'execute', e.getMessage(), UserInfo.getUserId());
            }
        }

        // Update Is_Send_To_Disbursal__c for unsuccessful transactions
        if (!unsuccessfulTransactionApplicationIds.isEmpty()) {
            System.debug('APFS_DisbursementBatchController.execute - Found ' + unsuccessfulTransactionApplicationIds.size() + ' Application__c records with failed transactions to set Is_Send_To_Disbursal__c to false.');
            try {
                List<Application__c> applicationsToUpdate = [SELECT Id FROM Application__c WHERE Id IN :unsuccessfulTransactionApplicationIds];
                for (Application__c app : applicationsToUpdate) {
                    app.Is_Send_To_Disbursal__c = false;
                    app.Application_Internal_Status__c = 'Disbursement Fail On Hold';
                }
                update applicationsToUpdate;
                System.debug('APFS_DisbursementBatchController.execute - Successfully updated Is_Send_To_Disbursal__c for Application__c records.');
            } catch (Exception e) {
                System.debug('APFS_DisbursementBatchController.execute - Error updating Is_Send_To_Disbursal__c: ' + e.getMessage());
                APFS_DebugLogUtility.logError('Batch Class', 'APFS_DisbursementBatchController', 'execute', e.getMessage(), UserInfo.getUserId());
            }
        }
    }

    /**
     * @description       : The finish method is called once all batch executions are completed.
     * 
     * @param bc          : Represents the batch context, passed automatically by the system.
     */
    global void finish(Database.BatchableContext bc) {
  
        System.debug('APFS_DisbursementBatchController.finish - Batch processing finished.');
    }
}