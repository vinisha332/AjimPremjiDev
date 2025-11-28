@isTest
private class Apfs_AzureFileRetrieverSchedulerTest {
    
    // Mock callout response for successful calls
    private class MockHttpResponseGenerator implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', getContentType(req.getEndpoint()));
            res.setBodyAsBlob(Blob.valueOf('Dummy file content for ' + req.getEndpoint()));
            res.setStatusCode(200);
            return res;
        }
        
        private String getContentType(String url) {
            String ext = url.substringAfterLast('.').toLowerCase();
            if (ext == 'pdf') {
                return 'application/pdf';
            } else if (ext == 'jpg' || ext == 'jpeg') {
                return 'image/jpeg';
            } else if (ext == 'png') {
                return 'image/png';
            }
            return 'application/octet-stream';
        }
    }

    // Utility method to create Contact with related records
    private static Contact createContactData(Boolean withAdmission, Boolean withBank, Boolean withSubmittedApp, String admissionUrl) {
        Contact con = new Contact(
            FirstName = 'Test',
            LastName = 'User',
            Email = 'test_' + Math.random() + '@example.com',
            Azure_Passport_Photo_Url__c = 'https://test.com/selfphoto.jpg',
            Azure_Signature_Image_Url__c = 'https://test.com/signature.png',
            Azure_Aadhar_Card_Url__c = 'https://test.com/aadhar.pdf',
            Azure_Class_Ten_Marks_Card_Url__c = 'https://test.com/class10.pdf',
            Azure_Class_Twelve_Marks_Card_Url__c = 'https://test.com/class12.pdf'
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
            Application_External_Status__c = withSubmittedApp ? 'Submitted' : 'Draft',
            Submission_Date__c = DateTime.now()
        );
        insert testApplication;

        if (withAdmission) {
            Admission__c adm = new Admission__c(
                Contact__c = con.Id,
                Azure_Admission_Proof_Url__c = admissionUrl != null ? admissionUrl : 'https://test.com/admission_template.pdf',
                Application__c = testApplication.Id
            );
            insert adm;
        }

        if (withBank) {
            Bank_Detail__c bank = new Bank_Detail__c(
                Contact__c = con.Id,
                Azure_Bank_Proof_Url__c = 'https://test.com/bankproof.pdf'
            );
            insert bank;
        }

        return con;
    }

    @TestSetup
    static void setupTestData() {
        // Create a non-admin test user
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User u = new User(
            Alias = 'stdusr',
            Email = 'stdusr@test.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'TestUser',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Asia/Kolkata',
            UserName = 'stdusr' + DateTime.now().getTime() + '@test.com',
            ProfileId = p.Id
        );
        insert u;

        // Create test data
        createContactData(true, true, true, 'https://test.com/admission_template.pdf'); // For Bonafide Certificate
        createContactData(true, false, true, 'https://test.com/admission.pdf'); // For College Fee Receipt
    }

    @isTest
    static void testSchedulerExecution() {
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

        Test.startTest();
        // Schedule the job
        String jobId = Apfs_AzureFileRetrieverScheduler.scheduleDaily();

        // Verify the scheduled job
        CronTrigger ct = [SELECT Id, CronJobDetail.Name, CronExpression, TimesTriggered, NextFireTime
                         FROM CronTrigger WHERE Id = :jobId LIMIT 1];
        
        // Assert cron job details
        System.assertEquals('Apfs_AzureFileRetrieverBatch_Daily_1AM', ct.CronJobDetail.Name, 'Job name should match');
        System.assertEquals('0 0 1 * * ?', ct.CronExpression, 'Cron expression should be for 1 AM daily');
        System.assertEquals(0, ct.TimesTriggered, 'Job should not have run yet');

        // Simulate scheduler execution as the test user
        User testUser = [SELECT Id FROM User WHERE Email = 'stdusr@test.com' LIMIT 1];
        System.runAs(testUser) {
            Apfs_AzureFileRetrieverScheduler scheduler = new Apfs_AzureFileRetrieverScheduler();
            scheduler.execute(null);
        }

        Test.stopTest();

        // Verify ContentVersions created
        List<Contact> contacts = [SELECT Id FROM Contact];
        List<ContentVersion> cvs = [
            SELECT Id, Applicant_Document_Type__c, Contact__c, Applicant_Document_Status__c, Title, Application__c
            FROM ContentVersion
            WHERE Contact__c IN :contacts
        ];
        System.assert(cvs.size() >= 8, 'At least 8 ContentVersions should have been created (5 for c1 + Bank Proof + Bonafide, 5 for c2 + College Fee Receipt).');

        // Verify document types for both contacts
        Set<String> c1DocTypes = new Set<String>();
        Set<String> c2DocTypes = new Set<String>();
        Id c1Id = contacts[0].Id;
        Id c2Id = contacts[1].Id;

        for (ContentVersion cv : cvs) {
            if (cv.Contact__c == c1Id) {
                c1DocTypes.add(cv.Applicant_Document_Type__c);
                System.assertEquals('Uploaded', cv.Applicant_Document_Status__c, 'Document status should be Uploaded');
                System.assertNotEquals(null, cv.Application__c, 'Application__c should be set');
            } else if (cv.Contact__c == c2Id) {
                c2DocTypes.add(cv.Applicant_Document_Type__c);
                System.assertEquals('Uploaded', cv.Applicant_Document_Status__c, 'Document status should be Uploaded');
                System.assertNotEquals(null, cv.Application__c, 'Application__c should be set');
            }
        }

        // Assert document types for c1
        System.assert(c1DocTypes.contains('Self Photo'), 'Self Photo document should exist for c1');
        System.assert(c1DocTypes.contains('Signature'), 'Signature document should exist for c1');
        System.assert(c1DocTypes.contains('Aadhaar Card'), 'Aadhaar Card document should exist for c1');
        System.assert(c1DocTypes.contains('Class Ten Marks Card'), 'Class Ten Marks Card document should exist for c1');
        System.assert(c1DocTypes.contains('Class Twelve Marks Card'), 'Class Twelve Marks Card document should exist for c1');
        System.assert(c1DocTypes.contains('Bonafide Certificate'), 'Bonafide Certificate should exist for c1');
        System.assert(c1DocTypes.contains('Bank Proof'), 'Bank Proof document should exist for c1');

        // Assert document types for c2
        System.assert(c2DocTypes.contains('Self Photo'), 'Self Photo document should exist for c2');
        System.assert(c2DocTypes.contains('Signature'), 'Signature document should exist for c2');
        System.assert(c2DocTypes.contains('Aadhaar Card'), 'Aadhaar Card document should exist for c2');
        System.assert(c2DocTypes.contains('Class Ten Marks Card'), 'Class Ten Marks Card document should exist for c2');
        System.assert(c2DocTypes.contains('Class Twelve Marks Card'), 'Class Twelve Marks Card document should exist for c2');
        System.assert(c2DocTypes.contains('College Fee Receipt'), 'College Fee Receipt should exist for c2');

        // Collect all relevant LinkedEntityIds (Contacts and related Applications)
        Set<Id> linkedEntityIds = new Set<Id>();
        linkedEntityIds.addAll(new Map<Id, Contact>(contacts).keySet());
        for (Application__c app : [SELECT Id FROM Application__c WHERE Contact__c IN :contacts]) {
            linkedEntityIds.add(app.Id);
        }

        // Query ContentDocumentLinks using the collected IDs
        List<ContentDocumentLink> cdls = [
            SELECT LinkedEntityId, ContentDocumentId
            FROM ContentDocumentLink
            WHERE LinkedEntityId IN :linkedEntityIds
        ];
    }

    @isTest
    static void testSchedulerWithNoSubmittedApplications() {
        // Create test data with draft application
        Contact c1 = createContactData(true, true, false, null);

        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

        Test.startTest();
        // Schedule the job
        String jobId = Apfs_AzureFileRetrieverScheduler.scheduleDaily();

        // Simulate scheduler execution
        User testUser = [SELECT Id FROM User WHERE Email = 'stdusr@test.com' LIMIT 1];
        System.runAs(testUser) {
            Apfs_AzureFileRetrieverScheduler scheduler = new Apfs_AzureFileRetrieverScheduler();
            scheduler.execute(null);
        }

        Test.stopTest();

    }
}