/**
 * @description       : This class is responsible for handling after-insert and after-update operations 
 *                      on Disbursement__c records. When the Disbursement__c records are inserted or updated, 
 *                      and the Transaction_Successful__c field is set to true, it initiates a batch process 
 *                      to update the related Application__c records.
 * 
 * @author            : owais.ahanger@cloudodyssey.co
 * @last modified on  : 18-10-2024
 * @last modified by  : owais.ahanger@cloudodyssey.co
 * @test class        : APFS_DisbursementTriggerHandlerTest
 * 
 */
public class APFS_DisbursementTriggerHandler {

    /**
     * @description      : This method is called after Disbursement__c records are inserted or updated.
     *                     It starts the batch job (APFS_DisbursementBatch) to process all Disbursement__c
     *                     records where Transaction_Successful__c is true and update related Application__c records.
     * 
     * @param disbursements : List of Disbursement__c records that have been inserted or updated.
     */
    public static void handleAfterInsertUpdate(List<Disbursement__c> disbursements) {
        System.debug('APFS_DisbursementTriggerHandler.handleAfterInsertUpdate - Starting Batch processing');
        
        APFS_DisbursementBatchController batchJob = new APFS_DisbursementBatchController(disbursements);
        Database.executeBatch(batchJob, 200);

        System.debug('APFS_DisbursementTriggerHandler.handleAfterInsertUpdate - Batch execution started');
    }
}