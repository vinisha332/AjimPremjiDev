/**
 @description       : Batch Apex class for updating class10 and class12 unique indentifer field with combination 
						of year of passing , state and roll number.
 *                      This class implements the Database.Batchable interface to process and update a batch of
 *                      Contact records in Salesforce. It includes methods for querying, executing the batch 
 *                      process, and handling any post-processing tasks.
 * @author            : girish.kumar@cloudodyssey.co
 * @last modified on  : 22-10-2024
 * @last modified by  : girish.kumar@cloudodyssey.co
 * Test Class         : APFS_UniqueIdentifierBatchTest
**/
global class APFS_UniqueIdentifierBatch implements Database.Batchable<SObject> {
     
    /**
     * @description Retrieves the query locator for the batch job, which includes all contacts with external status of application 
      is Application Under Review.
     * @return Database.QueryLocator A query locator containing the records to be processed.
     */
    global Database.QueryLocator start(Database.BatchableContext BC) {
    return Database.getQueryLocator(
    'SELECT Id, Class_Ten_Rollno__c, Class_Ten_Exam_Centre_State__c, Class_Ten_Year_Of_Passing__c, Class_Twelve_Year_Of_Passing__c, Class_Twelve_Exam_Centre_State__c, Class_Twelve_Rollno__c ' +
    'FROM Contact ' +
    'WHERE Id IN (SELECT Contact__c FROM Application__c WHERE Application_External_Status__c = \'Application Under Review\')'
);
}
     global void execute(Database.BatchableContext BC, List<SObject> scope) {
    List<Contact> contactsToUpdate = new List<Contact>();
        system.debug('Contact  Batch Started');
	//loop through each record in batches
    for (SObject obj : scope) {
        Contact contact = (Contact)obj;

       
        // Check if Class_Ten_Rollno__c is not null
        if (contact.Class_Ten_Rollno__c != null && contact.Class_Ten_Exam_Centre_State__c!=null && contact.Class_Ten_Year_Of_Passing__c!=null) 
        {
            String classtenstate = contact.Class_Ten_Exam_Centre_State__c != null ? 
                   contact.Class_Ten_Exam_Centre_State__c.replaceAll(' ', '') : '';
            
            contact.Class_Ten_Rollno_Unique_Identifier__c = contact.Class_Ten_Year_Of_Passing__c +
                               classtenstate+
                               contact.Class_Ten_Rollno__c;
        }
        if (contact.Class_Twelve_Rollno__c != null  && contact.Class_Twelve_Exam_Centre_State__c!=null && contact.Class_Twelve_Year_Of_Passing__c!=null) {
                    
                     String classtwelvestate = contact.Class_Twelve_Exam_Centre_State__c != null ? 
                   contact.Class_Twelve_Exam_Centre_State__c.replaceAll(' ', '') : '';
            
                    contact.Class_Twelve_Rollno_Unique_Identifier__c = contact.Class_Twelve_Year_Of_Passing__c +
                                       classtwelvestate+
                                       contact.Class_Twelve_Rollno__c;
                }
        
            contactsToUpdate.add(contact);
    }

          if (!contactsToUpdate.isEmpty()) {
              system.debug('Contact Update batch in progress');
          	try {
                 Database.SaveResult[] contactResults = Database.update(contactsToUpdate, false);
        		for (Database.SaveResult contactResult : contactResults) {
            		if (!contactResult.isSuccess()) {
                       
                        system.debug('Failed Contact Id'+contactResult.getId()+'\n');
                		String errorMessage = 'Error Updating the contact unique field ' + contactResult.getId() + ': ' + contactResult.getErrors()[0].getMessage();
                		APFS_DebugLogUtility.logError('Class','APFS_UniqueIdentifierBatch','APFS_UniqueIdentifierBatch-contactsToUpdate','errorMessage',UserInfo.getUserId());
                		throw new APFS_CustomException(errorMessage);
            		}
        		}
				   
			system.debug('Contact Update batch successful');     
         
            } 
            catch (Exception e) {
                	System.debug('Error during update: ' + e.getMessage());
                	throw new APFS_CustomException('Error during update: ' + e.getMessage());
            }
       
	}
}
    global void finish(Database.BatchableContext bc) {
        system.debug('Contact Update batch completed'); 
    }
}