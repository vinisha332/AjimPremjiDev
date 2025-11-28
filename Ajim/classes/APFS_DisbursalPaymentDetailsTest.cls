@isTest
public class APFS_DisbursalPaymentDetailsTest {

    // Import the wrapper class from the actual code
    private class ApplicationWrapper {
        public String applicationId;
        public String status;
        public String verificationStatus;
        public String branchName;

        // Constructor to initialize the wrapper class
        public ApplicationWrapper(String applicationId, String status, String verificationStatus, String branchName) {
            this.applicationId = applicationId;
            this.status = status;
            this.verificationStatus = verificationStatus;
            this.branchName = branchName;
        }
    }

    @isTest
    static void testFetchApplicationWithVerification() {
       Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        // Create test data
        Account testAccount = new Account(Name = 'Test Account');
        insert testAccount;

        Contact testContact = new Contact(
            FirstName = 'Test',
            LastName = 'User',
            MobilePhone = '1234567890',
            Referred_By_APF_Or_Partners__c = 'Yes',
            Class_Twelve_Exam_Centre_State__c = 'Uttar Pradesh',
            Class_Twelve_Exam_Centre_District__c = 'Aligarh',
            AccountId = testAccount.Id // Link contact to account
        );
        insert testContact;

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

        // Create the first application
        Application__c testApplication = new Application__c(
            Application_External_Status__c = 'Submitted',
            Application_Internal_Status__c = 'Submitted',
            Contact__c = testContact.Id,
            Scholarship_Round__c = testRound.Id
        );
        insert testApplication;

        Date offerEndDate = Date.newInstance(2025, 8, 31);
        Offer__c testOffer = new Offer__c(Offer_End_Date__c = offerEndDate, Net_Course_Duration__c = 2, Is_Active__c = true, Scholarship_Amount_Per_Installment__c = 2500, Number_Of_Installments_Per_Year__c = 2);
        insert testOffer;

        Application_Offer_Relation__c offerRelation = new Application_Offer_Relation__c(
            Application__c = testApplication.Id,
            Offer__c = testOffer.Id
        );
        insert offerRelation;

        // Create bank detail
        Bank_Detail__c testBankDetail = new Bank_Detail__c(
            Name = 'Test Bank',
            Bank_Ifsc_Code__c = 'IFSC123',
            Bank_Account_Type__c = 'Savings',
            Contact__c = testContact.Id,
            Branch_Name__c = 'Main Branch',
            Encrypted_Bank_Account_Number__c = '1234567890123456'
        );
        insert testBankDetail;
        Disbursement__c testDisbursement = new Disbursement__c(
            Transaction_Successful__c = true,
            Offer__c = testOffer.Id,
            Application__c = testApplication.Id,
            Transaction_Id__c = '123456',
            Payment_Method_Name__c = 'Credit Card',
            Payment_Amount__c = 1000.00,
            Transaction_Description__c = 'CloudOddyssey',
            Transaction_Posting_Date__c = system.today(),
            Debit_Account_Number__c = '1111-2222-3333-4444',
            Receiver_Account_Type__c = 1
        );
        insert testDisbursement;

        // Call the method to test with valid parameters
        Test.startTest();
        List<Bank_Detail__c> result = APFS_DisbursalPaymentDetails.getBankDetailsHistory(testApplication.Id);
        List<APFS_DisbursalPaymentDetails.ApplicationWrapper> results = APFS_DisbursalPaymentDetails.fetchApplicationWithVerification(
            testScholarship.Id,
            'Submitted',
            '',
            '',
            '',
            10,
            null
        );
        Test.stopTest();
    }

    @isTest
    static void testGetApplicationRelatedAllData() {

        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

        Contact testContact = new Contact(
            FirstName = 'Test',
            LastName = 'User',
            MobilePhone = '1234567890',
            Referred_By_APF_Or_Partners__c = 'Yes',
            Class_Twelve_Exam_Centre_State__c = 'Uttar Pradesh',
            Class_Twelve_Exam_Centre_District__c = 'Aligarh'
        );
        insert testContact;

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

        // Create a test application
        Application__c testApplication = new Application__c(
            Contact__c = testContact.Id,
            Scholarship_Round__c = testRound.Id,
            Application_External_Status__c = 'Submitted',
            Application_Internal_Status__c = 'Submitted'
        );
        insert testApplication;

        Date offerEndDate = Date.newInstance(2025, 8, 31);
        Offer__c testOffer = new Offer__c(Offer_End_Date__c = offerEndDate, Net_Course_Duration__c = 2, Is_Active__c = true, Scholarship_Amount_Per_Installment__c = 2500, Number_Of_Installments_Per_Year__c = 2);
        insert testOffer;

        Application_Offer_Relation__c offerRelation = new Application_Offer_Relation__c(
            Application__c = testApplication.Id,
            Offer__c = testOffer.Id
        );
        insert offerRelation;

        Disbursement__c testDisbursement = new Disbursement__c(
            Transaction_Successful__c = true,
            Offer__c = testOffer.Id,
            Application__c = testApplication.Id,
            Transaction_Id__c = '123456',
            Payment_Method_Name__c = 'Credit Card',
            Payment_Amount__c = 1000.00,
            Debit_Account_Number__c = '1111-2222-3333-4444',
            Transaction_Description__c = 'CloudOddyssey',
            Transaction_Posting_Date__c = system.today(),
            Receiver_Account_Type__c = 1
        );
        insert testDisbursement;

        // Call the method to test
        Test.startTest();
        List<Disbursement__c> results = APFS_DisbursalPaymentDetails.getApplicationRelatedAllData(testApplication.Id);
        Test.stopTest();

        // Assert that results are returned
        System.assertNotEquals(null, results);
        System.assertEquals(1, results.size());
        System.assertEquals(testDisbursement.Id, results[0].Id);
    }

    private class MockHttpResponseGenerator implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"status": "success", "message": "SMS sent successfully."}');
            res.setStatusCode(200);
            return res;
        }
    }
}