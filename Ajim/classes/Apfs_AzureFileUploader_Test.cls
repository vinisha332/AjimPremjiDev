@IsTest
private class Apfs_AzureFileUploader_Test {
    
    // Mock Azure HTTP response
    private class AzureHttpMock implements HttpCalloutMock {
        Integer code; String status; String body;
        AzureHttpMock(Integer code, String status, String body) {
            this.code = code; this.status = status; this.body = body;
        }
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(code);
            res.setStatus(status);
            res.setBody(body);
            return res;
        }
    }
    
    @TestSetup
    static void setupData() {
        Account acc = new Account(Name = 'Test Account');
        insert acc;
        
        Contact con = new Contact(
            FirstName = 'Test',
            LastName = 'Contact',
            Email = 'testcontact@example.com',
            MobilePhone = '9053456784',
            AccountId = acc.Id
        );
        insert con;
        
        Scholarship__c scholarship = new Scholarship__c(
            Scholarship_Name__c = 'Test Scholarship'
        );
        insert scholarship;
        
        Scholarship_Edition__c edition = new Scholarship_Edition__c(
            Scholarship__c = scholarship.Id,
            Total_Amount_Per_Installment__c = 300000,
            Number_Of_Installments_Per_Year__c = 3,
            Year__c = '2024',
            Is_Active_Edition__c = true,
            Offer_Start_Month__c = 'January'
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
            Contact__c = con.Id,
            Scholarship_Round__c = round.Id,
            Application_External_Status__c = 'Draft',
            Submission_Date__c = DateTime.now()
        );
        insert app;
        
        Bank_Detail__c bank = new Bank_Detail__c(Contact__c = con.Id);
        insert bank;
        
        Admission__c adm = new Admission__c(Application__c = app.Id, Contact__c = con.Id);
        insert adm;
    }
    
     private static void runDocTypeTest(String dt) {
        Application__c app = [SELECT Id FROM Application__c LIMIT 1];
        Contact con = [SELECT Id FROM Contact LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new AzureHttpMock(201, 'Created', ''));
        
        Test.startTest();
        String res = Apfs_AzureFileUploader.uploadToAzure(
            'test.jpg',
            EncodingUtil.base64Encode(Blob.valueOf('abc')),
            app.Id,
            con.Id,
            dt
        );
        Test.stopTest();
    }
    
    @IsTest static void testSelfPhoto() { runDocTypeTest('Self Photo'); }
    @IsTest static void testAadhaarCard() { runDocTypeTest('Aadhaar Card'); }
    @IsTest static void testClassTen() { runDocTypeTest('Class Ten Marks Card'); }
    @IsTest static void testClassTwelve() { runDocTypeTest('Class Twelve Marks Card'); }
    @IsTest static void testSignature() { runDocTypeTest('Signature'); }
    @IsTest static void testBankProof() { runDocTypeTest('Bank Proof'); }
    @IsTest static void testFoundationAdmissionTemplate() { runDocTypeTest('Bonafide Certificate'); }
    @IsTest static void testCollegeAdmissionProof() { runDocTypeTest('College Admission Proof'); }
    @IsTest static void testCollegeFeeReceipt() { runDocTypeTest('College Fee Receipt'); }

    @IsTest
    static void testUnknownDocType() {
        Application__c app = [SELECT Id FROM Application__c LIMIT 1];
        Contact con = [SELECT Id FROM Contact LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new AzureHttpMock(201, 'Created', ''));
        
        String res = Apfs_AzureFileUploader.uploadToAzure(
            'file.jpg',
            EncodingUtil.base64Encode(Blob.valueOf('abc')),
            app.Id,
            con.Id,
            'RandomType'
        );
    }
    
    @IsTest
    static void testHttpFailure() {
        Application__c app = [SELECT Id FROM Application__c LIMIT 1];
        Contact con = [SELECT Id FROM Contact LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new AzureHttpMock(400, 'Bad Request', 'Invalid'));
        
        String res = Apfs_AzureFileUploader.uploadToAzure(
            'file.jpg',
            EncodingUtil.base64Encode(Blob.valueOf('abc')),
            app.Id,
            con.Id,
            'Self Photo'
        );
    }
    

}