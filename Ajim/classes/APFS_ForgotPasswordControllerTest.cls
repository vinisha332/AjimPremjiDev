@isTest
public class APFS_ForgotPasswordControllerTest {

    @isTest
    static void testResetPassword() {
        Profile testProfile = [SELECT Id FROM Profile WHERE Name = 'Scholarship Portal Applicant' LIMIT 1];
        Account acc = new Account(Name = 'Test Account');
        insert acc;

        Contact testContact = new Contact(
            FirstName = 'John',
            LastName = 'Doe',
            MobilePhone = '1234567890',
            AccountId = acc.Id
        );
        insert testContact;
        
        String uniqueUsername = 'testusers_' + System.currentTimeMillis() + '@example.com';

        User testUser = new User(
            FirstName = 'Tesjt1',
            LastName = 'Usehr1',
            Username = uniqueUsername,
            Email = 'testuser231@example.com',
            Alias = 'tuser',
            ProfileId = testProfile.Id,
            ContactId = testContact.Id,
            UserRoleId = null,
            TimeZoneSidKey = 'America/New_York',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            CommunityNickname = 'testuser',
            IsActive = true
        );
        insert testUser;

        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        Test.startTest();
        APFS_ForgotPasswordController.UserDetails result = APFS_ForgotPasswordController.resetPassword(uniqueUsername);
        Test.stopTest();

        System.assertNotEquals(null, result, 'UserDetails should not be null');
        System.assertEquals(testUser.Id, result.userId, 'User ID should match');
        System.assertEquals(testContact.MobilePhone, result.mobilePhone, 'Mobile phone should match');
    }

    @isTest
    static void testChangePassword() {
        Profile testProfile = [SELECT Id FROM Profile WHERE Name = 'Scholarship Portal Applicant' LIMIT 1];
        Account acc = new Account(Name = 'Test Account');
        insert acc;

        Contact testContact = new Contact(
            FirstName = 'John',
            LastName = 'Wick',
            MobilePhone = '1234567890',
            AccountId = acc.Id
        );
        insert testContact;
        
    // Generate a unique username using timestamp
    String uniqueUsername = 'testuser_' + System.currentTimeMillis() + '@example.com';

        User testUser = new User(
            FirstName = 'Tesjt22',
            LastName = 'Usehr22',
            Username = uniqueUsername,
            Email = 'testuser22@example.com',
            Alias = 'tuser22',
            ContactId = testContact.Id,
            ProfileId = testProfile.Id,
            UserRoleId = null,
            TimeZoneSidKey = 'America/New_York',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            CommunityNickname = 'testuser2',
            IsActive = true
        );
        insert testUser;

        String newPassword = 'NewPass123!';
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        Test.startTest();
        APFS_ForgotPasswordController.changePassword(testUser.Id, newPassword);
        Test.stopTest();
    }

    @isTest
    static void testResetPasswordWithInvalidUser() {
        Test.startTest();
        try {
            APFS_ForgotPasswordController.resetPassword('nonexistentuserabcd@example.com');
            System.assert(false, 'Exception should have been thrown');
        } catch (APFS_CustomException e) {
            System.assert(e.getMessage().contains('User does not exist.'), 'Exception message should match');
        }
        Test.stopTest();
    }

    @isTest
    static void testChangePasswordWithInvalidPassword() {
        Profile testProfile = [SELECT Id FROM Profile WHERE Name = 'Scholarship Portal Applicant' LIMIT 1];
        Account acc = new Account(Name = 'Test Account');
        insert acc;

        Contact testContact = new Contact(
            FirstName = 'John',
            LastName = 'Doe',
            MobilePhone = '1234567890',
            AccountId = acc.Id
        );
        insert testContact;

        User testUser = new User(
            FirstName = 'Tesjt11',
            LastName = 'Usehr11',
            Username = 'testuser23718@example.com',
            Email = 'testuser231@example.com',
            Alias = 'tuser1',
            ProfileId = testProfile.Id,
            ContactId = testContact.Id,
            UserRoleId = null,
            TimeZoneSidKey = 'America/New_York',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            CommunityNickname = 'testuser',
            IsActive = true
        );
        insert testUser;

        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        Test.startTest();
        try {
            APFS_ForgotPasswordController.changePassword(testUser.Id, 'newPass');
            System.assert(false, 'Exception should have been thrown');
        } catch (APFS_CustomException e) {
            System.debug('Caught exception: ' + e.getMessage());
        }
        Test.stopTest();
    }

    // ✅ TEST for sendOtpByAadhaar
    @isTest
    static void testSendOtpByAadhaar() {
        Account acc = new Account(Name = 'Test Account');
        insert acc;

        Contact contact = new Contact(
            FirstName = 'Aadhaar',
            LastName = 'Test',
            MobilePhone = '9876543210',
            AccountId = acc.Id,
            Aadhaar_Number__c = '123412341234'
        );
        insert contact;

        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        Test.startTest();
        APFS_ForgotPasswordController.UserDetails result = APFS_ForgotPasswordController.sendOtpByAadhaar('123412341234');
        Test.stopTest();

        System.assertNotEquals(null, result);
        System.assertEquals(contact.Id, result.userId);
        System.assertEquals(contact.MobilePhone, result.mobilePhone);
    }

    // ✅ TEST for generateUsernameAndSendSmsByAadhaar
    @isTest
    static void testGenerateUsernameAndSendSmsByAadhaar() {
        Profile testProfile = [SELECT Id FROM Profile WHERE Name = 'Scholarship Portal Applicant' LIMIT 1];
        Account acc = new Account(Name = 'Test Account');
        insert acc;

        Contact contact = new Contact(
            FirstName = 'Username',
            LastName = 'Send',
            MobilePhone = '9999999999',
            AccountId = acc.Id,
            Aadhaar_Number__c = '987698769876'
        );
        insert contact;

        User user = new User(
            FirstName = 'SMS',
            LastName = 'User',
            Username = 'aadhaaruser@applicant.com',
            Email = 'aadhaaruser@applicant.com',
            Alias = 'aaduser',
            ProfileId = testProfile.Id,
            ContactId = contact.Id,
            TimeZoneSidKey = 'America/New_York',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            CommunityNickname = 'aaduser',
            IsActive = true
        );
        insert user;

        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        Test.startTest();
        String response = APFS_ForgotPasswordController.generateUsernameAndSendSmsByAadhaar('987698769876');
        Test.stopTest();

        System.assertEquals('You will receive your username via SMS.', response);
    }

    // ✅ MOCK class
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