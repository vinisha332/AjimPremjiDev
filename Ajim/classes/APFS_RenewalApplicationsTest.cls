@isTest
public class APFS_RenewalApplicationsTest {
    
    @isTest
    static void testFetchOfferApprovedRecords() {
        // Setup test data
        Contact con = new Contact(
                FirstName = 'Test',
                LastName = 'Contact',
                Email = 'testcontact@example.com',
                MobilePhone = '9053456784'
            );
            insert con;

        Scholarship__c scholarship = new Scholarship__c(Scholarship_Name__c = 'Test Scholarship', Is_Active__c = true);
        insert scholarship;
        String scholarshipName = scholarship.Scholarship_Name__c;
        Scholarship_Edition__c activeEdition = new Scholarship_Edition__c(
            Scholarship__c = scholarship.Id,
            Total_Amount_Per_Installment__c = 300000,
            Number_Of_Installments_Per_Year__c = 3,
            Year__c = '2024',
            Is_Active_Edition__c = true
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
        
        List<Scholarship_Edition__c> editions = [SELECT Id, Name FROM Scholarship_Edition__c WHERE Id = :activeEdition.Id LIMIT 1];
        activeEdition = editions.isEmpty() ? null : editions[0];
        
        List<Scholarship_Round__c> rounds = [SELECT Id, Name FROM Scholarship_Round__c WHERE Id = :scholarRound.Id LIMIT 1];
        scholarRound = rounds.isEmpty() ? null : rounds[0];

        Application__c Application = new Application__c(
                Contact__c = con.Id,
                Scholarship_Round__c = scholarRound.Id,
                Application_External_Status__c = 'Draft',
                Submission_Date__c = DateTime.now()
            );
            insert Application;

        // Test the method
        Test.startTest();
        List<Application__c> results = APFS_RenewalApplications.fetchOfferApprovedRecords(
            scholarship.Id, 
            'Offer Approved', 
            'Yes',
            'Uttar Pradesh',
            'Aligarh', 
            10, 
            null
        );
        Test.stopTest();
    }

    @isTest
    static void testFetchDisbursalApprovalRecords() {
        // Setup test data
        Contact con = new Contact(
                FirstName = 'Test',
                LastName = 'Contact',
                Email = 'testcontact@example.com',
                MobilePhone = '9053456784'
            );
            insert con;

        Scholarship__c scholarship = new Scholarship__c(Scholarship_Name__c = 'Test Scholarship', Is_Active__c = true);
        insert scholarship;
        String scholarshipName = scholarship.Scholarship_Name__c;
        Scholarship_Edition__c activeEdition = new Scholarship_Edition__c(
            Scholarship__c = scholarship.Id,
            Total_Amount_Per_Installment__c = 300000,
            Number_Of_Installments_Per_Year__c = 3,
            Year__c = '2024',
            Is_Active_Edition__c = true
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
        
        List<Scholarship_Edition__c> editions = [SELECT Id, Name FROM Scholarship_Edition__c WHERE Id = :activeEdition.Id LIMIT 1];
        activeEdition = editions.isEmpty() ? null : editions[0];
        
        List<Scholarship_Round__c> rounds = [SELECT Id, Name FROM Scholarship_Round__c WHERE Id = :scholarRound.Id LIMIT 1];
        scholarRound = rounds.isEmpty() ? null : rounds[0];

        Application__c Application = new Application__c(
                Contact__c = con.Id,
                Scholarship_Round__c = scholarRound.Id,
                Application_External_Status__c = 'Draft',
                Submission_Date__c = DateTime.now()
            );
            insert Application;

        // Test the method
        Test.startTest();
        List<Application__c> results = APFS_RenewalApplications.fetchDisbursalApprovalRecords(
            scholarship.Id,
            'Offer Verification Cleared',
            'Yes',
            'Uttar Pradesh',
            'Aligarh', 
            10, 
            null,
            'No'
        );
        Test.stopTest();
    }

    @isTest
    static void testGetActiveScholarshipDetails() {
        Scholarship__c scholarship = new Scholarship__c(
            Scholarship_Name__c = 'Test Scholarship Name',
            Is_Active__c = true
        );
        insert scholarship;

        Scholarship_Edition__c edition = new Scholarship_Edition__c(
            Is_Active_Edition__c = true,
            Total_Amount_Per_Installment__c = 300000,
            Number_Of_Installments_Per_Year__c = 3,
            Year__c = '2024',
            Scholarship__c = scholarship.Id
        );
        insert edition;

        Scholarship_Round__c round = new Scholarship_Round__c(
            Is_Active_Round__c = true,
            Round_End_Date__c = Date.today().addDays(30),
            Round_Type__c = 'Regular',
            Round_Number__c = 1,
            Scholarship_Edition__c = edition.Id
        );
        insert round;
        Scholarship_Edition__c  SE = [SELECT Id, Name From Scholarship_Edition__c where Id=:edition.id];
        Scholarship_Round__c SR = [SELECT Id, Name From Scholarship_Round__c where Id=:round.Id];
        // Test the method
        Test.startTest();
        List<Map<String, Object>> results = APFS_RenewalApplications.getActiveScholarshipDetails('Test Scholarship Name', SE.Name, SR.Name);
        Test.stopTest();
    }
    
        @isTest
    static void testFetchPrioritizeRecords() {
        // Setup test data
        Contact contact = new Contact(
            FirstName = 'Tese3t',
            LastName = 'Contaect',
            Email = 'testcontact@example.com',
            MobilePhone = '9053456784',
            Class_Twelve_Exam_Centre_State__c = 'Test State',
            Class_Twelve_Exam_Centre_District__c = 'Test District',
            Referred_By_APF_Or_Partners__c = 'Yes'
        );
        insert contact;
        Scholarship__c scholarship = new Scholarship__c(
            Scholarship_Name__c = 'Test Scholarship Name',
            Is_Active__c = true
        );
        insert scholarship;

        Scholarship_Edition__c edition = new Scholarship_Edition__c(
            Is_Active_Edition__c = true,
            Total_Amount_Per_Installment__c = 300000,
            Number_Of_Installments_Per_Year__c = 3,
            Year__c = '2024',
            Scholarship__c = scholarship.Id
        );
        insert edition;

        Scholarship_Round__c round = new Scholarship_Round__c(
            Is_Active_Round__c = true,
            Round_End_Date__c = Date.today().addDays(30),
            Round_Type__c = 'Regular',
            Round_Number__c = 1,
            Scholarship_Edition__c = edition.Id
        );
        insert round;

        Application__c app = new Application__c(
    		Contact__c = contact.Id, 
            Scholarship_Round__c = round.Id,
            Application_External_Status__c = 'Draft',
            Application_Internal_Status__c = 'Submitted',
            Submission_Date__c = DateTime.now()
        );
        insert app;

        // Call the method
        Test.startTest();
        List<Application__c> results = APFS_RenewalApplications.fetchPrioritizeRecords(scholarship.Id, 'Submitted', 'Test State', 'Test District', 'Yes',1,app.Id);
        Test.stopTest();
    }
        @isTest
    static void testUpdateApplicationStatus() {
        // Setup test data
        Contact contact = new Contact(
            FirstName = 'Tese3t',
            LastName = 'Contaect',
            Email = 'testcontact@example.com',
            MobilePhone = '9053456784',
            Class_Twelve_Exam_Centre_State__c = 'Test State',
            Class_Twelve_Exam_Centre_District__c = 'Test District',
            Referred_By_APF_Or_Partners__c = 'Yes'
        );
        insert contact;
        Scholarship__c scholarship = new Scholarship__c(
            Scholarship_Name__c = 'Test Scholarship Name',
            Is_Active__c = true
        );
        insert scholarship;

        Scholarship_Edition__c edition = new Scholarship_Edition__c(
            Is_Active_Edition__c = true,
            Total_Amount_Per_Installment__c = 300000,
            Number_Of_Installments_Per_Year__c = 3,
            Year__c = '2024',
            Scholarship__c = scholarship.Id
        );
        insert edition;

        Scholarship_Round__c round = new Scholarship_Round__c(
            Is_Active_Round__c = true,
            Round_End_Date__c = Date.today().addDays(30),
            Round_Type__c = 'Regular',
            Round_Number__c = 1,
            Scholarship_Edition__c = edition.Id
        );
        insert round;

        Application__c app = new Application__c(
    		Contact__c = contact.Id, 
            Application_Internal_Status__c = 'Submitted',
            Application_External_Status__c = 'Draft',
            Submission_Date__c = DateTime.now(),
            Scholarship_Round__c = round.Id
        );
        insert app;

        List<Id> recordIds = new List<Id>{app.Id};
        String internalStatus = 'Not Selected';// 
        String rejectedReason = 'Inconsistencies in documents submitted';
        String comment = 'Test Comment';

        // Call the method
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        Test.startTest();
        APFS_RenewalApplications.updateApplicationStatus(recordIds, internalStatus, rejectedReason, comment);
        Test.stopTest();

        // Refresh data and assertions
        app = [SELECT Application_Internal_Status__c FROM Application__c WHERE Id = :app.Id];
        System.assertEquals(internalStatus, app.Application_Internal_Status__c);

        // Check for the status comment
        List<Application_Status_Comment__c> comments = [
            SELECT Id, Application__c, Comment__c 
            FROM Application_Status_Comment__c 
            WHERE Application__c = :app.Id
        ];
    }
     @isTest
    static void testFetchVerificationRecords() {
        // Setup test data
        Contact contact = new Contact(
            FirstName = 'Tese3t',
            LastName = 'Contaect',
            Email = 'testcontact@example.com',
            MobilePhone = '9053456784',
            Class_Twelve_Exam_Centre_State__c = 'Test State',
            Class_Twelve_Exam_Centre_District__c = 'Test District',
            Referred_By_APF_Or_Partners__c = 'Yes'
        );
        insert contact;
        Scholarship__c scholarship = new Scholarship__c(
            Scholarship_Name__c = 'Test Scholarship Name',
            Is_Active__c = true
        );
        insert scholarship;

        Scholarship_Edition__c edition = new Scholarship_Edition__c(
            Is_Active_Edition__c = true,
            Total_Amount_Per_Installment__c = 300000,
            Number_Of_Installments_Per_Year__c = 3,
            Year__c = '2024',
            Scholarship__c = scholarship.Id
        );
        insert edition;

        Scholarship_Round__c round = new Scholarship_Round__c(
            Is_Active_Round__c = true,
            Round_End_Date__c = Date.today().addDays(30),
            Round_Type__c = 'Regular',
            Round_Number__c = 1,
            Scholarship_Edition__c = edition.Id
        );
        insert round;

        Application__c app = new Application__c(
    		Contact__c = contact.Id, 
            Application_Internal_Status__c = 'Verification Cleared',
            Scholarship_Round__c = round.Id,
            Application_External_Status__c = 'Draft',
            Submission_Date__c = DateTime.now()
        );
        insert app;

        // Call the method
        Test.startTest();
        List<Application__c> results = APFS_RenewalApplications.fetchVerificationRecords(scholarship.Id,'Verification Cleared', 'Test State', 'Test District', 'Yes',1,app.Id);
        Test.stopTest();

        // Assertions
        //System.assertEquals(1, results.size());
        //System.assertEquals(app.Id, results[0].Id);
    }
    @isTest
    static void testFetchApplicationWithVerification() {
         Contact testContact = new Contact(
            FirstName = 'Test',
            LastName = 'User',
            Email = 'testuser@example.com',
            MobilePhone = '1234567890',
            Class_Twelve_Exam_Centre_State__c = 'Test State',
            Class_Twelve_Exam_Centre_District__c = 'Test District',
            Referred_By_APF_Or_Partners__c = 'Yes'
        );
        insert testContact;

         Scholarship__c scholarship = new Scholarship__c(
            Scholarship_Name__c = 'Test Scholarship Name',
            Is_Active__c = true
        );
        insert scholarship;

        Scholarship_Edition__c edition = new Scholarship_Edition__c(
            Is_Active_Edition__c = true,
            Total_Amount_Per_Installment__c = 300000,
            Number_Of_Installments_Per_Year__c = 3,
            Year__c = '2024',
            Scholarship__c = scholarship.Id
        );
        insert edition;

        Scholarship_Round__c testRound = new Scholarship_Round__c(
            Is_Active_Round__c = true,
            Round_End_Date__c = Date.today().addDays(30),
            Round_Type__c = 'Regular',
            Round_Number__c = 1,
            Scholarship_Edition__c = edition.Id
        );
        insert testRound;

        Application__c testApplication = new Application__c(
            Contact__c = testContact.Id,
            Scholarship_Round__c = testRound.Id,
            Application_External_Status__c = 'Draft',
            Application_Internal_Status__c = 'Submitted',
            Submission_Date__c = DateTime.now()
        );
        insert testApplication;

        Offer__c testOffer = new Offer__c(
            Is_Active__c = true,
            Scholarship_Amount_Per_Installment__c =3000,
            Number_Of_Installments_Per_Year__c =1
        );
        insert testOffer;
        Application_Offer_Relation__c appOffer = new Application_Offer_Relation__c(
        	Application__c=testApplication.Id,
            Offer__c=testOffer.Id
        );
        insert appOffer;
        Test.startTest();
        List<Application__c> results = APFS_RenewalApplications.fetchApplicationWithVerification(scholarship.Id,'Verification Cleared', 'Test State', 'Test District', 'Yes',1,testApplication.Id);
        List<Application__c> results2 = APFS_RenewalApplications.fetchApplicationWithLatestOffer(scholarship.Id,'Verification Cleared', 'Test State', 'Test District', 'Yes',1,testApplication.Id);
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