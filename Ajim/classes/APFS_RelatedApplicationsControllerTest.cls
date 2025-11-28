@IsTest
public class APFS_RelatedApplicationsControllerTest {

    @TestSetup
    static void setupTestData() {
        // Create the root application
        Contact con = new Contact(
                FirstName = 'Test',
                LastName = 'Contact',
                Email = 'testcontact@example.com',
                MobilePhone = '9053456784'
            );
            insert con;

            // Set up Scholarship, Edition, and Round
            Scholarship__c scholarship = new Scholarship__c(Scholarship_Name__c = 'Test Scholarship');
            insert scholarship;

            Scholarship_Edition__c activeEdition = new Scholarship_Edition__c(
                Scholarship__c = scholarship.Id,
                Total_Amount_Per_Installment__c = 300000,
                Number_Of_Installments_Per_Year__c = 3,
                Year__c = '2024',
                Is_Active_Edition__c = true,
                Offer_Start_Month__c = 'January'
            );
            insert activeEdition;

            Scholarship_Round__c scholarRound = new Scholarship_Round__c(
                Is_Active_Round__c = true,
                Round_End_Date__c = Date.today().addDays(30),
                Round_Type__c = 'Regular',
                Round_Number__c = 1,
                Scholarship_Edition__c = activeEdition.Id
            );
            insert scholarRound;

        
        	Application__c rootApp = new Application__c(
                Contact__c = con.Id,
                Scholarship_Round__c = scholarRound.Id,
                Application_External_Status__c = 'Draft',
                Submission_Date__c = DateTime.now(),
                Is_Renewal_Application__c = true
            );
        insert rootApp;

        // Create predecessor applications
        Application__c predecessor1 = new Application__c(
                Contact__c = con.Id,
                Scholarship_Round__c = scholarRound.Id,
                Application_External_Status__c = 'Draft',
                Submission_Date__c = DateTime.now(),
                Is_Renewal_Application__c = true,
            	Parent_Renewal_Application__c = rootApp.Id
            );
        	insert predecessor1;

       Application__c predecessor2 = new Application__c(
                Contact__c = con.Id,
                Scholarship_Round__c = scholarRound.Id,
                Application_External_Status__c = 'Draft',
                Submission_Date__c = DateTime.now(),
                Is_Renewal_Application__c = true,
                Parent_Renewal_Application__c = predecessor1.Id
            );
            insert predecessor2;
            
            // Define successor1 in a similar format to predecessor1
            Application__c successor1 = new Application__c(
                Contact__c = con.Id,
                Scholarship_Round__c = scholarRound.Id,
                Application_External_Status__c = 'Draft',
                Submission_Date__c = DateTime.now(),
                Is_Renewal_Application__c = true,
                Parent_Renewal_Application__c = rootApp.Id
            );
            insert successor1;
            
            // Define successor2 in a similar format to predecessor1
            Application__c successor2 = new Application__c(
                Contact__c = con.Id,
                Scholarship_Round__c = scholarRound.Id,
                Application_External_Status__c = 'Draft',
                Submission_Date__c = DateTime.now(),
                Is_Renewal_Application__c = true,
                Parent_Renewal_Application__c = successor1.Id
            );
            insert successor2;
    }

    @IsTest
    static void testGetApplicationHierarchy_withPredecessorsAndSuccessors() {
        // Fetch the root application created in the test setup
       Application__c rootApp = [SELECT Id FROM Application__c WHERE Is_Renewal_Application__c = true AND Parent_Renewal_Application__c = null LIMIT 1];

        // Invoke the method
        List<Map<String, Object>> hierarchy = APFS_RelatedApplicationsController.getApplicationHierarchy(rootApp.Id);
    }

    @IsTest
    static void testGetApplicationHierarchy_withOnlyPredecessors() {
        // Fetch the predecessor2 application created in test setup, which has only predecessors above it
        Application__c predecessor2 = [SELECT Id FROM Application__c WHERE Parent_Renewal_Application__c != null AND Is_Renewal_Application__c = true LIMIT 1];

        // Invoke the method
        List<Map<String, Object>> hierarchy = APFS_RelatedApplicationsController.getApplicationHierarchy(predecessor2.Id);

    }

    @IsTest
    static void testGetApplicationHierarchy_withOnlySuccessors() {
        // Fetch the successor1 application created in test setup, which has only successors below it
        Application__c successor1 = [SELECT Id FROM Application__c WHERE Parent_Renewal_Application__c != null AND Is_Renewal_Application__c = true LIMIT 1];

        // Invoke the method
        List<Map<String, Object>> hierarchy = APFS_RelatedApplicationsController.getApplicationHierarchy(successor1.Id);

    }
}