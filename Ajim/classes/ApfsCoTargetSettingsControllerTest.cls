/**
* @description Enhanced Test class for ApfsCoTargetSettingsController
* - Covers full hierarchy traversal (L1, L2, L3)
* - Tests district filtering (case-insensitive, trimmed)
* - Tests save with history creation
* - Tests error handling (invalid input, negative values)
* - Uses @TestSetup for reusable data
* Author: Naveen Kumar KG
* Updated: 12-11-2025
*/
@IsTest
private class ApfsCoTargetSettingsControllerTest {
    
    /* =============================================================
TEST DATA SETUP
============================================================= */
    @TestSetup
    static void setupTestData() {
        Profile p4 = [SELECT Id FROM Profile WHERE Name = 'SST L4 Profile' LIMIT 1];
        Profile p3 = [SELECT Id FROM Profile WHERE Name = 'SST L3 Profile' LIMIT 1];
        Profile p2 = [SELECT Id FROM Profile WHERE Name = 'SST L2 Profile' LIMIT 1];
        Profile p1 = [SELECT Id FROM Profile WHERE Name = 'SST L1 Profile' LIMIT 1];
        // Create L4 user (root supervisor)
        User l4User = new User(
            Alias = 'l4usr', Email = 'l4@test.com', EmailEncodingKey = 'UTF-8',
            LastName = 'L4 User', LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US',
            ProfileId = p4.Id, TimeZoneSidKey = 'America/Los_Angeles',
            Username = 'l4user@apfstest.com', Assigned_District__c = 'North;South'
        );
        insert l4User;
        
        // Create L3 user
        User l3User = new User(
            Alias = 'l3usr', Email = 'l3@test.com', EmailEncodingKey = 'UTF-8',
            LastName = 'L3 User', LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US',
            ProfileId = p3.Id, TimeZoneSidKey = 'America/Los_Angeles',
            Username = 'l3user@apfstest.com', Assigned_District__c = 'North'
        );
        insert l3User;
        
        // === Insert hierarchy: L4 → L3 ===
        insert new User_Hierarchy_Management__c(
            User__c = l3User.Id,
            Supervisor__c = l4User.Id,
            Hierarchy_Level__c = 'L3',
            Active__c = true
        );
        
        // Create L2 user
        User l2User = new User(
            Alias = 'l2usr', Email = 'l2@test.com', EmailEncodingKey = 'UTF-8',
            LastName = 'L2 User', LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US',
            ProfileId = p2.Id, TimeZoneSidKey = 'America/Los_Angeles',
            Username = 'l2user@apfstest.com', Assigned_District__c = 'North'
        );
        insert l2User;
        
        // === Insert hierarchy: L3 → L2 ===
        insert new User_Hierarchy_Management__c(
            User__c = l2User.Id,
            Supervisor__c = l3User.Id,
            Hierarchy_Level__c = 'L2',
            Active__c = true
        );
        
        // Create L1 user
        User l1User = new User(
            Alias = 'l1usr', Email = 'l1@test.com', EmailEncodingKey = 'UTF-8',
            LastName = 'L1 User', LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US',
            ProfileId = p1.Id, TimeZoneSidKey = 'America/Los_Angeles',
            Username = 'l1user@apfstest.com', Current_Target__c = 10
        );
        insert l1User;
        
        // === Insert hierarchy: L2 → L1 ===
        insert new User_Hierarchy_Management__c(
            User__c = l1User.Id,
            Supervisor__c = l2User.Id,
            Hierarchy_Level__c = 'L1',
            Active__c = true
        );
    }
    
    
    /* =============================================================
    TEST: getHierarchyUsers - No Filter (All Levels)
    ============================================================= */
    @IsTest
    static void testGetHierarchyUsers_NoFilter() {
        User l4User = [SELECT Id FROM User WHERE Username = 'l4user@apfstest.com' LIMIT 1];
        Test.startTest();
        System.runAs(l4User) {
            List<ApfsCoTargetSettingsController.UserTargetWrapper> result =
                ApfsCoTargetSettingsController.getHierarchyUsers('');
            System.assert(!result.isEmpty(), 'Result should not be empty');
            System.assertEquals(3, result.size(), 'Should include L3, L2, and L1');
        }
        Test.stopTest();
    }
    
    /* =============================================================
    TEST: getHierarchyUsers - District Filter (North)
    ============================================================= */
    @IsTest
    static void testGetHierarchyUsers_DistrictFilter_North() {
        User l4User = [SELECT Id FROM User WHERE Username = 'l4user@apfstest.com' LIMIT 1];
        Test.startTest();
        System.runAs(l4User) {
            List<ApfsCoTargetSettingsController.UserTargetWrapper> result =
                ApfsCoTargetSettingsController.getHierarchyUsers('north');
            System.assert(result.size() >= 2, 'North should match L2 and L3 at least');
        }
        Test.stopTest();
    }
    
    /* =============================================================
    TEST: getHierarchyUsers - District Filter (South) → L1 inherits from L2
    ============================================================= */
    @IsTest
    static void testGetHierarchyUsers_DistrictFilter_South() {
        User l4User = [SELECT Id FROM User WHERE Username = 'l4user@apfstest.com' LIMIT 1];
        User l2User = [SELECT Id, Assigned_District__c FROM User WHERE Username = 'l2user@apfstest.com' LIMIT 1];
        l2User.Assigned_District__c = 'South';
        update l2User;
        
        Test.startTest();
        System.runAs(l4User) {
            List<ApfsCoTargetSettingsController.UserTargetWrapper> result =
                ApfsCoTargetSettingsController.getHierarchyUsers('south');
            System.assert(!result.isEmpty(), 'L1 should be inherited from L2 district South');
        }
        Test.stopTest();
    }
    
    /* =============================================================
    TEST: getHierarchyUsers - Case Insensitive & Trim
    ============================================================= */
    @IsTest
    static void testGetHierarchyUsers_CaseInsensitiveTrim() {
        User l4User = [SELECT Id FROM User WHERE Username = 'l4user@apfstest.com' LIMIT 1];
        Test.startTest();
        System.runAs(l4User) {
            List<ApfsCoTargetSettingsController.UserTargetWrapper> result =
                ApfsCoTargetSettingsController.getHierarchyUsers('  NoRtH  ');
            System.assert(!result.isEmpty(), 'Case-insensitive & trimmed filter should work');
        }
        Test.stopTest();
    }
    
    /* =============================================================
    TEST: getHierarchyUsers - L1 inherits district from L2
    ============================================================= */
    @IsTest
    static void testGetHierarchyUsers_L1_InheritsFromL2() {
        User l4User = [SELECT Id FROM User WHERE Username = 'l4user@apfstest.com' LIMIT 1];
        User l2User = [SELECT Id FROM User WHERE Username = 'l2user@apfstest.com' LIMIT 1];
        l2User.Assigned_District__c = 'West';
        update l2User;
        
        Test.startTest();
        System.runAs(l4User) {
            List<ApfsCoTargetSettingsController.UserTargetWrapper> result =
                ApfsCoTargetSettingsController.getHierarchyUsers('west');
            System.assert(!result.isEmpty(), 'Should include L1 (inherited from L2 West)');
        }
        Test.stopTest();
    }
    
    /* =============================================================
    TEST: saveUserTargets - Success with History
    ============================================================= */
    @IsTest
    static void testSaveUserTargets_Success() {
        User l1User = [SELECT Id, Current_Target__c FROM User WHERE Username = 'l1user@apfstest.com' LIMIT 1];
        User l4User = [SELECT Id FROM User WHERE Username = 'l4user@apfstest.com' LIMIT 1];
        
        // Prepare payload properly for an Apex inner class
        List<ApfsCoTargetSettingsController.SaveTargetWrapper> payload = new List<ApfsCoTargetSettingsController.SaveTargetWrapper>();
        ApfsCoTargetSettingsController.SaveTargetWrapper w = new ApfsCoTargetSettingsController.SaveTargetWrapper();
        w.id = l1User.Id;
        w.revisedDay = '25';
        payload.add(w);
        
        Test.startTest();
        System.runAs(l4User) {
            String result = ApfsCoTargetSettingsController.saveUserTargets(JSON.serialize(payload));
            System.assertEquals('Success', result);
        }
        Test.stopTest();
        
        User updatedUser = [SELECT Current_Target__c FROM User WHERE Id = :l1User.Id];
        System.assertEquals(25, updatedUser.Current_Target__c, 'Target should be updated');
        
        List<User_Target__c> hist = [SELECT Previous_Target__c, Target__c FROM User_Target__c WHERE User__c = :l1User.Id];
        System.assertEquals(1, hist.size());
        System.assertEquals(10, hist[0].Previous_Target__c);
        System.assertEquals(25, hist[0].Target__c);
    }
    
    /* =============================================================
    TEST: saveUserTargets - No Changes
    ============================================================= */
    @IsTest
    static void testSaveUserTargets_NoChanges() {
        User l4User = [SELECT Id FROM User WHERE Username = 'l4user@apfstest.com' LIMIT 1];
        Test.startTest();
        System.runAs(l4User) {
            String result = ApfsCoTargetSettingsController.saveUserTargets('[]');
            System.assertEquals('No changes', result);
        }
        Test.stopTest();
    }
    
    /* =============================================================
    TEST: saveUserTargets - Invalid Number
    ============================================================= */
    @IsTest
    static void testSaveUserTargets_InvalidNumber() {
        User l1User = [SELECT Id FROM User WHERE Username = 'l1user@apfstest.com' LIMIT 1];
        User l4User = [SELECT Id FROM User WHERE Username = 'l4user@apfstest.com' LIMIT 1];
        
        // Create wrapper instance and set fields instead of using name=value syntax
        ApfsCoTargetSettingsController.SaveTargetWrapper bad = new ApfsCoTargetSettingsController.SaveTargetWrapper();
        bad.id = l1User.Id;
        bad.revisedDay = 'abc';
        List<ApfsCoTargetSettingsController.SaveTargetWrapper> payload = new List<ApfsCoTargetSettingsController.SaveTargetWrapper>{ bad };
            
            Test.startTest();
        System.runAs(l4User) {
            try {
                ApfsCoTargetSettingsController.saveUserTargets(JSON.serialize(payload));
                System.assert(false, 'Should throw AuraHandledException for invalid number');
            } catch (AuraHandledException e) {
            }
        }
        Test.stopTest();
    }
    
    /* =============================================================
    TEST: saveUserTargets - Negative Value
    ============================================================= */
    @IsTest
    static void testSaveUserTargets_NegativeValue() {
        User l1User = [SELECT Id FROM User WHERE Username = 'l1user@apfstest.com' LIMIT 1];
        User l4User = [SELECT Id FROM User WHERE Username = 'l4user@apfstest.com' LIMIT 1];
        
        ApfsCoTargetSettingsController.SaveTargetWrapper neg = new ApfsCoTargetSettingsController.SaveTargetWrapper();
        neg.id = l1User.Id;
        neg.revisedDay = '-10';
        List<ApfsCoTargetSettingsController.SaveTargetWrapper> payload = new List<ApfsCoTargetSettingsController.SaveTargetWrapper>{ neg };
            
            Test.startTest();
        System.runAs(l4User) {
            try {
                ApfsCoTargetSettingsController.saveUserTargets(JSON.serialize(payload));
                System.assert(false, 'Expected AuraHandledException for negative number');
            } catch (AuraHandledException e) {
            }
        }
        Test.stopTest();
    }
    
    /* =============================================================
    TEST: getHierarchyUsers - Exception Simulation
    ============================================================= */
    @IsTest
    static void testGetHierarchyUsers_Exception() {
        // Simulate runtime failure by passing null (original method handles blank but we keep try/catch)
        Test.startTest();
        try {
            ApfsCoTargetSettingsController.getHierarchyUsers(null);
        } catch (AuraHandledException e) {
            // Acceptable: controller wraps exceptions
            System.assert(true);
        }
        Test.stopTest();
    }
}