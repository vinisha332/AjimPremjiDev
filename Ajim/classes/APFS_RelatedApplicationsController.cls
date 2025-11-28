/**
 * @description This class handles the retrieval of hierarchical data for Application__c records,
 *              fetching both predecessors (parent hierarchy) and successors (child hierarchy) for a given application.
 * @author            : owais.ahanger@cloudodyssey.co
 * @last modified on  : 05-11-2024
 * @last modified by  : owais.ahanger@cloudodyssey.co
 */

public class APFS_RelatedApplicationsController {
    
     /**
     * @description Retrieves the full hierarchy (both predecessors and successors) for a given application.
     * @param currentApplicationId The ID of the Application__c record for which to retrieve the hierarchy.
     * @return List of maps, each containing the details (Id, Name, IsRenewal) of the related applications in the hierarchy.
     */

    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getApplicationHierarchy(Id currentApplicationId) {
        // Retrieve the current application record
        Application__c currentApp = [
            SELECT Id, Name, Is_Renewal_Application__c, Parent_Renewal_Application__c
            FROM Application__c
            WHERE Id = :currentApplicationId
            LIMIT 1
        ];

        // List to hold the hierarchy of applications
        List<Map<String, Object>> hierarchy = new List<Map<String, Object>>();

        // Fetch all predecessors (parent hierarchy)
        List<Application__c> predecessors = getPredecessors(currentApp);
        for (Application__c app : predecessors) {
            hierarchy.add(convertApplicationToMap(app));
        }


        // Fetch all successors (child hierarchy)
        List<Application__c> successors = getSuccessors(currentApp);
        for (Application__c app : successors) {
            hierarchy.add(convertApplicationToMap(app));
        }

        return hierarchy;
    }

     /**
     * @description Helper method to recursively retrieve all predecessors (parent hierarchy) for an application.
     *              The list is reversed to display from the top-most parent to the immediate parent.
     * @param app The Application__c record from which to start retrieving predecessors.
     * @return List of Application__c records representing the parent hierarchy.
     */
    private static List<Application__c> getPredecessors(Application__c app) {
        List<Application__c> predecessors = new List<Application__c>();
        Id parentId = app.Parent_Renewal_Application__c;

        while (parentId != null) {
            Application__c parentApp = [
                SELECT Id, Name, Is_Renewal_Application__c, Parent_Renewal_Application__c
                FROM Application__c
                WHERE Id = :parentId
				ORDER BY CREATEDDATE DESC
                LIMIT 1
            ];
            predecessors.add(parentApp);
            parentId = parentApp.Parent_Renewal_Application__c;
        }

        // Reverse to display from top-most parent to immediate parent
        List<Application__c> reversedPredecessors = new List<Application__c>();
        for (Integer i = predecessors.size() - 1; i >= 0; i--) {
            reversedPredecessors.add(predecessors[i]);
        }
        return reversedPredecessors;
    }

     /**
     * @description Helper method to recursively retrieve all successors (child hierarchy) for an application.
     *              Uses a queue to ensure all children and their descendants are processed.
     * @param app The Application__c record from which to start retrieving successors.
     * @return List of Application__c records representing the child hierarchy.
     */
    private static List<Application__c> getSuccessors(Application__c app) {
        List<Application__c> successors = new List<Application__c>();
        List<Application__c> queue = new List<Application__c>();
        queue.add(app);

        while (!queue.isEmpty()) {
            Application__c currentApp = queue.remove(0);
            List<Application__c> children = [
                SELECT Id, Name, Is_Renewal_Application__c, Parent_Renewal_Application__c
                FROM Application__c
                WHERE Parent_Renewal_Application__c = :currentApp.Id
				ORDER BY CREATEDDATE DESC
            ];
            successors.addAll(children);
            queue.addAll(children); // Add children to the queue to process their children recursively
        }
        return successors;
    }

     /**
     * @description Helper method to convert an Application__c record to a map structure,
     *              making it easier to return data in a flexible format.
     * @param app The Application__c record to convert.
     * @return A map with the keys 'Id', 'Name', and 'IsRenewal' representing the application details.
     */
    private static Map<String, Object> convertApplicationToMap(Application__c app) {
        Map<String, Object> appMap = new Map<String, Object>();
        appMap.put('Id', app.Id);
        appMap.put('Name', app.Name);
        appMap.put('IsRenewal', app.Is_Renewal_Application__c);
        return appMap;
    }
}