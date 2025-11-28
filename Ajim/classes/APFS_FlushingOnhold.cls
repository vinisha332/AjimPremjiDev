public class APFS_FlushingOnhold {
  /**
     * Flush only “On Hold” applications for the given L1 user Ids.
     */
    public static void flushOnHoldApplications(Set<Id> l1UserIds) {
        if (l1UserIds.isEmpty()) return;

        // Query all “On hold” applications assigned to those users
        List<Application__c> onHoldApps = [
            SELECT Id, Assigned_To__c, Application_Internal_Status__c
            FROM Application__c
            WHERE Assigned_To__c IN :l1UserIds
            AND Application_Internal_Status__c = 'On hold'
        ];

        // Unassign each
        for (Application__c app : onHoldApps) {
            app.Assigned_To__c = null;
        }

        if (!onHoldApps.isEmpty()) {
            update onHoldApps;
            System.debug('✅ On-Hold applications flushed for L1 users: ' + l1UserIds);
        }
    }
}