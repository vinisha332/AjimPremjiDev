@IsTest
private class APFS_CoHierarchyController_Test {
    
    // Utility method to create a User safely (Alias <= 8 chars)
    private static User createUser(String aliasSuffix, String profileName) {
        Profile p = [SELECT Id FROM Profile WHERE Name = :profileName LIMIT 1];
        
        // Ensure alias length <= 8
        String aliasStr = ('t' + aliasSuffix).substring(0, Math.min(8, ('t' + aliasSuffix).length()));

        User u = new User(
            FirstName = 'Test',
            LastName = 'User' + aliasSuffix,
            Email = 'testuser' + aliasSuffix + '@test.com',
            Username = 'testuser' + aliasSuffix + '@test.com.' + System.currentTimeMillis(),
            Alias = aliasStr,
            CommunityNickname = 'nick' + aliasSuffix,
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = p.Id
        );
        insert u;
        return u;
    }

    @IsTest
    static void testGetFullHierarchy_withUserId() {
        // Step 1: Create Users
        User rootUser = createUser('Root', 'Standard User');
        User childUser1 = createUser('C1', 'Standard User');
        User childUser2 = createUser('C2', 'Standard User');
        User grandChildUser = createUser('GC', 'Standard User');
        
        // Step 2: Create Hierarchy Data
        insert new List<User_Hierarchy_Management__c>{
            new User_Hierarchy_Management__c(
                User__c = rootUser.Id,
                Supervisor__c = null,
                Hierarchy_Level__c = 'L1'
            ),
            new User_Hierarchy_Management__c(
                User__c = childUser1.Id,
                Supervisor__c = rootUser.Id,
                Hierarchy_Level__c = 'L2'
            ),
            new User_Hierarchy_Management__c(
                User__c = childUser2.Id,
                Supervisor__c = rootUser.Id,
                Hierarchy_Level__c = 'L2'
            ),
            new User_Hierarchy_Management__c(
                User__c = grandChildUser.Id,
                Supervisor__c = childUser1.Id,
                Hierarchy_Level__c = 'L3'
            )
        };

        // Step 3: Test Method with userId parameter
        Test.startTest();
        List<Map<String, Object>> hierarchy = APFS_CoHierarchyController.getFullHierarchy(rootUser.Id);
        Test.stopTest();

        System.assertNotEquals(0, hierarchy.size(), 'Hierarchy should not be empty');
        System.assertEquals(rootUser.Id, (Id)hierarchy[0].get('User__c'), 'Root user should be first');
        System.assert(hierarchy.size() > 1, 'There should be subordinates in hierarchy');
    }
    
    @IsTest
    static void testGetFullHierarchy_withoutUserId() {
        // Create and run as a test user
        User testUser = createUser('NoPar', 'Standard User'); // shortened alias suffix
        
        insert new User_Hierarchy_Management__c(
            User__c = testUser.Id,
            Supervisor__c = null,
            Hierarchy_Level__c = 'L1'
        );

        System.runAs(testUser) {
            Test.startTest();
            List<Map<String, Object>> result = APFS_CoHierarchyController.getFullHierarchy(null);
            Test.stopTest();
            
            System.assert(!result.isEmpty(), 'Result should not be empty when called without userId');
            System.assertEquals(testUser.Id, (Id)result[0].get('User__c'), 'First record should be the current user');
        }
    }
}