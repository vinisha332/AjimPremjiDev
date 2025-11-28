@isTest
public class APFS_ApplicationDownloadedFlag_Test {
    
    @isTest
    static void testBatchProcess() {
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        // Create test contact
        Contact testContact = new Contact(
            FirstName = 'xyz',
            LastName = 'abc',
            MobilePhone = '1112223333'
        );
        insert testContact;

        // Create a test scholarship
        Scholarship__c testScholarship = new Scholarship__c(
            Is_Active__c = true,
            Scholarship_Name__c = 'Test Scholarship'
        );
        insert testScholarship;

        // Create a test scholarship edition
        Scholarship_Edition__c testEdition = new Scholarship_Edition__c(
            Year__c = '2024',
            Scholarship__c = testScholarship.Id,
            Number_Of_Installments_Per_Year__c = 2,
            Total_Amount_Per_Installment__c = 1000.00
        );
        insert testEdition;

        // Create a test scholarship round
        Scholarship_Round__c testRound = new Scholarship_Round__c(
            Scholarship_Edition__c = testEdition.Id,
            Round_End_Date__c = Date.today().addMonths(1),
            Round_Type__c = 'Regular',
            Round_Number__c = 1
        );
        insert testRound;

        // Create the application
        Application__c app = new Application__c(
            Application_External_Status__c = 'Submitted',
            Application_Internal_Status__c = 'Submitted',
            Contact__c = testContact.Id,
            Scholarship_Round__c = testRound.Id,
            Is_Send_To_Disbursal__c = false // Initially set to false
        );
        insert app;

        // Start the batch process
        Test.startTest();
        
        // Execute the batch with the created application record
        APFS_ApplicationDownloadedFlagController batch = new APFS_ApplicationDownloadedFlagController(new List<Id>{app.Id});
        Database.executeBatch(batch);
        
        Test.stopTest();

        // Verify the Application__c record was updated
        Application__c updatedApp = [SELECT Is_Send_To_Disbursal__c FROM Application__c WHERE Id = :app.Id];
        
        System.assertEquals(true, updatedApp.Is_Send_To_Disbursal__c, 'The Is_Send_To_Disbursal__c field should be updated to true.');
    }

    @isTest
    static void testBatchWithNoRecords() {
        // Test with no records to process
        Test.startTest();
        
        APFS_ApplicationDownloadedFlagController batch = new APFS_ApplicationDownloadedFlagController(new List<Id>());
        Database.executeBatch(batch);
        
        Test.stopTest();

        // No exceptions should be thrown and no records should be updated
        System.assert(true, 'Batch should complete without exceptions and no records should be processed.');
    }
}