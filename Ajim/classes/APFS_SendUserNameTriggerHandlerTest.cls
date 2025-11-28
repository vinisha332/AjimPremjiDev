@isTest
public class APFS_SendUserNameTriggerHandlerTest {
    
    @testSetup
    static void setupTestData() {
        // Create necessary Profiles
        Profile sstProfile = [SELECT Id FROM Profile WHERE Name = 'SST Profile' LIMIT 1];
        Profile spmoProfile = [SELECT Id FROM Profile WHERE Name = 'SPMO Profile' LIMIT 1];
        Profile applicantProfile = [SELECT Id FROM Profile WHERE Name = 'Scholarship Portal Applicant' LIMIT 1];

 		// Create Permission Sets only if they don't exist
        if ([SELECT COUNT() FROM PermissionSet WHERE Name = 'PS_Case_Object_SST_Profile'] == 0) {
            PermissionSet sstPermissionSet = new PermissionSet(Name = 'PS_Case_Object_SST_Profile');
            insert sstPermissionSet;
        }

        if ([SELECT COUNT() FROM PermissionSet WHERE Name = 'PS_Case_Object_SPMO_Profile'] == 0) {
            PermissionSet spmoPermissionSet = new PermissionSet(Name = 'PS_Case_Object_SPMO_Profile');
            insert spmoPermissionSet;
        }

        // Create SST Users Group if it doesn't exist
        if ([SELECT COUNT() FROM Group WHERE Name = 'SST Users Group'] == 0) {
            Group sstGroup = new Group(Name = 'SST Users Group', Type = 'Regular');
            insert sstGroup;
        }
    }
    
    @isTest
    static void testHandleAfterInsert() {
         Account acc = new Account(Name = 'Test Account');
        insert acc;

        // Create a test contact
        Contact testContact = new Contact(
            FirstName = 'John',
            LastName = 'Doe',
            Email = 'johndoe@example.com',
            MobilePhone = '9053456784',
            AccountId = acc.Id
        );
        insert testContact;
        User testUser = new User(
            FirstName = 'Test',
            LastName = 'User',
            Email = 'test.user232@example.com',
            Username = 'test.user232@example.com',
            ContactId = testContact.Id,
            Alias = 'tuser',
            CommunityNickname = 'testuser',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            MobilePhone = '7975946497',
            LanguageLocaleKey = 'en_US',
            ProfileId = [SELECT Id FROM Profile WHERE Name = 'Scholarship Portal Applicant' LIMIT 1].Id,
            IsActive = true
        );

        // Set mock for SMS sending
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());
        
        Test.startTest();
        insert testUser;
        Test.stopTest();

        // Assert that the user was created successfully
        User insertedUser = [SELECT Id, FirstName, LastName FROM User WHERE Id = :testUser.Id];
        System.assertNotEquals(null, insertedUser, 'User should be inserted');
    }

    @isTest
    static void testHandleAfterUpdate() {
        // Create a user with an initial profile
        User testUser = new User(
            FirstName = 'Initial',
            LastName = 'User',
            Email = 'initial.user@example.com',
            Username = 'initial.user@example.com',
            Alias = 'iuser',
            CommunityNickname = 'initialuser',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            MobilePhone = '7975946497',
            LanguageLocaleKey = 'en_US',
            ProfileId = [SELECT Id FROM Profile WHERE Name = 'SST Profile' LIMIT 1].Id,
            IsActive = true
        );
        insert testUser;

        // Update user to a different profile
        testUser.ProfileId = [SELECT Id FROM Profile WHERE Name = 'SPMO Profile' LIMIT 1].Id;

        Test.startTest();
        update testUser;
        Test.stopTest();

        // Verify the profile has been updated
        User updatedUser = [SELECT Id, ProfileId FROM User WHERE Id = :testUser.Id];
        System.assertEquals('SPMO Profile', [SELECT Name FROM Profile WHERE Id = :updatedUser.ProfileId].Name, 'User profile should be updated.');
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