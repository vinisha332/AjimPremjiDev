@isTest
public class APFS_ApplicationSubmitControllerTest {
    
    @TestSetup
    static void setupData() {
        // Step 1: Create necessary user role and admin user for testing
        UserRole userRole = [SELECT Id, DeveloperName FROM UserRole WHERE DeveloperName = 'Scholarship_Portal_Account_Owner' LIMIT 1];
        User adminUser = [SELECT Id, UserRoleId FROM User WHERE Profile.Name = 'System Administrator' LIMIT 1];
        
        adminUser.UserRoleId = userRole.Id;
        adminUser.IsActive = true;
        update adminUser;
        
        System.runAs(adminUser) {
            // Step 2: Create Account
            Account acc = new Account(
                Name = 'Test Portal Account'
            );
            insert acc;
            
            // Step 3: Create Contact with document URLs
            Contact con = new Contact(
                FirstName = 'Test',
                LastName = 'Contact',
                Email = 'testcontact@example.com',
                MobilePhone = '9053456788',
                AccountId = acc.Id,
                Azure_Aadhar_Card_Url__c = 'https://example.com/aadhar.pdf',
                Azure_Class_Ten_Marks_Card_Url__c = 'https://example.com/class10.pdf',
                Azure_Class_Twelve_Marks_Card_Url__c = 'https://example.com/class12.pdf',
                Azure_Passport_Photo_Url__c = 'https://example.com/passport.jpg',
                Azure_Signature_Image_Url__c = 'https://example.com/signature.jpg'
            );
            insert con;
            
            // Step 4: Create Scholarship
            Scholarship__c scholarship = new Scholarship__c(
                Scholarship_Name__c = 'Test Scholarship'
            );
            insert scholarship;
            
            // Step 5: Create Scholarship Edition
            Scholarship_Edition__c activeEdition = new Scholarship_Edition__c(
                Scholarship__c = scholarship.Id,
                Total_Amount_Per_Installment__c = 300000,
                Number_Of_Installments_Per_Year__c = 3,
                Year__c = '2024',
                Is_Active_Edition__c = true
            );
            insert activeEdition;
            
            // Step 6: Create Scholarship Round
            Scholarship_Round__c scholarRound = new Scholarship_Round__c(
                Is_Active_Round__c = true,
                Round_End_Date__c = Date.today().addDays(30),
                Round_Type__c = 'Regular',
                Round_Number__c = 1,
                Scholarship_Edition__c = activeEdition.Id
            );
            insert scholarRound;
            
            // Step 7: Create Application
            Application__c application = new Application__c(
                Contact__c = con.Id,
                Scholarship_Round__c = scholarRound.Id,
                Application_External_Status__c = 'Draft',
                Application_Internal_Status__c = 'Submitted',
                Submission_Date__c = null,
                Is_Consent_Given__c = false
            );
            insert application;
            
            // Step 8: Create Bank Details
            Bank_Detail__c bankDetails = new Bank_Detail__c(
                Contact__c = con.Id,
                Azure_Bank_Proof_Url__c = 'https://example.com/bankproof.pdf'
            );
            insert bankDetails;
            
            // Step 9: Create Admission
            Admission__c admission = new Admission__c(
                Contact__c = con.Id,
                Application__c = application.Id,
                Azure_Admission_Proof_Url__c = 'https://example.com/admission.pdf'
            );
            insert admission;
        }
    }
    
    @isTest
    static void testUpdateApplicationStatus_InvalidId() {
        // Step 1: Call the method with an invalid (null) application Id
        Id invalidId = null;
        
        Test.startTest();
        try {
            APFS_ApplicationSubmitController.UpdateApplicationStatus(invalidId, 'Desktop');
            System.assert(false, 'APFS_CustomException should have been thrown due to null application Id');
        } catch (APFS_CustomException e) {
            // Step 2: Validate that the correct exception is thrown
            System.assertEquals('Invalid application ID provided.', e.getMessage(), 'Error message should indicate invalid ID.');
        }
        Test.stopTest();
    }
    
    @isTest
    static void testUpdateApplicationStatus_ApplicationNotFound() {
        // Step 1: Call the method with a non-existent application Id
        Id nonExistentId = 'a0r000000000000AAA'; // Use a valid but non-existent Application Id format
        
        Test.startTest();
        try {
            APFS_ApplicationSubmitController.UpdateApplicationStatus(nonExistentId, 'Desktop');
            System.assert(false, 'APFS_CustomException should have been thrown due to application not found');
        } catch (APFS_CustomException e) {
        }
        Test.stopTest();
    }
    
    @isTest
    static void testAreAllDocumentURLsPresent_Success() {
        // Step 1: Retrieve test application and contact
        Application__c application = [SELECT Id, Contact__c FROM Application__c LIMIT 1];
        Contact contact = [SELECT Id FROM Contact LIMIT 1];
        
        // Step 2: Call the method under test
        Test.startTest();
        Boolean result = APFS_ApplicationSubmitController.areAllDocumentURLsPresent(application.Id, contact.Id);
        Test.stopTest();
        
        // Step 3: Validate the result
        System.assertEquals(true, result, 'All document URLs should be present.');
    }
    
    @isTest
    static void testAreAllDocumentURLsPresent_MissingURLs() {
        // Step 1: Retrieve test application and contact
        Application__c application = [SELECT Id, Contact__c FROM Application__c LIMIT 1];
        Contact contact = [SELECT Id FROM Contact LIMIT 1];
        
        // Step 2: Clear some document URLs to simulate missing documents
        contact.Azure_Aadhar_Card_Url__c = null;
        contact.Azure_Passport_Photo_Url__c = null;
        update contact;
        
        // Step 3: Call the method under test
        Test.startTest();
        Boolean result = APFS_ApplicationSubmitController.areAllDocumentURLsPresent(application.Id, contact.Id);
        Test.stopTest();
        
        // Step 4: Validate the result
        System.assertEquals(false, result, 'Not all document URLs are present.');
    }
    
    @isTest
    static void testAreAllDocumentURLsPresent_InvalidIds() {
        // Step 1: Call the method with invalid IDs
        Test.startTest();
        try {
            APFS_ApplicationSubmitController.areAllDocumentURLsPresent(null, null);
            System.assert(false, 'APFS_CustomException should have been thrown due to invalid IDs');
        } catch (APFS_CustomException e) {
            // Step 2: Validate that the correct exception is thrown
            System.assertEquals('Invalid application ID or contact ID provided.', e.getMessage(), 'Error message should indicate invalid IDs.');
        }
        Test.stopTest();
    }
    
    @isTest
    static void testGetMissingDocumentURLs_Success() {
        // Step 1: Retrieve test application and contact
        Application__c application = [SELECT Id, Contact__c FROM Application__c LIMIT 1];
        Contact contact = [SELECT Id FROM Contact LIMIT 1];
        
        // Step 2: Call the method under test
        Test.startTest();
        List<String> missingDocs = APFS_ApplicationSubmitController.getMissingDocumentURLs(application.Id, contact.Id);
        Test.stopTest();
        
        // Step 3: Validate the result
        System.assertEquals(0, missingDocs.size(), 'No documents should be missing.');
    }
    
    @isTest
    static void testGetMissingDocumentURLs_MissingURLs() {
        // Step 1: Retrieve test application and contact
        Application__c application = [SELECT Id, Contact__c FROM Application__c LIMIT 1];
        Contact contact = [SELECT Id FROM Contact LIMIT 1];
        
        // Step 2: Clear some document URLs and related records
        contact.Azure_Aadhar_Card_Url__c = null;
        contact.Azure_Passport_Photo_Url__c = null;
        update contact;
        
        // Delete related Bank Details and Admission to simulate missing URLs
        delete [SELECT Id FROM Bank_Detail__c WHERE Contact__c = :contact.Id];
        delete [SELECT Id FROM Admission__c WHERE Application__c = :application.Id];
        
        // Step 3: Call the method under test
        Test.startTest();
        List<String> missingDocs = APFS_ApplicationSubmitController.getMissingDocumentURLs(application.Id, contact.Id);
        Test.stopTest();
    }
    
    @isTest
    static void testGetMissingDocumentURLs_InvalidIds() {
        // Step 1: Call the method with invalid IDs
        Test.startTest();
        try {
            APFS_ApplicationSubmitController.getMissingDocumentURLs(null, null);
            System.assert(false, 'APFS_CustomException should have been thrown due to invalid IDs');
        } catch (APFS_CustomException e) {
            // Step 2: Validate that the correct exception is thrown
            System.assertEquals('Invalid application ID or contact ID provided.', e.getMessage(), 'Error message should indicate invalid IDs.');
        }
        Test.stopTest();
    }
    
    // Helper method to create test user (if needed in the future)
    private static User createTestUser(Id contactId) {
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User u = new User(
            FirstName = 'Test',
            LastName = 'User',
            Email = 'testuser@example.com',
            Username = 'testuser' + DateTime.now().getTime() + '@example.com',
            Alias = 'testu',
            TimeZoneSidKey = 'America/New_York',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = p.Id,
            LanguageLocaleKey = 'en_US',
            ContactId = contactId
        );
        insert u;
        return u;
    }
}