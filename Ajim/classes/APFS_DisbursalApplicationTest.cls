@isTest
public class APFS_DisbursalApplicationTest {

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
    static void testfetchAmountPayable() {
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
        List<Id> appList = new List<Id>();
        appList.add(testApplication.id);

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
            Debit_Account_Number__c = '1111-2222-3333-4444',
            Receiver_Account_Type__c = 1,
            Transaction_Posting_Date__c=Date.newInstance(2024, 8, 21)
        );
        insert testDisbursement;

        // Call the method to test with valid parameters
        Test.startTest();
        List<APFS_DisbursalApplication.ApplicationWrapper> results = APFS_DisbursalApplication.fetchAmountPayable(
            testScholarship.Id,
            'Submitted',
            '',
            '',
            '',
            10,
            null
        );
        List<APFS_DisbursalApplication.ApplicationWrapper> resultsfetchAmountPayable = APFS_DisbursalApplication.fetchAmountPayableStatement(
            testScholarship.Id,
            'Submitted',
            '',
            '',
            '',
            10,
            null,
            'All'
            
        );
        APFS_DisbursalApplication.updateDownloadedApplicationFlag(appList);
        Disbursement__c resultForDisbursalMethod = APFS_DisbursalApplication.getOfferApplicationAdmissionDetails(testApplication.Id, testOffer.Id);
        Test.stopTest();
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