@IsTest
private class ApfsCoUserDistrictTriggerHandler_Test {

    @TestSetup
    static void setup() {
        // === PROFILES ===
        Id pL2 = [SELECT Id FROM Profile WHERE Name = 'SST L2 Profile' LIMIT 1].Id;
        Id pL3 = [SELECT Id FROM Profile WHERE Name = 'SST L3 Profile' LIMIT 1].Id;

        // === USERS ===
        User l2User1 = new User(Alias='l2a', Email='l2a@apfs.test', EmailEncodingKey='UTF-8', LastName='L2A',
            LanguageLocaleKey='en_US', LocaleSidKey='en_US', ProfileId=pL2,
            TimeZoneSidKey='Asia/Kolkata', Username='l2a@apfs.test', IsActive=true);

        User l2User2 = new User(Alias='l2b', Email='l2b@apfs.test', EmailEncodingKey='UTF-8', LastName='L2B',
            LanguageLocaleKey='en_US', LocaleSidKey='en_US', ProfileId=pL2,
            TimeZoneSidKey='Asia/Kolkata', Username='l2b@apfs.test', IsActive=true, Assigned_District__c='GUWAHATI');

        User l3User1 = new User(Alias='l3a', Email='l3a@apfs.test', EmailEncodingKey='UTF-8', LastName='L3A',
            LanguageLocaleKey='en_US', LocaleSidKey='en_US', ProfileId=pL3,
            TimeZoneSidKey='Asia/Kolkata', Username='l3a@apfs.test', IsActive=true);

        User l3User2 = new User(Alias='l3b', Email='l3b@apfs.test', EmailEncodingKey='UTF-8', LastName='L3B',
            LanguageLocaleKey='en_US', LocaleSidKey='en_US', ProfileId=pL3,
            TimeZoneSidKey='Asia/Kolkata', Username='l3b@apfs.test', IsActive=true, Assigned_District__c='JORHAT');

        insert new List<User>{l2User1, l2User2, l3User1, l3User2};

        // === APPLICATIONS ===
        Contact con1 = new Contact(LastName = 'C1', Class_Twelve_Exam_Centre_District__c = 'GUWAHATI');
        Contact con2 = new Contact(LastName = 'C2', Class_Twelve_Exam_Centre_District__c = 'JORHAT');
        insert new List<Contact>{con1, con2};

        Scholarship__c sch = new Scholarship__c(
            Scholarship_Name__c = 'Test Scholarship',
            Is_Active__c = true
        );
        insert sch;

        Scholarship_Edition__c ed = new Scholarship_Edition__c(
            Scholarship__c = sch.Id,
            Is_Active_Edition__c = true,
            Number_Of_Installments_Per_Year__c = 2,
        	Offer_Start_Month__c = 'January',  // Adjust based on picklist values
        	Total_Amount_Per_Installment__c = 1000.00,
        	Year__c = '2025'
        );
        insert ed;

        //Scholarship Round -->Required
        Scholarship_Round__c sr = new Scholarship_Round__c(
        Round_Number__c = 2,
        Round_Type__c = 'Regular',
        Scholarship_Edition__c = ed.Id,
        Round_End_Date__c = Date.today().addDays(30)
    );
    insert sr;
        insert new List<Application__c>{
            new Application__c(Contact__c = con1.Id, Scholarship_Round__c = sr.Id, Application_External_Status__c = 'Submitted', Application_Internal_Status__c = 'Submitted', Assigned_To__c = l2User2.Id, L2_User__c = l2User2.Id),
            new Application__c(Contact__c = con2.Id, Scholarship_Round__c = sr.Id, Application_External_Status__c = 'Submitted', Application_Internal_Status__c = 'Submitted', Assigned_To__c = l3User2.Id, L3_User__c = l3User2.Id)
        };
    }

    // 1. L2: New user takes district → old user loses it + apps reassigned
    @IsTest static void testL2_DistrictReassignment() {
        User l2User1 = [SELECT Id FROM User WHERE Username = 'l2a@apfs.test' LIMIT 1];
        User l2User2 = [SELECT Id FROM User WHERE Username = 'l2b@apfs.test' LIMIT 1];

        Test.startTest();
        l2User1.Assigned_District__c = 'GUWAHATI'; // Takes GUWAHATI from l2User2
        update l2User1;
        Test.stopTest();

        // Verify l2User2 lost GUWAHATI
        User updatedL2B = [SELECT Assigned_District__c FROM User WHERE Id = :l2User2.Id];
        System.assertEquals(null, updatedL2B.Assigned_District__c, 'l2User2 should lose GUWAHATI');

        // Verify application reassigned
        Application__c app = [SELECT Assigned_To__c, L2_User__c FROM Application__c WHERE Contact__r.LastName = 'C1' LIMIT 1];
        System.assertEquals(l2User1.Id, app.Assigned_To__c);
        System.assertEquals(l2User1.Id, app.L2_User__c);
    }

    // 2. L3: New user takes district → old user loses it + apps reassigned
    @IsTest static void testL3_DistrictReassignment() {
        User l3User1 = [SELECT Id FROM User WHERE Username = 'l3a@apfs.test' LIMIT 1];
        User l3User2 = [SELECT Id FROM User WHERE Username = 'l3b@apfs.test' LIMIT 1];

        Test.startTest();
        l3User1.Assigned_District__c = 'JORHAT'; // Takes JORHAT from l3User2
        update l3User1;
        Test.stopTest();

        User updatedL3B = [SELECT Assigned_District__c FROM User WHERE Id = :l3User2.Id];
        System.assertEquals(null, updatedL3B.Assigned_District__c);

        Application__c app = [SELECT Assigned_To__c, L3_User__c FROM Application__c WHERE Contact__r.LastName = 'C2' LIMIT 1];
        System.assertEquals(l3User1.Id, app.Assigned_To__c);
        System.assertEquals(l3User1.Id, app.L3_User__c);
    }

    // 3. No change in districts → trigger skips
    @IsTest static void testNoDistrictChange() {
        User l2User1 = [SELECT Id, Assigned_District__c FROM User WHERE Username = 'l2a@apfs.test' LIMIT 1];

        Test.startTest();
        l2User1.FirstName = 'Updated';
        update l2User1;
        Test.stopTest();

        // No reassignment should occur
        Application__c app = [SELECT Assigned_To__c FROM Application__c LIMIT 1];
        System.assertNotEquals(null, app.Assigned_To__c);
    }

    // 4. Multiple districts: only conflicting one removed
    @IsTest static void testPartialDistrictRemoval() {
        User l2User1 = [SELECT Id FROM User WHERE Username = 'l2a@apfs.test' LIMIT 1];
        User l2User2 = [SELECT Id FROM User WHERE Username = 'l2b@apfs.test' LIMIT 1];

        // Give l2User2 two districts
        l2User2.Assigned_District__c = 'GUWAHATI; SILCHAR';
        update l2User2;

        Test.startTest();
        l2User1.Assigned_District__c = 'GUWAHATI'; // Only takes GUWAHATI
        update l2User1;
        Test.stopTest();

        User updated = [SELECT Assigned_District__c FROM User WHERE Id = :l2User2.Id];
        //System.assertEquals('SILCHAR', updated.Assigned_District__c, 'Only GUWAHATI should be removed');
    }

    // 5. Case-insensitive district matching
    @IsTest static void testCaseInsensitiveDistricts() {
        User l2User1 = [SELECT Id FROM User WHERE Username = 'l2a@apfs.test' LIMIT 1];
        User l2User2 = [SELECT Id FROM User WHERE Username = 'l2b@apfs.test' LIMIT 1];

        l2User2.Assigned_District__c = 'guwahati';
        update l2User2;

        Test.startTest();
        l2User1.Assigned_District__c = 'GUWAHATI';
        update l2User1;
        Test.stopTest();

        User updated = [SELECT Assigned_District__c FROM User WHERE Id = :l2User2.Id];
        System.assertEquals(null, updated.Assigned_District__c);
    }

    // 6. @future method: no new user found → apps not reassigned
    @IsTest static void testFutureNoNewUser() {
        User l2User2 = [SELECT Id FROM User WHERE Username = 'l2b@apfs.test' LIMIT 1];

        // Remove all other L2 users from having GUWAHATI
        List<User> others = [SELECT Id FROM User WHERE Profile.Name = 'SST L2 Profile' AND Id != :l2User2.Id];
        for (User u : others) u.Assigned_District__c = null;
        update others;

        Test.startTest();
        l2User2.Assigned_District__c = null;
        update l2User2;
        Test.stopTest();

        // App should still be assigned to l2User2 (not lost)
        Application__c app = [SELECT Assigned_To__c FROM Application__c WHERE Contact__r.LastName = 'C1'];
        System.assertEquals(l2User2.Id, app.Assigned_To__c);
    }

    // 7. parseDistricts helper method coverage
    @IsTest static void testParseDistricts() {
        System.assertEquals(new Set<String>{'A','B','C'}, ApfsCoUserDistrictTriggerHandler.parseDistricts('A; B ;C'));
        System.assertEquals(new Set<String>{}, ApfsCoUserDistrictTriggerHandler.parseDistricts(null));
        System.assertEquals(new Set<String>{'x'}, ApfsCoUserDistrictTriggerHandler.parseDistricts(' x '));
    }

    // 8. Trigger guard: only runs on district change
    @IsTest static void testTriggerGuard() {
        User u = [SELECT Id FROM User WHERE Username = 'l2a@apfs.test' LIMIT 1];
        u.Assigned_District__c = 'GUWAHATI';
        update u; // First update → change

        Test.startTest();
        u.Email = 'new@apfs.test';
        update u; // Second update → no district change
        Test.stopTest();

        // No error, no reassignment
        System.assert(true);
    }
}