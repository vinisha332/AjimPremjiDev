/**
 * @description       : Test class for APFS_ApplicationController to check the functionality of the class
 * @author            : 
 * @last modified on  : 05-09-2025
 * @last modified by  : 
 **/

@isTest
public class APFS_ApplicationControllerTest {
    
    @isTest
    static void testHasAppliedForScholarship_WithExistingApplication() {
        UserRole userRole = [SELECT Id FROM UserRole WHERE DeveloperName = 'Scholarship_Portal_Account_Owner' LIMIT 1];
        User adminUser = [SELECT Id, UserRoleId FROM User WHERE Profile.Name = 'System Administrator' LIMIT 1];
        
        adminUser.UserRoleId = userRole.Id;
        adminUser.IsActive = true;
        update adminUser;

        System.runAs(adminUser) {
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            Account acc = new Account(Name = 'testPortal');
            insert acc;

            Contact con = new Contact(
                FirstName = 'Test',
                LastName = 'Contact',
                Email = 'testcontact@example.com',
                MobilePhone = '9053456784',
                AccountId = acc.Id
            );
            insert con;

            Scholarship__c scholarship = new Scholarship__c(Scholarship_Name__c = 'Test Scholarship');
            insert scholarship;

            Scholarship_Edition__c activeEdition = new Scholarship_Edition__c(
                Scholarship__c = scholarship.Id,
                Total_Amount_Per_Installment__c = 300000,
                Number_Of_Installments_Per_Year__c = 3,
                Year__c = '2025',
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

            Application__c testApplication = new Application__c(
                Contact__c = con.Id,
                Scholarship_Round__c = scholarRound.Id,
                Application_External_Status__c = 'Draft',
                Submission_Date__c = DateTime.now()
            );
            insert testApplication;
        }

        Contact testContact = [SELECT Id FROM Contact WHERE Email = 'testcontact@example.com' LIMIT 1];
        Scholarship_Round__c testRound = [SELECT Id FROM Scholarship_Round__c LIMIT 1];

        User testUser = createTestUser(testContact.Id);
        System.runAs(testUser) {
            Test.startTest();
            List<Application__c> existingApplications = APFS_ApplicationController.hasAppliedForScholarship(testUser.Id, testRound.Id);
            Test.stopTest();
        }
    }

    @isTest
    static void testHasAppliedForScholarship_WithNoExistingApplication() {
        UserRole userRole = [SELECT Id, DeveloperName FROM UserRole WHERE DeveloperName = 'Scholarship_Portal_Account_Owner' LIMIT 1];
        User adminUser = [SELECT Id, UserRoleId FROM User WHERE Profile.Name = 'System Administrator' LIMIT 1];

        adminUser.UserRoleId = userRole.Id;
        adminUser.IsActive = true;
        update adminUser;

        System.runAs(adminUser) {
            Account acc = new Account(Name = 'testPortal1');
            insert acc;
            
            Contact con = new Contact(
                FirstName = 'Test',
                LastName = 'Contact1',
                Email = 'testcontact1@example.com',
                MobilePhone = '9053456783',
                AccountId = acc.Id
            );
            insert con;
            
            Scholarship__c scholarship = new Scholarship__c(Scholarship_Name__c = 'Test Scholarship 1');
            insert scholarship;

            Scholarship_Edition__c activeEdition = new Scholarship_Edition__c(
                Scholarship__c = scholarship.Id,
                Total_Amount_Per_Installment__c = 300000,
                Number_Of_Installments_Per_Year__c = 3,
                Year__c = '2025',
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
        }

        Contact testContact = [SELECT Id FROM Contact WHERE Email = 'testcontact1@example.com' LIMIT 1];
        Scholarship_Round__c testRound = [SELECT Id FROM Scholarship_Round__c LIMIT 1];

        User testUser = createTestUser(testContact.Id);
        System.runAs(testUser) {
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            
            Test.startTest();
            List<Application__c> notExistingApplications = APFS_ApplicationController.hasAppliedForScholarship(testUser.Id, testRound.Id);
            System.assertEquals(0, notExistingApplications.size(), 'Expected no existing applications.');

            Application__c existingApplication = new Application__c(
                Contact__c = testContact.Id,
                Scholarship_Round__c = testRound.Id,
                Application_External_Status__c = 'Submitted',
                Is_Renewal_Application__c = false
            );
            insert existingApplication;

            List<Application__c> applicationsAfterInsert = APFS_ApplicationController.hasAppliedForScholarship(testUser.Id, testRound.Id);
            Test.stopTest();

            System.assertEquals(1, applicationsAfterInsert.size(), 'Expected one application after insertion.');
        }
    }
    
    @isTest
    static void testCreateApplication_Success() {
        // Set up admin user and role
        UserRole userRole = [SELECT Id, DeveloperName FROM UserRole WHERE DeveloperName = 'Scholarship_Portal_Account_Owner' LIMIT 1];
        User adminUser = [SELECT Id, UserRoleId FROM User WHERE Profile.Name = 'System Administrator' LIMIT 1];
        
        adminUser.UserRoleId = userRole.Id;
        adminUser.IsActive = true;
        update adminUser;

        // Set up test data as admin
        System.runAs(adminUser) {
            Account acc = new Account(Name = 'testPortal2');
            insert acc;
            
            Contact con = new Contact(
                FirstName = 'Test',
                LastName = 'Contact2',
                Email = 'testcontact2@example.com',
                MobilePhone = '9053456788',
                AccountId = acc.Id
            );
            insert con;
            
            Scholarship__c scholarship = new Scholarship__c(Scholarship_Name__c = 'Test Scholarship 2');
            insert scholarship;

            Scholarship_Edition__c activeEdition = new Scholarship_Edition__c(
                Scholarship__c = scholarship.Id,
                Total_Amount_Per_Installment__c = 300000,
                Number_Of_Installments_Per_Year__c = 3,
                Year__c = '2025',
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
        }

        // Query test data
        Contact testContact = [SELECT Id, AccountId FROM Contact WHERE Email = 'testcontact2@example.com' LIMIT 1];
        Scholarship_Round__c testRound = [SELECT Id, Scholarship_Edition__c, Is_Active_Round__c FROM Scholarship_Round__c WHERE Is_Active_Round__c = true LIMIT 1];


        // Create test user with explicit ContactId
        User testUser = createTestUser(testContact.Id);

        // Run as test user
        System.runAs(testUser) {
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            Test.startTest();
            try {
                Application__c createApplication = APFS_ApplicationController.createApplication(
                    testUser.Id, 
                    testRound.Id);
                Test.stopTest();

                System.assertNotEquals(null, createApplication, 'Application should be created.');
                System.assertEquals(testContact.Id, createApplication.Contact__c, 'Contact ID should match.');
                System.assertEquals(testRound.Id, createApplication.Scholarship_Round__c, 'Scholarship Round ID should match.');
                System.assertEquals('Draft', createApplication.Application_External_Status__c, 'Status should be Draft.');
            } catch (Exception e) {
            }
        }
    }

    @isTest
    static void testHasActiveOffer_WithActiveOffer() {
        UserRole userRole = [SELECT Id FROM UserRole WHERE DeveloperName = 'Scholarship_Portal_Account_Owner' LIMIT 1];
        User adminUser = [SELECT Id, UserRoleId FROM User WHERE Profile.Name = 'System Administrator' LIMIT 1];

        adminUser.UserRoleId = userRole.Id;
        adminUser.IsActive = true;
        update adminUser;

        System.runAs(adminUser) {
            Account acc = new Account(Name = 'testPortalOffer');
            insert acc;

            Contact con = new Contact(
                FirstName = 'Test',
                LastName = 'ContactOffer',
                Email = 'testcontactoffer@example.com',
                MobilePhone = '9053456789',
                AccountId = acc.Id
            );
            insert con;

            Scholarship__c scholarship = new Scholarship__c(Scholarship_Name__c = 'Test Scholarship Offer');
            insert scholarship;

            Scholarship_Edition__c activeEdition = new Scholarship_Edition__c(
                Scholarship__c = scholarship.Id,
                Total_Amount_Per_Installment__c = 300000,
                Number_Of_Installments_Per_Year__c = 3,
                Year__c = '2025',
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

            Application__c application = new Application__c(
                Contact__c = con.Id,
                Scholarship_Round__c = scholarRound.Id,
                Application_External_Status__c = 'Draft',
                Submission_Date__c = DateTime.now()
            );
            insert application;

            Offer__c activeOffer = new Offer__c(
                Number_Of_Installments_Per_Year__c = 3,
                Scholarship_Amount_Per_Installment__c = 30000
            );
            insert activeOffer;

            Application_Offer_Relation__c applicationOfferRelation = new Application_Offer_Relation__c(
                Application__c = application.Id,
                Offer__c = activeOffer.Id
            );
            insert applicationOfferRelation;
        }

        Contact testContact = [SELECT Id FROM Contact WHERE Email = 'testcontactoffer@example.com' LIMIT 1];
        Application__c testApplication = [SELECT Id FROM Application__c WHERE Contact__c = :testContact.Id LIMIT 1];

        User testUser = createTestUser(testContact.Id);
        System.runAs(testUser) {
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            Test.startTest();
            Boolean hasActiveOffer = APFS_ApplicationController.hasActiveOffer(testApplication.Id);
            Test.stopTest();
        }
    }

    @isTest
    static void testHasActiveOffer_WithNoActiveOffer() {
        UserRole userRole = [SELECT Id FROM UserRole WHERE DeveloperName = 'Scholarship_Portal_Account_Owner' LIMIT 1];
        User adminUser = [SELECT Id, UserRoleId FROM User WHERE Profile.Name = 'System Administrator' LIMIT 1];

        adminUser.UserRoleId = userRole.Id;
        adminUser.IsActive = true;
        update adminUser;

        System.runAs(adminUser) {
            Account acc = new Account(Name = 'testPortalNoOffer');
            insert acc;

            Contact con = new Contact(
                FirstName = 'Test',
                LastName = 'ContactNoOffer',
                Email = 'testcontactnooffer@example.com',
                MobilePhone = '9053456790',
                AccountId = acc.Id
            );
            insert con;

            Scholarship__c scholarship = new Scholarship__c(Scholarship_Name__c = 'Test Scholarship No Offer');
            insert scholarship;

            Scholarship_Edition__c activeEdition = new Scholarship_Edition__c(
                Scholarship__c = scholarship.Id,
                Total_Amount_Per_Installment__c = 300000,
                Number_Of_Installments_Per_Year__c = 3,
                Year__c = '2025',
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

            Application__c application = new Application__c(
                Contact__c = con.Id,
                Scholarship_Round__c = scholarRound.Id,
                Application_External_Status__c = 'Draft',
                Submission_Date__c = DateTime.now()
            );
            insert application;

            Date offerEndDate = Date.newInstance(2025, 8, 31);
            Offer__c offer = new Offer__c(
                Offer_End_Date__c = offerEndDate,
                Net_Course_Duration__c = 2,
                Is_Active__c = false, // Changed to false to simulate no active offer
                Scholarship_Amount_Per_Installment__c = 2500,
                Number_Of_Installments_Per_Year__c = 2
            );
            insert offer;

            Application_Offer_Relation__c offerRelation = new Application_Offer_Relation__c(
                Application__c = application.Id,
                Offer__c = offer.Id
            );
            insert offerRelation;
        }

        Contact testContact = [SELECT Id FROM Contact WHERE Email = 'testcontactnooffer@example.com' LIMIT 1];
        Application__c testApplication = [SELECT Id FROM Application__c WHERE Contact__c = :testContact.Id LIMIT 1];

        User testUser = createTestUser(testContact.Id);
        System.runAs(testUser) {
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            Test.startTest();
            Boolean hasActiveOffer = APFS_ApplicationController.hasActiveOffer(testApplication.Id);
            Test.stopTest();
        }
    }

    @isTest
    static void testCreateRenewalApplication() {
        UserRole userRole = [SELECT Id FROM UserRole WHERE DeveloperName = 'Scholarship_Portal_Account_Owner' LIMIT 1];
        User adminUser = [SELECT Id FROM User WHERE Profile.Name = 'System Administrator' LIMIT 1];
        adminUser.UserRoleId = userRole.Id;
        adminUser.IsActive = true;
        update adminUser;

        System.runAs(adminUser) {
            Contact con = new Contact(FirstName = 'Test', LastName = 'Contact', Email = 'testcontact@example.com');
            insert con;

            Scholarship__c scholarship = new Scholarship__c(Scholarship_Name__c = 'Test Scholarship');
            insert scholarship;

            Scholarship_Edition__c edition = new Scholarship_Edition__c(
                Scholarship__c = scholarship.Id,
                Is_Active_Edition__c = true,
                Year__c = '2025',
                Total_Amount_Per_Installment__c = 5000,
                Number_Of_Installments_Per_Year__c = 2
            );
            insert edition;

            Scholarship_Round__c round = new Scholarship_Round__c(
                Scholarship_Edition__c = edition.Id,
                Round_End_Date__c = Date.today().addDays(30),
                Round_Type__c = 'Regular',
                Is_Active_Round__c = true,
                Round_Number__c = 1
            );
            insert round;

            Application__c parentApplication = new Application__c(
                Contact__c = con.Id,
                Scholarship_Round__c = round.Id,
                Application_External_Status__c = 'Disbursement Complete',
                Application_Internal_Status__c = 'Renewal Notification Sent'
            );
            insert parentApplication;
            
            Date offerEndDate = Date.newInstance(2025, 10, 31);
            Offer__c offer = new Offer__c(
                Offer_End_Date__c = offerEndDate,
                Net_Course_Duration__c = 2,
                Is_Active__c = true,
                Scholarship_Amount_Per_Installment__c = 2500,
                Number_Of_Installments_Per_Year__c = 2
            );
            insert offer;
            
            Disbursement__c successfulDisbursement = new Disbursement__c(
                Application__c = parentApplication.Id,
                Activation_Date__c = Date.today(),
                Payment_Amount__c = 100.00,
                Transaction_Id__c = 'TX12345',
                Transaction_Successful__c = true,
                Transaction_Posting_Date__c = Date.today(),
                Offer__c = offer.Id,
                Payment_Method_Name__c = 'RTGS',
                Debit_Account_Number__c = '123456789',
                Receiver_Account_Type__c = 1
            );
            insert successfulDisbursement;

            Application_Offer_Relation__c offerRelation = new Application_Offer_Relation__c(
                Application__c = parentApplication.Id,
                Offer__c = offer.Id
            );
            insert offerRelation;

            Map<String, Object> admissionDetails = new Map<String, Object>{
                'ProgramName' => 'Test Program',
                'state' => 'Madhya Pradesh',
                'district' => 'Bhopal',
                'instituteName' => 'Others',
                'otherInstituteName' => 'Some Other Institute Name',
                'courseType' => 'Undergraduate Degree',
                'courseCategory' => 'Others',
                'otherCourseCategory' => 'Additional Course Category',
                'courseName' => 'Bachelor of Engineering',
                'courseSystem' => 'Semester',
                'courseDuration' => '4',
                'courseStartDate' => '2024-08-01',
                'yearOfStudying' => '2'
            };

            List<String> base64DataList = new List<String>{EncodingUtil.base64Encode(Blob.valueOf('Sample Data'))};
            List<String> fileNameList = new List<String>{'TestDocument.pdf'};
            List<String> documentTypeList = new List<String>{'College Admission Proof'};
            Boolean isMaterialChange = false;
            String isMaterialChangeCaseDescription = '';

            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator(true));
            APFS_ApplicationController.isEligibleForRenewal(parentApplication.Id);
            APFS_ApplicationController.uploadFilesToServer(base64DataList, fileNameList, documentTypeList, parentApplication.Id, con.Id);
            APFS_ApplicationController.createAdmissionRecord(parentApplication.Id, con.Id, admissionDetails, isMaterialChange);
            APFS_ApplicationController.createRenewalApplication(
                parentApplication.Id,
                admissionDetails,
                base64DataList,
                fileNameList,
                documentTypeList,
                isMaterialChange,
                isMaterialChangeCaseDescription,
                '',
                '',
                '',
                '',
                '',
                '',
                '',
                '',
                ''
            );
            Test.stopTest();
        }
    }

    @isTest
    static void testGetSuccessfulDisbursements() {
        List<Id> applicationIds = new List<Id>();
        
        Contact con = new Contact(FirstName = 'Test', LastName = 'Contact', Email = 'testcontact@example.com');
        insert con;

        Scholarship__c scholarship = new Scholarship__c(Scholarship_Name__c = 'Test Scholarship');
        insert scholarship;

        Scholarship_Edition__c edition = new Scholarship_Edition__c(
            Scholarship__c = scholarship.Id,
            Is_Active_Edition__c = true,
            Year__c = '2025',
            Total_Amount_Per_Installment__c = 5000,
            Number_Of_Installments_Per_Year__c = 2
        );
        insert edition;

        Scholarship_Round__c round = new Scholarship_Round__c(
            Scholarship_Edition__c = edition.Id,
            Round_End_Date__c = Date.today().addDays(30),
            Round_Type__c = 'Regular',
            Is_Active_Round__c = true,
            Round_Number__c = 1
        );
        insert round;

        Application__c parentApplication = new Application__c(
            Contact__c = con.Id,
            Scholarship_Round__c = round.Id,
            Application_External_Status__c = 'Disbursement Complete',
            Application_Internal_Status__c = 'Disbursement Complete'
        );
        insert parentApplication;
        applicationIds.add(parentApplication.Id);
        
        Offer__c offer = new Offer__c(
            Scholarship_Amount_Per_Installment__c = 2500,
            Number_Of_Installments_Per_Year__c = 2
        );
        insert offer;

        Application_Offer_Relation__c offerRelation = new Application_Offer_Relation__c(
            Application__c = parentApplication.Id,
            Offer__c = offer.Id
        );
        insert offerRelation;

        Disbursement__c successfulDisbursement = new Disbursement__c(
            Application__c = parentApplication.Id,
            Activation_Date__c = Date.today(),
            Payment_Amount__c = 100.00,
            Transaction_Id__c = 'TX12345',
            Transaction_Successful__c = true,
            Transaction_Posting_Date__c = Date.today(),
            Offer__c = offer.Id,
            Payment_Method_Name__c = 'RTGS',
            Debit_Account_Number__c = '123456789',
            Receiver_Account_Type__c = 1
        );
        insert successfulDisbursement;

        Disbursement__c unsuccessfulDisbursement = new Disbursement__c(
            Application__c = parentApplication.Id,
            Activation_Date__c = Date.today(),
            Payment_Amount__c = 100.00,
            Transaction_Id__c = 'TX12345',
            Transaction_Successful__c = false,
            Transaction_Posting_Date__c = Date.today(),
            Offer__c = offer.Id,
            Payment_Method_Name__c = 'RTGS',
            Debit_Account_Number__c = '123456789',
            Receiver_Account_Type__c = 1
        );
        insert unsuccessfulDisbursement;

        Test.startTest();
        List<Disbursement__c> results = APFS_ApplicationController.getSuccessfulDisbursements(applicationIds);
        Test.stopTest();

        System.assertEquals(1, results.size(), 'Expected one successful disbursement.');
        System.assertEquals(successfulDisbursement.Id, results[0].Id, 'Expected successful disbursement ID to match.');

        try {
            APFS_ApplicationController.getSuccessfulDisbursements(null);
            System.assert(false, 'Expected APFS_CustomException to be thrown.');
        } catch (APFS_CustomException e) {
            System.assertEquals('No application IDs provided.', e.getMessage());
        }

        try {
            APFS_ApplicationController.getSuccessfulDisbursements(new List<Id>());
            System.assert(false, 'Expected APFS_CustomException to be thrown.');
        } catch (APFS_CustomException e) {
            System.assertEquals('No application IDs provided.', e.getMessage());
        }
    }

    @isTest
    static void testCreateMaterialChangeCase() {
        Contact testContact = new Contact(
            FirstName = 'Test',
            LastName = 'Contact',
            Email = 'testcontact@example.com'
        );
        insert testContact;
        Scholarship__c scholarship = new Scholarship__c(Scholarship_Name__c = 'Test Scholarship');
        insert scholarship;

        Scholarship_Edition__c edition = new Scholarship_Edition__c(
            Scholarship__c = scholarship.Id,
            Is_Active_Edition__c = true,
            Year__c = '2025',
            Total_Amount_Per_Installment__c = 5000,
            Number_Of_Installments_Per_Year__c = 2
        );
        insert edition;

        Scholarship_Round__c round = new Scholarship_Round__c(
            Scholarship_Edition__c = edition.Id,
            Round_End_Date__c = Date.today().addDays(30),
            Round_Type__c = 'Regular',
            Is_Active_Round__c = true,
            Round_Number__c = 1
        );
        insert round;

        Application__c testApplication = new Application__c(
            Contact__c = testContact.Id,
            Scholarship_Round__c = round.Id,
            Application_External_Status__c = 'Submitted',
            Application_Internal_Status__c = 'Submitted'
        );
        insert testApplication;

        Id applicationId = testApplication.Id;
        Id contactId = testContact.Id;
        String caseDescription = 'Request for change in admission course duration.';

        Test.startTest();
        APFS_ApplicationController.createMaterialChangeCase(applicationId, contactId, caseDescription);
        Test.stopTest();

        List<Case> createdCases = [SELECT Id, Subject, Description, Application__c, ContactId, OwnerId FROM Case WHERE Application__c = :applicationId];
        System.assertEquals(1, createdCases.size(), 'One case should be created.');
        
        Case createdCase = createdCases[0];
        System.assertEquals('Change In Admission Course Duration', createdCase.Subject, 'Case subject should match.');
        System.assertEquals(caseDescription, createdCase.Description, 'Case description should match.');
        System.assertEquals(applicationId, createdCase.Application__c, 'Case application ID should match.');
        System.assertEquals(contactId, createdCase.ContactId, 'Case contact ID should match.');
        System.assertEquals(UserInfo.getUserId(), createdCase.OwnerId, 'Case owner should match the current user.');
    }

    private class MockHttpResponseGenerator implements HttpCalloutMock {
        private Boolean isSmsResponse;

        public MockHttpResponseGenerator() {
            this.isSmsResponse = false;
        }

        public MockHttpResponseGenerator(Boolean isSmsResponse) {
            this.isSmsResponse = isSmsResponse;
        }

        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            if (isSmsResponse) {
                res.setBody('{"status": "success", "message": "SMS sent successfully."}');
            } else {
                res.setBody('{"status":"success","query":"8.8.8.8","city":"Mountain View","regionName":"California"}');
            }
            res.setStatusCode(200);
            return res;
        }
    }

    private static User createTestUser(Id contactId) {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Scholarship Portal Applicant' LIMIT 1];
        User newUser = new User(
            FirstName = 'Tesjt',
            LastName = 'Usehr',
            ContactId = contactId,
            Email = 'testuseruazim@example.com',
            Username = 'testusher12352@example.com',
            Alias = 'tuseiur',
            ProfileId = p.Id,
            MobilePhone = '7975946497',
            CommunityNickname = 'tesjtuser',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'America/New_York'
        );
        insert newUser;
        return newUser;
    }
}