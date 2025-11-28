@isTest
public class APFS_DisbursementTriggerHandlerTest {
    
    @isTest
    static void testHandleAfterInsertUpdate() {
        
		Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        // Step 1: Set up test data
        List<Disbursement__c> testDisbursements = new List<Disbursement__c>();
        
        Contact testContact = new Contact(FirstName = 'Alice', LastName = 'Brown', MobilePhone = '1112223333');
        insert testContact;

        
        Scholarship__c testScholarship = new Scholarship__c(
            Is_Active__c = true,
            Scholarship_Name__c = 'Test Scholarship'
        );
        insert testScholarship;

        // Create a test Scholarship Edition
        Scholarship_Edition__c testEdition = new Scholarship_Edition__c(
            Year__c = '2024',
            Scholarship__c = testScholarship.Id,
            Number_Of_Installments_Per_Year__c = 2,
            Total_Amount_Per_Installment__c = 1000.00
        );
        insert testEdition;

        // Create a test Scholarship Round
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
        
        Date offerEndDate = Date.newInstance(2025, 8, 31);

        Offer__c testOffer = new Offer__c(Offer_End_Date__c=offerEndDate,Net_Course_Duration__c=2,Is_Active__c=true,Scholarship_Amount_Per_Installment__c = 2500, Number_Of_Installments_Per_Year__c = 2);
        insert testOffer;
        
        Application_Offer_Relation__c offerRelation = new Application_Offer_Relation__c(
            Application__c = app.Id, 
            Offer__c = testOffer.Id
        );
        insert offerRelation;
       
        
        // Creating a couple of test Disbursement__c records
        for (Integer i = 0; i < 5; i++) {
            testDisbursements.add(new Disbursement__c(
                Transaction_Successful__c = true,
                offer__c=testOffer.Id,
                Application__c = app.Id,
                Transaction_Id__c = '123456',
                Payment_Method_Name__c = 'Credit Card',
                Payment_Amount__c = 1000.00,
                Debit_Account_Number__c = '1111-2222-3333-4444',
                Receiver_Account_Type__c = 1
                ));
        }
        
        insert testDisbursements;

        Test.startTest();
        APFS_DisbursementTriggerHandler.handleAfterInsertUpdate(testDisbursements);
        Test.stopTest();

        

        
    }

}