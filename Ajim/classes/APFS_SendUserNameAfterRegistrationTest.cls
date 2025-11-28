@isTest
public class APFS_SendUserNameAfterRegistrationTest {

    @testSetup
    static void setupTestData() {
        // Create necessary data once for the tests
        Profile p1 = [SELECT Id FROM Profile WHERE Name = 'Scholarship Portal Applicant' LIMIT 1];
        System.assertNotEquals(null, p1, 'Profile "Scholarship Portal Applicant" not found');
    }

    @isTest
    static void testUserInsert() {
        // Create an Account
        Account acc = new Account(Name = 'Test Account');
        insert acc;

        // Create a Contact
        Contact testContact = new Contact(
            FirstName = 'Jane',
            LastName = 'Doe',
            Email = 'janedoe@example.com',
            MobilePhone = '9053456784',
            AccountId = acc.Id
        );
        insert testContact;

        // Fetch the Profile
        Profile p1 = [SELECT Id FROM Profile WHERE Name = 'Scholarship Portal Applicant' LIMIT 1];

        // Create and insert a User
        User testUser = new User(
            FirstName = 'Test',
            LastName = 'User',
            ContactId = testContact.Id,
            Email = 'test.user@example.com',
            Username = 'test123.user@example.com',
            Alias = 'tuser',
            CommunityNickname = 'testuser',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            MobilePhone = '7975946497',
            LanguageLocaleKey = 'en_US',
            ProfileId = p1.Id
        );

        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        
        Test.startTest();
        insert testUser; // Insert the User
        Test.stopTest();
    }

    @isTest
    static void testUserProfileUpdate() {
        // Fetch profiles for testing
        Profile p1 = [SELECT Id FROM Profile WHERE Name = 'SST Profile' LIMIT 1];
        Profile p2 = [SELECT Id FROM Profile WHERE Name = 'SPMO Profile' LIMIT 1]; // Another profile for update test
    
        // Create and insert a User
        User testUser = new User(
            FirstName = 'Test',
            LastName = 'User',
            Email = 'test.user@example.com',
            Username = 'test123.user@example.com',
            Alias = 'tuser',
            CommunityNickname = 'testuser',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            MobilePhone = '7975946497',
            LanguageLocaleKey = 'en_US',
            ProfileId = p1.Id
        );
    
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        
        Test.startTest();
        insert testUser; // Insert the User
    
        // Now update the User's profile
        testUser.ProfileId = p2.Id;
        update testUser; // Update the User's profile
        Test.stopTest();
    
        // Verify the profile has been updated
        User updatedUser = [SELECT Id, ProfileId FROM User WHERE Id = :testUser.Id LIMIT 1];
        System.assertEquals(p2.Id, updatedUser.ProfileId, 'User profile should be updated.');
    }

@isTest
static void testExceptionHandlingOnInsert() {
    // Fetch a valid profile for the test user
    Profile testProfile = [SELECT Id FROM Profile WHERE Name = 'SST Profile' LIMIT 1];

    Test.startTest();
    try {
        // Create a user with required fields but force an error by providing invalid data or omitting other mandatory fields
        // For example, omitting the required LastName field
        User invalidUser = new User(
            FirstName = 'Invalid',
            // LastName is intentionally missing to trigger an exception
            Email = 'invaliduser@applicant.com',
            Username = 'invaliduser@applicant.com',
            Alias = 'invuser',
            ProfileId = testProfile.Id,
            TimeZoneSidKey = 'America/New_York',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );

        // This insert should fail because LastName is missing, and it will throw an exception
        insert invalidUser;
        
        System.assert(false, 'An exception should have been thrown due to missing LastName.');
    } catch (DmlException e) {
        // Confirm the exception is caught and ensure it's a missing required field error
        System.assert(e.getMessage().contains('Required fields are missing'), 'Expected required field missing error.');
    } catch (Exception e) {
        // Handle your custom exception as well, in case your trigger is wrapping it
        System.assertEquals('Required fields are missing', e.getMessage());
    }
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