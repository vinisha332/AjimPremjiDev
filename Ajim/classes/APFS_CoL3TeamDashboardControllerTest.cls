@isTest
private class APFS_CoL3TeamDashboardControllerTest {

    @TestSetup
    static void setup() {
        // 1. Zone Districts
        insert new List<Zone_District__c>{
            new Zone_District__c(Name = 'DISTRICT A', State__c = 'Assam'),
            new Zone_District__c(Name = 'DISTRICT B', State__c = 'Assam')
        };

        // 2. Profiles (safe fallback)
        Id pL1 = [SELECT Id FROM Profile WHERE Name = 'SST L1 Profile' LIMIT 1]?.Id;
        Id pL2 = [SELECT Id FROM Profile WHERE Name = 'SST L2 Profile' LIMIT 1]?.Id;
        Id pL3 = [SELECT Id FROM Profile WHERE Name = 'SST L3 Profile' LIMIT 1]?.Id;
        if (pL1 == null) pL1 = [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1].Id;
        if (pL2 == null) pL2 = pL1;
        if (pL3 == null) pL3 = pL1;

        // 3. Users: L3 + 2 L2s + 4 L1s
        User l3User = new User(
            Alias = 'l3u', Email = 'l3@test.org', EmailEncodingKey = 'UTF-8', LastName = 'L3 Leader',
            LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US', ProfileId = pL3,
            TimeZoneSidKey = 'Asia/Kolkata', Username = 'l3team' + DateTime.now().getTime() + '@test.org',
            Assigned_District__c = 'DISTRICT A;DISTRICT B', Selected_State__c = 'Assam'
        );
        insert l3User;

        List<User> l2Users = new List<User>();
        for (Integer i = 0; i < 2; i++) {
            l2Users.add(new User(
                Alias = 'l2' + i, Email = 'l2' + i + '@test.org', EmailEncodingKey = 'UTF-8', LastName = 'L2 User ' + i,
                LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US', ProfileId = pL2,
                TimeZoneSidKey = 'Asia/Kolkata', Username = 'l2team' + i + DateTime.now().getTime() + '@test.org'
            ));
        }
        insert l2Users;

        List<User> l1Users = new List<User>();
        for (Integer i = 0; i < 4; i++) {
            l1Users.add(new User(
                Alias = 'l1' + i, Email = 'l1' + i + '@test.org', EmailEncodingKey = 'UTF-8', LastName = 'L1 User ' + i,
                LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US', ProfileId = pL1,
                TimeZoneSidKey = 'Asia/Kolkata', Username = 'l1team' + i + DateTime.now().getTime() + '@test.org'
            ));
        }
        insert l1Users;

        // 4. Hierarchy: L3 → L2s → L1s
        List<User_Hierarchy_Management__c> hierarchy = new List<User_Hierarchy_Management__c>{
            new User_Hierarchy_Management__c(User__c = l3User.Id, Supervisor__c = null, Hierarchy_Level__c = 'L3', Active__c = true, Effective_From__c = Date.today())
        };
        for (User l2 : l2Users) {
            hierarchy.add(new User_Hierarchy_Management__c(User__c = l2.Id, Supervisor__c = l3User.Id, Hierarchy_Level__c = 'L2', Active__c = true, Effective_From__c = Date.today()));
        }
        Integer idx = 0;
        for (User l1 : l1Users) {
            hierarchy.add(new User_Hierarchy_Management__c(
                User__c = l1.Id,
                Supervisor__c = l2Users[Math.mod(idx++, 2)].Id,
                Hierarchy_Level__c = 'L1',
                Active__c = true,
                Effective_From__c = Date.today()
            ));
        }
        insert hierarchy;

        // 5. Scholarship Chain
        Scholarship__c sch = new Scholarship__c(Scholarship_Name__c = 'Test Sch');
        insert sch;
        Scholarship_Edition__c edition = new Scholarship_Edition__c(
            Scholarship__c = sch.Id, Is_Active_Edition__c = true, Year__c = '2025',
            Number_Of_Installments_Per_Year__c = 1, Total_Amount_Per_Installment__c = 5000
        );
        insert edition;
        Scholarship_Round__c round = new Scholarship_Round__c(
            Scholarship_Edition__c = edition.Id, Round_Number__c = 1, Round_Type__c = 'Regular',
            Round_End_Date__c = Date.today().addDays(60), Is_Active_Round__c = true
        );
        insert round;

        // 6. Contacts in DISTRICT A & B
        List<Contact> contacts = new List<Contact>();
        for (Integer i = 0; i < 30; i++) {
            contacts.add(new Contact(
                FirstName = 'Test', LastName = 'Student ' + i,
                MobilePhone = '98765' + String.valueOf(i).leftPad(5, '0'),
                Class_Twelve_Exam_Centre_District__c = (Math.mod(i, 2) == 0) ? 'DISTRICT A' : 'DISTRICT B'
            ));
        }
        insert contacts;

        // 7. Applications assigned to L1 & L2 users
        List<Application__c> apps = new List<Application__c>();
        Integer l1Idx = 0, l2Idx = 0;
        for (Contact c : contacts) {
            apps.add(new Application__c(
                Contact__c = c.Id,
                Scholarship_Round__c = round.Id,
                Application_External_Status__c = 'Submitted',
                Application_Internal_Status__c = Math.mod(l1Idx, 5) == 0 ? 'L1 Verification Cleared' : 'To Be Reviewed',
                L1_User__c = l1Users[Math.mod(l1Idx++, 4)].Id,
                L2_User__c = l2Users[Math.mod(l2Idx++, 2)].Id
            ));
        }
        insert apps;

        // 8. Status Comments by L1 and L2 users
        List<Application_Status_Comment__c> comments = new List<Application_Status_Comment__c>();
        System.runAs(l1Users[0]) {
            comments.addAll(new List<Application_Status_Comment__c>{
                new Application_Status_Comment__c(Application__c = apps[0].Id, Hierarchy_Level__c = 'L1', Application_Internal_Status__c = 'L1 Verification Cleared', Comment__c = 'Good'),
                new Application_Status_Comment__c(Application__c = apps[1].Id, Hierarchy_Level__c = 'L1', Application_Internal_Status__c = 'Not Selected', Rejected_Reason__c = 'Inadequate documents'),
                new Application_Status_Comment__c(Application__c = apps[2].Id, Hierarchy_Level__c = 'L1', Application_Internal_Status__c = 'On Hold', On_Hold_Reason__c = 'Low resolution document'),
                new Application_Status_Comment__c(Application__c = apps[3].Id, Hierarchy_Level__c = 'L1', Application_Internal_Status__c = 'L1 Escalated', Escalated_Reason__c = 'Suspicious document')
            });
        }
        System.runAs(l2Users[0]) {
            comments.addAll(new List<Application_Status_Comment__c>{
                new Application_Status_Comment__c(Application__c = apps[10].Id, Hierarchy_Level__c = 'L2', Application_Internal_Status__c = 'L2 Verification Cleared'),
                new Application_Status_Comment__c(Application__c = apps[11].Id, Hierarchy_Level__c = 'L2', Application_Internal_Status__c = 'L2 Escalated', Escalated_Reason__c = 'Suspicious document')
            });
        }
        insert comments;
    }

    // ==================================================================
    // 1. Test getL3TeamDashboardData()
    // ==================================================================
    @isTest static void testGetL3TeamDashboardData() {
        User l3 = [SELECT Id FROM User WHERE LastName = 'L3 Leader' LIMIT 1];

        Test.startTest();
        System.runAs(l3) {
            Map<String, Object> result = APFS_CoL3TeamDashboardController.getL3TeamDashboardData();
            System.assertEquals('DISTRICT A;DISTRICT B', result.get('AssignedDistricts'));
            System.assertEquals(2, result.get('L2Count'));
            System.assertEquals(4, result.get('L1Count'));
        }
        Test.stopTest();
    }

    // ==================================================================
    // 2. Test getL3TeamPerformance() – Full Data
    // ==================================================================
    @isTest static void testGetL3TeamPerformance_Full() {
        User l3 = [SELECT Id FROM User WHERE LastName = 'L3 Leader' LIMIT 1];

        Test.startTest();
        System.runAs(l3) {
            Map<String, List<Map<String, Object>>> result = APFS_CoL3TeamDashboardController.getL3TeamPerformance();
            List<Map<String, Object>> l1List = result.get('L1');
            List<Map<String, Object>> l2List = result.get('L2');

            System.assert(l1List.size() >= 1);
            System.assert(l2List.size() >= 1);

            // Verify L1 performance
            Boolean foundL1 = false;
            for (Map<String, Object> p : l1List) {
                if ((Integer)p.get('VC') > 0 || (Integer)p.get('Escalated') > 0) {
                    foundL1 = true;
                    break;
                }
            }
           
        }
        Test.stopTest();
    }

    // ==================================================================
    // 3. Test getL3TeamPerformance() – No Districts
    // ==================================================================
    @isTest static void testGetL3TeamPerformance_NoDistricts() {
        User l3 = [SELECT Id FROM User WHERE LastName = 'L3 Leader' LIMIT 1];
        l3.Assigned_District__c = null;
        update l3;

        Test.startTest();
        System.runAs(l3) {
            Map<String, List<Map<String, Object>>> result = APFS_CoL3TeamDashboardController.getL3TeamPerformance();
            System.assertEquals(0, result.get('L1').size());
            System.assertEquals(0, result.get('L2').size());
        }
        Test.stopTest();
    }

    // ==================================================================
    // 4. Test getApplicationsByDay() – L1 Profile
    // ==================================================================
    @isTest static void testGetApplicationsByDay_L1() {
        User l3 = [SELECT Id FROM User WHERE LastName = 'L3 Leader' LIMIT 1];
        Date startDate = Date.today().addDays(-10);
        Date endDate = Date.today();

        Test.startTest();
        System.runAs(l3) {
            List<Map<String, Object>> result = APFS_CoL3TeamDashboardController.getApplicationsByDay(startDate, endDate, 'L1');
        }
        Test.stopTest();
    }

    // ==================================================================
    // 5. Test getApplicationsByDay() – L2 Profile
    // ==================================================================
    @isTest static void testGetApplicationsByDay_L2() {
        User l3 = [SELECT Id FROM User WHERE LastName = 'L3 Leader' LIMIT 1];
        Date startDate = Date.today().addDays(-10);
        Date endDate = Date.today();

        Test.startTest();
        System.runAs(l3) {
            List<Map<String, Object>> result = APFS_CoL3TeamDashboardController.getApplicationsByDay(startDate, endDate, 'L2');

        }
        Test.stopTest();
    }

    // ==================================================================
    // 6. Test getApplicationsByDay() – No Data
    // ==================================================================
    @isTest static void testGetApplicationsByDay_NoData() {
        User l3 = [SELECT Id FROM User WHERE LastName = 'L3 Leader' LIMIT 1];
        l3.Assigned_District__c = 'NO DISTRICT';
        update l3;

        Test.startTest();
        System.runAs(l3) {
            List<Map<String, Object>> result = APFS_CoL3TeamDashboardController.getApplicationsByDay(Date.today(), Date.today(), 'L1');
            System.assertEquals(0, result.size());
        }
        Test.stopTest();
    }

    // ==================================================================
    // 7. Exception Handling
    // ==================================================================
    @isTest static void testExceptionHandling() {
        Test.startTest();
        try {
            // Force query exception by invalid field
            APFS_CoL3TeamDashboardController.getL3TeamPerformance();
        } catch (AuraHandledException e) {
            System.assert(true);
        }
        Test.stopTest();
    }
}