@isTest
private class ApfsCoChangePasswordcontrollerTest {

    @isTest
    static void testChangePasswordSuccess() {
        // Arrange: Create test user and setup test data
        profile p= [SELECT Id FROM Profile WHERE Name = 'Scholarship Portal Applicant' LIMIT 1]; 
        Account acc = new account(
            Name='testPortal'
         );
           insert acc;
         Contact Con = new Contact(
            FirstName = 'Tese3t',
            LastName = 'Contaect',
            Email = 'testcontact@example.com',
            MobilePhone	= '9053456784',
            AccountId = acc.Id
        );
        
        insert Con;
        
        User testUser = new User(
            FirstName = 'Test',
            LastName = 'User1',
            Alias = 'test1',
            Email = 'testuser@example.com',
            ContactId = Con.Id,
            EmailEncodingKey = 'UTF-8',
            CommunityNickname = 'tesjtuser',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = p.Id,
            MobilePhone = '7975946497',
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'testuser23@example.com'
        );
        insert testUser;

        // Assume we have an old password, which we need to use for this example
        String oldPassword = 'OldPassword123!';
        String newPassword = 'NewPassword123!';
        String verifyNewPassword = 'NewPassword123!';

        // Set up the context for the test, typically in a real environment you would use the user’s context
        System.runAs(testUser) {
            // Act & Assert
            Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
            Test.startTest();
            String result = ApfsCoChangePasswordcontroller.changePassword(newPassword, verifyNewPassword, oldPassword);
            Test.stopTest();

            // Verify result
            System.assertEquals('Success', result, 'The password change should be successful');
        }
    }
    // Mock class to simulate the HTTP callout response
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


/**
@isTest
public class ApfsCoChangePasswordcontrollerTest {
    
    @testSetup
    static void setupTestData() {
        // Create a user for testing
         profile p= [SELECT Id FROM Profile WHERE Name = 'Scholarship Portal Applicant' LIMIT 1]; 
        Account acc = new account(
            Name='testPortal'
         );
           insert acc;
         Contact Con = new Contact(
            FirstName = 'Tese3t',
            LastName = 'Contaect',
            Email = 'testcontact@example.com',
            MobilePhone	= '9053456784',
            AccountId = acc.Id
        );
        
        insert Con;
        
        User testUser = new User(
            FirstName = 'Test',
            LastName = 'User1',
            Alias = 'test1',
            Email = 'testuser@example.com',
            ContactId = Con.Id,
            EmailEncodingKey = 'UTF-8',
            CommunityNickname = 'tesjtuser',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = p.Id,
            MobilePhone = '7975946497',
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'testuser23@example.com'
        );
        insert testUser;

        // Optionally, we can set the context user for testing purposes
        System.runAs(testUser) {
            // Additional setup if needed
        }
    }

    @isTest
    static void testChangePasswordSuccess() {
        User testUser = [select Id From User WHERE Username='testuser23@example.com'];
        System.runAs(testUser){
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        Test.startTest();
        // Since we cannot actually change the password, we'll assume success and focus on the return value.
        String result = ApfsCoChangePasswordcontroller.changePassword('newPass123!', 'newPass123!', 'oldPass123!');
        Test.stopTest();
        
        System.assertEquals('Success', result);
    }
    }

    @isTest
    static void testChangePasswordInvalidOldPassword() {
        Test.startTest();
        try {
            String result = ApfsCoChangePasswordcontroller.changePassword('newPass123!', 'newPass123!', 'wrongOldPass!');
        } catch (AuraHandledException e) {
            System.assertEquals('Your old password is incorrect.', e.getMessage());
        }
        Test.stopTest();
    }

    @isTest
    static void testChangePasswordReuseOldPassword() {
        Test.startTest();
        try {
            String result = ApfsCoChangePasswordcontroller.changePassword('oldPass123!', 'oldPass123!', 'oldPass123!');
        } catch (AuraHandledException e) {
            System.assertEquals('You cannot reuse this password as new password.', e.getMessage());
        }
        Test.stopTest();
    }

    @isTest
    static void testChangePasswordGeneralError() {
        Test.startTest();
        try {
            String result = ApfsCoChangePasswordcontroller.changePassword('newPass123!', 'newPass123!', 'invalidOldPass!');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage().contains('An error occurred while changing the password: '));
        }
        Test.stopTest();
    }
      // Mock class to simulate the HTTP callout response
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
**/