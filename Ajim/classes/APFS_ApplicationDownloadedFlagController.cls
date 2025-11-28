/**
         * @description       : This batch class processes `Application__c` records to update the field `Is_Send_To_Disbursal__c` 
         *                      to `true` for each record passed. The records are passed from the 
         *                      `APFS_DisbursalApplication.updateDownloadedApplicationFlag` method, which handles the batch
         *                      initiation process.
         *                      
         *                      The purpose of this batch is to mark the applications that have been sent for disbursal processing
         *                      by updating the `Is_Send_To_Disbursal__c` flag for the applications whose IDs are provided.
         *                      
         *                      It runs asynchronously and processes the records in batches to handle large data volumes.
         * 
         * @author            : mandeep.malla@cloudodyssey.co
         * @last modified on  : 30-10-2024
         * @last modified by  : 
         * @test class        : 
   */
public class APFS_ApplicationDownloadedFlagController implements Database.Batchable<SObject> {
    private List<Id> applicationIds;

    // Constructor to accept the list of Application record IDs
    public APFS_ApplicationDownloadedFlagController(List<Id> applicationIds) {
        this.applicationIds = applicationIds;
    }

     /**
         * @description       : The `start` method queries the `Application__c` records that need to be processed based on the 
         *                      list of application IDs provided in the constructor. It prepares the batch for execution by returning 
         *                      a `QueryLocator` that contains the relevant records.
         * @param bc          : The batch context provided by Salesforce.
         * @return            : A `Database.QueryLocator` object containing the list of `Application__c` records to be processed.
     */
    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT Id, Is_Send_To_Disbursal__c 
            FROM Application__c 
            WHERE Id IN :applicationIds
        ]);
    }

 	/**
         * @description       : The `execute` method processes each batch of records retrieved by the `start` method.
         *                      For each `Application__c` record, it sets the `Is_Send_To_Disbursal__c` field to `true`
         *                      to mark the application as sent for disbursal. It handles exceptions on a per-record basis
         *                      to ensure that processing continues even if an error occurs on individual records.
         * 
         *                      After processing the records, it attempts to update the changes in the Salesforce database.
         *                      In case of DML exceptions during the update, errors are logged using a utility class.
         * @param bc          : The batch context provided by Salesforce.
         * @param scope       : The list of `Application__c` records to be processed in the current batch.
     */
    public void execute(Database.BatchableContext bc, List<SObject> scope) {
        List<Application__c> applicationsToUpdate = new List<Application__c>();
        for (Application__c app : (List<Application__c>) scope) {
            try {
                app.Is_Send_To_Disbursal__c = true;
                applicationsToUpdate.add(app);
            } catch (Exception e) {
                System.debug('Error updating Application record with Id: ' + app.Id + ', Error: ' + e.getMessage());
            }
        }
        
        try {
            if (!applicationsToUpdate.isEmpty()) {
                update applicationsToUpdate;
            }
        } catch (DmlException dmlEx) {
            System.debug('DML Exception during update in batch: ' + dmlEx.getMessage());
            APFS_DebugLogUtility.logError('Batch Class', 'APFS_ApplicationDownloadedFlagController', 'execute', dmlEx.getMessage(), UserInfo.getUserId());
        }
    }

    public void finish(Database.BatchableContext bc) {
        System.debug('Batch process completed.');
    }
}