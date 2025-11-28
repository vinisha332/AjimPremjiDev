/**
 * @author      : owais.ahanger@cloudodyssey.co
 * @description : Batch class to update the status of applications from 'Submitted' to 'Application Under Review'.
 *                Handles large datasets and logs any errors.
 * @implements Database.Batchable<SObject>, Database.AllowsCallouts
 */
public class APFS_UpdateApplicationExStatusBatch implements Database.Batchable<SObject> {

    /**
     * @description : Defines the query to fetch all applications with status 'Submitted'.
     * @param context : The Database.BatchableContext object.
     * @return : A Database.QueryLocator to fetch applications for status update.
     */
    public Database.QueryLocator start(Database.BatchableContext context) {
        try {
            System.debug('Starting batch for Application status update');
            // Query applications with status 'Submitted'
            return Database.getQueryLocator([
                SELECT Id, Application_External_Status__c
                FROM Application__c
                WHERE Application_External_Status__c = 'Submitted' Limit 10
            ]);
        } catch (Exception e) {
            // Log the error if the query fails
            APFS_DebugLogUtility.logError('Batch', 'APFS_UpdateApplicationExStatusBatch', 'start', e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('Failed to query applications: ' + e.getMessage());
        }
    }

    /**
     * @description : Processes each batch by updating the application status to 'Application Under Review'.
     *                The trigger will handle SMS sending based on the status change.
     * @param context : The Database.BatchableContext object.
     * @param scope : The list of Application__c records to process.
     */
    public void execute(Database.BatchableContext context, List<Application__c> scope) {
        List<Application__c> applicationsToUpdate = new List<Application__c>();

        try {
            System.debug('Found ' + scope.size() + ' applications to update.');

            for (Application__c app : scope) {
                // Update the application status from 'Submitted' to 'Application Under Review'
                app.Application_External_Status__c = 'Application Under Review';
                applicationsToUpdate.add(app);
            }

            // Perform a bulk update for the application statuses
            if (!applicationsToUpdate.isEmpty()) {
                System.debug('Updating ' + applicationsToUpdate.size() + ' applications.');
                update applicationsToUpdate;
            } else {
                System.debug('No applications to update.');
            }
        } catch (Exception e) {
            // Log the error if the update fails
            APFS_DebugLogUtility.logError('Batch', 'APFS_UpdateApplicationExStatusBatch', 'execute', e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('Failed to update applications: ' + e.getMessage());
        }
    }

    /**
     * @description : Called after all batches are processed.
     * @param context : The Database.BatchableContext object.
     */
    public void finish(Database.BatchableContext context) {
        System.debug('Batch Process Complete: Application statuses updated to "Application Under Review".');
    }
}