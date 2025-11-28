/**
 * @description       : Handles the unique Identifier fields with combination of passing year,
 *						State and Roll Number of class 10 and class 12.
 * @last modified on  : 22-10-2024
 * @last modified by  : girish.kumar@cloudodyssey.co
 * Test Class         : APFS_UniquefieldUpdateTriggerHandlerTest
 **/
public class APFS_UniquefieldUpdateTriggerHandler {
    
    /**
     * @description       : Handles fields after contact is updated, specifically monitoring any related field Chnages
     *                      Adds Contacts to a list and do the updation of field accordingly.
     * @param NewContactFields    : The new list of Contact records after the update.
     * @param oldCOntactFieldsMap  : A map of the old Case records, keyed by Id.
     **/
  

    public static void handleContactAfterUpdate(List<Contact> newContacts, Map<Id, Contact> oldContacts) {
        Map<Id, Contact> contactsToUpdateMap = new Map<Id, Contact>();
    
        for (Contact con : newContacts) {
            Contact oldCon = oldContacts.get(con.Id);
    
            // Check Class Ten details
            if (oldCon.Class_Ten_Exam_Centre_State__c != con.Class_Ten_Exam_Centre_State__c || 
                oldCon.Class_Ten_Year_Of_Passing__c != con.Class_Ten_Year_Of_Passing__c || 
                oldCon.Class_Ten_Rollno__c != con.Class_Ten_Rollno__c) {
    
                List<Application__c> applications = [
                    SELECT Id
                    FROM Application__c
                    WHERE Contact__c = :con.Id
                ];
    
                if (!applications.isEmpty()) {
                    if (!contactsToUpdateMap.containsKey(con.Id)) {
                        contactsToUpdateMap.put(con.Id, new Contact(Id = con.Id));
                    }
                    String classtenstate = con.Class_Ten_Exam_Centre_State__c != null ? 
                        con.Class_Ten_Exam_Centre_State__c.replaceAll(' ', '') : '';
    
                    contactsToUpdateMap.get(con.Id).Class_Ten_Rollno_Unique_Identifier__c = 
                        con.Class_Ten_Year_Of_Passing__c + classtenstate + con.Class_Ten_Rollno__c;
                }
            }
    
            // Check Class Twelve details
            if (oldCon.Class_Twelve_Exam_Centre_State__c != con.Class_Twelve_Exam_Centre_State__c || 
                oldCon.Class_Twelve_Year_Of_Passing__c != con.Class_Twelve_Year_Of_Passing__c || 
                oldCon.Class_Twelve_Rollno__c != con.Class_Twelve_Rollno__c) {
    
                List<Application__c> applications = [
                    SELECT Id
                    FROM Application__c
                    WHERE Contact__c = :con.Id 
                ];
    
                if (!applications.isEmpty()) {
                    if (!contactsToUpdateMap.containsKey(con.Id)) {
                        contactsToUpdateMap.put(con.Id, new Contact(Id = con.Id));
                    }
                    String classtwelvestate = con.Class_Twelve_Exam_Centre_State__c != null ? 
                        con.Class_Twelve_Exam_Centre_State__c.replaceAll(' ', '') : '';
    
                    contactsToUpdateMap.get(con.Id).Class_Twelve_Rollno_Unique_Identifier__c = 
                        con.Class_Twelve_Year_Of_Passing__c + classtwelvestate + con.Class_Twelve_Rollno__c;
                }
            }
        }
    
        // Perform the update if there are contacts to update
        if (!contactsToUpdateMap.isEmpty()) { 
            List<Contact> contactsToUpdate = new List<Contact>(contactsToUpdateMap.values());
            try {
                system.debug('contactsToUpdate: ' + contactsToUpdate);
                update contactsToUpdate;
            } catch (Exception e) {
                System.debug('Error during contact update: ' + e.getMessage());
                throw new APFS_CustomException('Duplicate Value Found: ' + e.getMessage());
            }
        }
    }

}