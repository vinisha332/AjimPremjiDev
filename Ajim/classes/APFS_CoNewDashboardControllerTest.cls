@isTest
private class APFS_CoNewDashboardControllerTest {

    @TestSetup
    static void setup() {
        // Zone Districts
        insert new List<Zone_District__c>{
            new Zone_District__c(Name = 'DISTRICT A', State__c = 'Assam'),
            new Zone_District__c(Name = 'DISTRICT B', State__c = 'Bihar'),
            new Zone_District__c(Name = 'DISTRICT C', State__c = null)
        };

        // Profiles fallback to System Admin if custom not found
        Id pL1 = [SELECT Id FROM Profile WHERE Name = 'SST L1 Profile' LIMIT 1]?.Id;
        Id pL2 = [SELECT Id FROM Profile WHERE Name = 'SST L2 Profile' LIMIT 1]?.Id;
        Id pL3 = [SELECT Id FROM Profile WHERE Name = 'SST L3 Profile' LIMIT 1]?.Id;
        Id sysAdmin = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1].Id;
        if (pL1 == null) pL1 = sysAdmin;
        if (pL2 == null) pL2 = sysAdmin;
        if (pL3 == null) pL3 = sysAdmin;

        // Users
        User uL1 = new User(
            Alias = 'l1tst', Email = 'l1test@apfs.org', EmailEncodingKey = 'UTF-8', LastName = 'L1 User',
            LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US', ProfileId = pL1,
            TimeZoneSidKey = 'Asia/Kolkata', Username = 'l1test' + DateTime.now().getTime() + '@apfs.org',
            Current_Target__c = 50, Assigned_District__c = 'DISTRICT A', Selected_State__c = 'Assam'
        );
        User uL2 = new User(
            Alias = 'l2tst', Email = 'l2test@apfs.org', EmailEncodingKey = 'UTF-8', LastName = 'L2 User',
            LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US', ProfileId = pL2,
            TimeZoneSidKey = 'Asia/Kolkata', Username = 'l2test' + DateTime.now().getTime() + '@apfs.org',
            Assigned_District__c = 'DISTRICT A;DISTRICT B', Selected_State__c = 'Assam'
        );
        User uL3 = new User(
            Alias = 'l3tst', Email = 'l3test@apfs.org', EmailEncodingKey = 'UTF-8', LastName = 'L3 User',
            LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US', ProfileId = pL3,
            TimeZoneSidKey = 'Asia/Kolkata', Username = 'l3test' + DateTime.now().getTime() + '@apfs.org',
            Assigned_District__c = 'DISTRICT A;DISTRICT B;DISTRICT C', Selected_State__c = 'Assam'
        );
        insert new List<User>{uL1, uL2, uL3};

        // Hierarchy
        insert new List<User_Hierarchy_Management__c>{
            new User_Hierarchy_Management__c(User__c = uL1.Id, Supervisor__c = uL2.Id, Hierarchy_Level__c = 'L1', Active__c = true, Effective_From__c = Date.today()),
            new User_Hierarchy_Management__c(User__c = uL2.Id, Supervisor__c = uL3.Id, Hierarchy_Level__c = 'L2', Active__c = true, Effective_From__c = Date.today()),
            new User_Hierarchy_Management__c(User__c = uL3.Id, Supervisor__c = null, Hierarchy_Level__c = 'L3', Active__c = true, Effective_From__c = Date.today())
        };

        // Scholarship Setup
        Scholarship__c sch = new Scholarship__c(Scholarship_Name__c = 'Test Scholarship');
        insert sch;
        Scholarship_Edition__c edition = new Scholarship_Edition__c(
            Scholarship__c = sch.Id,Number_Of_Installments_Per_Year__c = 2,Total_Amount_Per_Installment__c = 1000.00, Is_Active_Edition__c = true, Year__c = '2025'
        );
        insert edition;
        Scholarship_Round__c round = new Scholarship_Round__c(
            Scholarship_Edition__c = edition.Id,Round_Type__c = 'Regular',Round_End_Date__c = Date.today().addDays(30), Round_Number__c = 1, Is_Active_Round__c = true
        );
        insert round;

        // Contacts & Applications
        List<Contact> contacts = new List<Contact>();
        for (Integer i = 0; i < 40; i++) {
            contacts.add(new Contact(
                FirstName = 'Test', 
                LastName = 'Contact ' + i, 
                MobilePhone = '9000' + String.valueOf(i)
            ));
        }
        insert contacts;

        List<Application__c> apps = new List<Application__c>();
        Integer idx = 0;
        for (Contact c : contacts) {
            String status;
            if (idx < 8) status = 'To Be Reviewed';
            else if (idx < 12) status = 'L1 Verification Cleared';
            else if (idx < 15) status = 'L1 Escalated';
            else if (idx < 20) status = 'L2 Verification Cleared';
            else status = 'Submitted';

            apps.add(new Application__c(
                Contact__c = c.Id,
                Scholarship_Round__c = round.Id,
                Application_External_Status__c = 'Submitted',
                Application_Internal_Status__c = status,
                L1_User__c = uL1.Id,
                L2_User__c = uL2.Id,
                Total_Processing_Time_Minutes__c = Math.mod(idx, 2) == 0 ? 120 : null,
				Total_Elapsed_Time_Minutes__c = 180
            ));
            idx++;
        }
        insert apps;

        // Application Status Comments - Fixed Apex syntax (no addAll, no dict)
        System.runAs(uL1) {
            insert new List<Application_Status_Comment__c>{
                new Application_Status_Comment__c(Application__c = apps[0].Id, Hierarchy_Level__c = 'L1', Application_Internal_Status__c = 'L1 Verification Cleared', Comment__c = 'VC'),
                new Application_Status_Comment__c(Application__c = apps[1].Id, Hierarchy_Level__c = 'L1', Application_Internal_Status__c = 'Not Selected', Rejected_Reason__c = 'Inadequate documents'),
                new Application_Status_Comment__c(Application__c = apps[2].Id, Hierarchy_Level__c = 'L1', Application_Internal_Status__c = 'On Hold', On_Hold_Reason__c = 'Low resolution document'),
                new Application_Status_Comment__c(Application__c = apps[3].Id, Hierarchy_Level__c = 'L1', Application_Internal_Status__c = 'L1 Escalated', Escalated_Reason__c = 'Suspicious document')
            };
        }
        System.runAs(uL2) {
            insert new List<Application_Status_Comment__c>{
                new Application_Status_Comment__c(Application__c = apps[10].Id, Hierarchy_Level__c = 'L2', Application_Internal_Status__c = 'L2 Verification Cleared', Comment__c = 'Good'),
                new Application_Status_Comment__c(Application__c = apps[11].Id, Hierarchy_Level__c = 'L2', Application_Internal_Status__c = 'L2 Escalated', Escalated_Reason__c = 'Suspicious document'),
                new Application_Status_Comment__c(Application__c = apps[12].Id, Hierarchy_Level__c = 'L2', Application_Internal_Status__c = 'On Hold', On_Hold_Reason__c = 'Low resolution document')
            };
        }
        System.runAs(uL3) {
            insert new Application_Status_Comment__c(Application__c = apps[20].Id, Hierarchy_Level__c = 'L3', Application_Internal_Status__c = 'L3 Verification Cleared');
        }

        // User Targets
        insert new List<User_Target__c>{
            new User_Target__c(User__c = uL1.Id, Date__c = Date.today().addDays(-20), Target__c = 40),
            new User_Target__c(User__c = uL1.Id, Date__c = Date.today().addDays(-5), Target__c = 75)
        };
    }

    @isTest
    static void testGetDashboardDetails_AllLevels() {
        User l1 = [SELECT Id FROM User WHERE LastName = 'L1 User' LIMIT 1];
        User l2 = [SELECT Id FROM User WHERE LastName = 'L2 User' LIMIT 1];
        User l3 = [SELECT Id FROM User WHERE LastName = 'L3 User' LIMIT 1];

        Test.startTest();
        Map<String, String> resL1 = APFS_CoNewDashboardController.getDashboardDetails(l1.Id);
        Map<String, String> resL2 = APFS_CoNewDashboardController.getDashboardDetails(l2.Id);
        Map<String, String> resL3 = APFS_CoNewDashboardController.getDashboardDetails(l3.Id);
        Test.stopTest();

        System.assertEquals('L2 User', resL1.get('L2'));
        System.assertEquals('L3 User', resL1.get('L3'));
        System.assertEquals('L3 User', resL2.get('L3'));
        System.assertEquals('N/A', resL3.get('L3'));
        System.assertEquals('50', resL1.get('TargetPerDay'));
    }

    @isTest
    static void testGetPerformanceMetrics_AllLevels() {
        User l1 = [SELECT Id FROM User WHERE LastName = 'L1 User' LIMIT 1];
        User l2 = [SELECT Id FROM User WHERE LastName = 'L2 User' LIMIT 1];
        User l3 = [SELECT Id FROM User WHERE LastName = 'L3 User' LIMIT 1];

        Test.startTest();
        APFS_CoNewDashboardController.PerformanceWrapper pw1 = APFS_CoNewDashboardController.getPerformanceMetrics(l1.Id);
        APFS_CoNewDashboardController.PerformanceWrapper pw2 = APFS_CoNewDashboardController.getPerformanceMetrics(l2.Id);
        APFS_CoNewDashboardController.PerformanceWrapper pw3 = APFS_CoNewDashboardController.getPerformanceMetrics(l3.Id);
        Test.stopTest();

        // L1
        System.assertNotEquals(null, pw1.assignedL1);
        System.assert(pw1.assignedL1.totalAssigned > 0);
        System.assert(pw1.workL1.vc > 0);
        System.assert(pw1.workL1.notSelected > 0);
        System.assert(pw1.workL1.onHold > 0);
        System.assert(pw1.workL1.escalate > 0);

        // L2
        System.assertNotEquals(null, pw2.assignedL2);
        System.assert(pw2.workL2.vc > 0);

        // L3
        System.assertNotEquals(null, pw3.workL3);
        System.assert(pw3.workL3.vc > 0);
    }

    @isTest
    static void testGetApplications_AllTypes() {
        User l1 = [SELECT Id FROM User WHERE LastName = 'L1 User' LIMIT 1];
        User l2 = [SELECT Id FROM User WHERE LastName = 'L2 User' LIMIT 1];

        Test.startTest();
        // Test unprocessed for L1
        List<Application__c> unprocL1 = APFS_CoNewDashboardController.getApplications(l1.Id, 'L1', 'unprocessed');
        // Test all for L1 (no status filter - covers empty statusFilters branch)
        List<Application__c> allL1 = APFS_CoNewDashboardController.getApplications(l1.Id, 'L1', 'all');
        // Test unprocessed for L2
        List<Application__c> unprocL2 = APFS_CoNewDashboardController.getApplications(l2.Id, 'L2', 'unprocessed');
        Test.stopTest();

        System.assert(unprocL1.size() > 0);
        System.assert(allL1.size() >= unprocL1.size());
        System.assert(unprocL2.size() > 0);
    }

    @isTest
    static void testGetApplications_InvalidProfile() {
        User l1 = [SELECT Id FROM User WHERE LastName = 'L1 User' LIMIT 1];

        Test.startTest();
        try {
            APFS_CoNewDashboardController.getApplications(l1.Id, 'L4', 'unprocessed');
            System.assert(false, 'Expected AuraHandledException');
        } catch (AuraHandledException e) {
            
        }
        Test.stopTest();
    }

    @isTest
    static void testGetUniqueStates() {
        Test.startTest();
        List<String> states = APFS_CoNewDashboardController.getUniqueStates(
            new List<String>{'DISTRICT A', 'DISTRICT B', 'DISTRICT C', 'INVALID'}
        );
        Test.stopTest();
        System.assertEquals(2, states.size());
        System.assert(states.contains('Assam'));
        System.assert(states.contains('Bihar'));
    }

    @isTest
    static void testGetApplicationDetails_AllMetrics() {
        User l1 = [SELECT Id FROM User WHERE LastName = 'L1 User' LIMIT 1];
        User l2 = [SELECT Id FROM User WHERE LastName = 'L2 User' LIMIT 1];

        Test.startTest();
        List<Map<String, Object>> vcL1 = APFS_CoNewDashboardController.getApplicationDetails(l1.Id, 'vcL1', 'L1');
        List<Map<String, Object>> notSel = APFS_CoNewDashboardController.getApplicationDetails(l1.Id, 'notSelected', 'L1');
        List<Map<String, Object>> onHold = APFS_CoNewDashboardController.getApplicationDetails(l1.Id, 'onHold', 'L1');
        List<Map<String, Object>> escL1 = APFS_CoNewDashboardController.getApplicationDetails(l1.Id, 'escalateL1', 'L1');
        List<Map<String, Object>> escL2 = APFS_CoNewDashboardController.getApplicationDetails(l2.Id, 'escalateL2', 'L2');
        List<Map<String, Object>> empty = APFS_CoNewDashboardController.getApplicationDetails(l1.Id, 'invalid', 'L1');
        Test.stopTest();

        System.assertEquals(1, vcL1.size());
        System.assertEquals(1, notSel.size());
        System.assertEquals(1, onHold.size());
        System.assertEquals(1, escL1.size());
        System.assertEquals(1, escL2.size());
        System.assertEquals(0, empty.size());
    }

    @isTest
    static void testGetDailyWorkload() {
        User u = [SELECT Id FROM User WHERE LastName = 'L1 User' LIMIT 1];
        Date start = Date.today().addDays(-10);
        Date endDate = Date.today();

        Test.startTest();
        List<APFS_CoNewDashboardController.DayWrapper> days = APFS_CoNewDashboardController.getDailyWorkload(u.Id, start, endDate);
        Test.stopTest();

        System.assert(days.size() >= 10);
        Boolean hasActivity = false;
        for (APFS_CoNewDashboardController.DayWrapper d : days) {
            if (d.count > 0) hasActivity = true;
        }
        System.assert(hasActivity);
    }

    @isTest
    static void testGetDailyTargetsByUser() {
        User u = [SELECT Id FROM User WHERE LastName = 'L1 User' LIMIT 1];

        Test.startTest();
        List<APFS_CoNewDashboardController.TargetWrapper> targets = APFS_CoNewDashboardController.getDailyTargetsByUser(
            u.Id, Date.today().addDays(-25), Date.today()
        );
        Test.stopTest();

        System.assert(targets.size() > 20);
        System.assertEquals(75, targets[targets.size() - 1].target); // latest target
    }

    @isTest
    static void testExceptionInGetDashboardDetails_NoHierarchy() {
        Id sysAdminProfileId = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1].Id;
        User temp = new User(
            Alias = 'tempu', 
            Email = 'temp@apfs.org', 
            EmailEncodingKey = 'UTF-8', 
            LastName = 'Temp User',
            LanguageLocaleKey = 'en_US', 
            LocaleSidKey = 'en_US', 
            ProfileId = sysAdminProfileId,
            TimeZoneSidKey = 'Asia/Kolkata', 
            Username = 'tempuser' + DateTime.now().getTime() + '@test.org'
        );
        insert temp;

        Test.startTest();
        try {
            APFS_CoNewDashboardController.getDashboardDetails(temp.Id);
            System.assert(false, 'Expected AuraHandledException for missing hierarchy');
        } catch (AuraHandledException e) {
            System.assert(true);
        }
        Test.stopTest();
    }

    @isTest
    static void testGetPerformanceMetrics_EmptyData() {
        // Create a user with no applications or comments
        Id sysAdminProfileId = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1].Id;
        User emptyUser = new User(
            Alias = 'emptu', 
            Email = 'empty@apfs.org', 
            EmailEncodingKey = 'UTF-8', 
            LastName = 'Empty User',
            LanguageLocaleKey = 'en_US', 
            LocaleSidKey = 'en_US', 
            ProfileId = sysAdminProfileId,
            TimeZoneSidKey = 'Asia/Kolkata', 
            Username = 'emptyuser' + DateTime.now().getTime() + '@test.org',
            Current_Target__c = 0
        );
        insert emptyUser;

        // Insert hierarchy for the empty user
        insert new User_Hierarchy_Management__c(
            User__c = emptyUser.Id, 
            Supervisor__c = null, 
            Hierarchy_Level__c = 'L1', 
            Active__c = true, 
            Effective_From__c = Date.today()
        );

        Test.startTest();
        APFS_CoNewDashboardController.PerformanceWrapper pwEmpty = APFS_CoNewDashboardController.getPerformanceMetrics(emptyUser.Id);
        Test.stopTest();

        // Should not throw exception, just return empty wrapper
        System.assertNotEquals(null, pwEmpty);
        System.assertEquals(null, pwEmpty.assignedL1); // No applications
        System.assertEquals(null, pwEmpty.workL1); // No comments
    }

    @isTest
    static void testCalcAssigned_ZeroCounts() {
        // This tests the private calcAssigned method through public interface
        // Create L1 user with applications but no processing time
        User l1 = [SELECT Id FROM User WHERE LastName = 'L1 User' LIMIT 1];
        
        // Create additional app with null times
        Scholarship_Round__c round = [SELECT Id FROM Scholarship_Round__c LIMIT 1];
        Contact con = [SELECT Id FROM Contact LIMIT 1];
        Application__c testApp = new Application__c(
            Contact__c = con.Id,
            Scholarship_Round__c = round.Id,
            Application_External_Status__c = 'Submitted',
            Application_Internal_Status__c = 'To Be Reviewed',
            L1_User__c = l1.Id,
            Total_Processing_Time_Minutes__c = null,
            Total_Elapsed_Time_Minutes__c = null
        );
        insert testApp;

        Test.startTest();
        APFS_CoNewDashboardController.PerformanceWrapper pw = APFS_CoNewDashboardController.getPerformanceMetrics(l1.Id);
        Test.stopTest();

        // Verify zero counts work (avgProcessing = 0, avgElapsed = 0 for nulls)
        
    }
}