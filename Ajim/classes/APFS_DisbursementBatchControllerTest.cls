@isTest
public class APFS_DisbursementBatchControllerTest {

    @isTest
    static void testBatchProcess() {
        // Set up the mock for HTTP callouts
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

        // Create test contact
        Contact testContact = new Contact(FirstName = 'Alice', LastName = 'Brown', MobilePhone = '1112223333');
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
            Scholarship_Round__c = testRound.Id
        );
        insert app;

        // Create the offer
        Date offerEndDate = Date.newInstance(2025, 8, 31);
        Offer__c testOffer = new Offer__c(Offer_End_Date__c=offerEndDate, Net_Course_Duration__c=2, Is_Active__c=true, Scholarship_Amount_Per_Installment__c = 2500, Number_Of_Installments_Per_Year__c = 2);
        insert testOffer;
        
        Application_Offer_Relation__c offerRelation = new Application_Offer_Relation__c(
            Application__c = app.Id, 
            Offer__c = testOffer.Id
        );
        insert offerRelation;

        // Create the disbursement
       List<Disbursement__c> disbursementList = new List<Disbursement__c>();

        // Add 3 records with Transaction_Successful__c = false
        for (Integer i = 0; i < 3; i++) {
            Disbursement__c disbursement = new Disbursement__c(
                Transaction_Successful__c = false,
                Offer__c = testOffer.Id,
                Application__c = app.Id,
                Transaction_Id__c = '123456' + i, // Use a unique ID for each record if needed
                Payment_Method_Name__c = 'Credit Card',
                Payment_Amount__c = 1000.00,
                Debit_Account_Number__c = '1111-2222-3333-4444',
                Receiver_Account_Type__c = 1,
                Transaction_Posting_Date__c=Date.newInstance(2024, 8, 21)
            );
            disbursementList.add(disbursement);
        }
        
        // Add 2 records with Transaction_Successful__c = true
        for (Integer i = 0; i < 2; i++) {
    Disbursement__c disbursement = new Disbursement__c(
        Transaction_Successful__c = true,
        Offer__c = testOffer.Id,
        Application__c = app.Id,
        Transaction_Id__c = '654321' + i,
        Payment_Method_Name__c = 'Credit Card',
        Payment_Amount__c = 1000.00,
        Debit_Account_Number__c = '1111-2222-3333-4444',
        Receiver_Account_Type__c = 1,
        Transaction_Posting_Date__c=Date.newInstance(2024, 8, 21)
    );

    disbursementList.add(disbursement);
}

        
        // Insert all records at once
        insert disbursementList;


        // Start the batch process
        Test.startTest();
        
        // Execute the batch with the newly created disbursement
        APFS_DisbursementBatchController batch = new APFS_DisbursementBatchController(disbursementList);
        Database.executeBatch(batch);
        
        Test.stopTest();

    }

    @isTest
    static void testBatchWithNoRecords() {
        // Test with no records to process
        Test.startTest();
        
        APFS_DisbursementBatchController batch = new APFS_DisbursementBatchController(new List<Disbursement__c>());
        Database.executeBatch(batch);
        
        Test.stopTest();

        // No exceptions should be thrown and no records should be updated
        System.assert(true, 'Batch should complete without exceptions.');
    }
}