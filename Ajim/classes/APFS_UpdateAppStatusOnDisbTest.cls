@isTest
public class APFS_UpdateAppStatusOnDisbTest {
    @isTest
    static void testDisbursementTrigger() {
        
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        
        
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
        Offer__c testOffer = new Offer__c(
            Is_Active__c = true,
            Number_Of_Installments_Per_Year__c = 3, 
            Scholarship_Amount_Per_Installment__c = 30000
        );
        insert testOffer;
        
        // Create an Application_Offer_Relation__c to simulate an active offer association
        Application_Offer_Relation__c applicationOfferRelation = new Application_Offer_Relation__c(
            Application__c = app.Id,
            Offer__c = testOffer.Id
        );
        insert applicationOfferRelation;
       

        // Create the disbursement
        Disbursement__c disbursement = new Disbursement__c(
            Transaction_Successful__c = true,
            offer__c=testOffer.Id,
            Application__c = app.Id,
            Transaction_Id__c = '123456',
            Payment_Method_Name__c = 'Credit Card',
            Payment_Amount__c = 1000.00,
            Debit_Account_Number__c = '1111-2222-3333-4444',
            Receiver_Account_Type__c = 1 
        );

        Test.startTest();
        insert disbursement; 
        Test.stopTest();

        
        app = [SELECT Application_External_Status__c, Application_Internal_Status__c FROM Application__c WHERE Id = :app.Id];
        
        
        System.assertEquals('Disbursement Complete', app.Application_External_Status__c, 'External Status should be updated.');
        System.assertEquals('Disbursement Complete', app.Application_Internal_Status__c, 'Internal Status should be updated.');
    }
}