@IsTest
private class APFS_CoOpsTeamDashboardControllerTest {

    // ==============================================================
    // TEST DATA FACTORY – fully self-contained and safe
    // ==============================================================
    private class TestData {
        User l1User, l2User, l3User;
        List<Zone_District__c> districts;
        Scholarship_Round__c round;
        Contact con;
        List<Application__c> apps;
        List<Application_Status_Comment__c> disbursalComments;
        Application__c bankFailApp;
    }

    private static TestData createTestData() {
        TestData td = new TestData();

        // 1. Profiles – safe fallback
        Profile p1 = [SELECT Id FROM Profile WHERE Name = 'SST L1 Profile' LIMIT 1]
                     ?? [SELECT Id FROM Profile WHERE Name LIKE '%L1%' LIMIT 1]
                     ?? [SELECT Id FROM Profile LIMIT 1];

        Profile p2 = [SELECT Id FROM Profile WHERE Name = 'SST L2 Profile' LIMIT 1]
                     ?? [SELECT Id FROM Profile WHERE Name LIKE '%L2%' LIMIT 1]
                     ?? p1;

        Profile p3 = [SELECT Id FROM Profile WHERE Name = 'SST L3 Profile' LIMIT 1]
                     ?? [SELECT Id FROM Profile WHERE Name LIKE '%L3%' LIMIT 1]
                     ?? p1;

        // 2. Users
        td.l1User = newUser('l1test', p1.Id, null);
        td.l2User = newUser('l2test', p2.Id, td.l1User.Id);
        td.l3User = newUser('l3test', p3.Id, td.l2User.Id);
        insert new List<User>{ td.l1User, td.l2User, td.l3User };

        // 3. Zone Districts
        td.districts = new List<Zone_District__c>{
            new Zone_District__c(Name = 'PUNE', State__c = 'MAHARASHTRA'),
            new Zone_District__c(Name = 'MUMBAI', State__c = 'MAHARASHTRA')
        };
        insert td.districts;

        // 4. Scholarship Round (minimal required)
        Scholarship__c sch = new Scholarship__c(Scholarship_Name__c = 'Test');
        insert sch;
        Scholarship_Edition__c ed = new Scholarship_Edition__c(Scholarship__c = sch.Id, Year__c = '2025', Is_Active_Edition__c = true, Number_Of_Installments_Per_Year__c = 1, Total_Amount_Per_Installment__c = 1000);
        insert ed;
        td.round = new Scholarship_Round__c(Scholarship_Edition__c = ed.Id, Round_Number__c = 1, Is_Active_Round__c = true, Round_Type__c = 'Regular',Round_End_Date__c = Date.today().addDays(30));
        insert td.round;

        // 5. Contact
        td.con = new Contact(
            FirstName = 'Test', LastName = 'Student',
            Email = 'test@apfs.co',
            Class_Twelve_Exam_Centre_State__c = 'MAHARASHTRA',
            Class_Twelve_Exam_Centre_District__c = 'PUNE'
        );
        insert td.con;

        // 6. Applications – one for each status used in controller
        td.apps = new List<Application__c>{
            app('Submitted',           'Submitted', null),         // → Submitted + Unassigned
            app('Submitted',           'Submitted', td.l1User.Id), // → Submitted (assigned)
            app('To Be Reviewed',      'Submitted', td.l1User.Id),
            app('On Hold',             'Submitted', td.l1User.Id), // → On Hold L1
            app('On Hold',             'Submitted', td.l2User.Id), // → On Hold L2
            app('On Hold',             'Submitted', td.l3User.Id), // → On Hold L3
            app('Not Selected',        'Submitted', td.l1User.Id),
            app('L1 Verification Cleared', 'Submitted', td.l1User.Id),
            app('L2 Verification Cleared', 'Submitted', td.l2User.Id),
            app('L3 Verification Cleared', 'Submitted', td.l3User.Id),
            app('L1 Escalated',        'Submitted', td.l1User.Id),
            app('L2 Escalated',        'Submitted', td.l2User.Id),
            app('Offer Letter Approved','Submitted', td.l1User.Id),
            app('Ready For Disbursal', 'Submitted', td.l1User.Id)  // → Ready For Disbursal
        };
        insert td.apps;

        // 7. Invalid Bank Details
        td.bankFailApp = app('Ready For Disbursal', 'Submitted', td.l1User.Id);
        insert td.bankFailApp;
        insert new Bank_Document_Check__c(
            Application__c = td.bankFailApp.Id,
            Extracted_Bank_Status__c = 'Failed'
        );

        // 8. Status Comments for Chart
        td.disbursalComments = new List<Application_Status_Comment__c>();
        Date baseDate = Date.today();
        for (Integer i = 0; i < 7; i++) {
            td.disbursalComments.add(new Application_Status_Comment__c(
                Application__c = td.apps[13].Id,
                Application_Internal_Status__c = 'Ready For Disbursal'
            ));
        }
        insert td.disbursalComments;

        return td;
    }

    private static Application__c app(String internal, String external, Id owner) {
        return new Application__c(
            Contact__c = [SELECT Id FROM Contact LIMIT 1].Id,
            Scholarship_Round__c = [SELECT Id FROM Scholarship_Round__c LIMIT 1].Id,
            Application_Internal_Status__c = internal,
            Application_External_Status__c = external,
            Assigned_To__c = owner
        );
    }

    private static User newUser(String alias, Id profileId, Id managerId) {
        return new User(
            Alias = alias.left(8),
            Email = alias + '@test.apfs',
            EmailEncodingKey = 'UTF-8',
            LastName = alias + ' User',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = profileId,
            TimeZoneSidKey = 'Asia/Kolkata',
            UserName = alias + '.' + Datetime.now().getTime() + '@test.apfs',
            ManagerId = managerId,
            IsActive = true
        );
    }

    // ==============================================================
    // TESTS – Full coverage
    // ==============================================================

    @IsTest static void testPerformance_FullCoverage() {
        createTestData();

        Test.startTest();
        Map<String, Map<String, List<Map<String, Object>>>> result = 
            APFS_CoOpsTeamDashboardController.getOpsTeamPerformance(
                new List<String>{ 'maharashtra' }, null, null
            );
        Test.stopTest();

        System.assert(result.containsKey('MAHARASHTRA'));
        System.assert(result.get('MAHARASHTRA').containsKey('PUNE'));

        Set<String> statuses = new Set<String>();
        for (List<Map<String, Object>> recs : result.get('MAHARASHTRA').values()) {
            for (Map<String, Object> r : recs) {
                statuses.add((String)r.get('status'));
            }
        }

        System.assert(statuses.contains('On Hold L1'));
        System.assert(statuses.contains('On Hold L2'));
        System.assert(statuses.contains('On Hold L3'));
        System.assert(statuses.contains('Invalid Bank Details'));
        System.assert(statuses.contains('Unassigned'));
        System.assert(statuses.contains('Ready For Disbursal'));
    }

    @IsTest static void testDetailedRecords() {
        createTestData();
        List<String> states = new List<String>{ 'Maharashtra' };

        Test.startTest();
        System.assert(!APFS_CoOpsTeamDashboardController.getDetailedRecords(states, 'Pune', 'On Hold L1', null, null).isEmpty());
        System.assert(!APFS_CoOpsTeamDashboardController.getDetailedRecords(states, 'Pune', 'Invalid Bank Details', null, null).isEmpty());
        System.assert(!APFS_CoOpsTeamDashboardController.getDetailedRecords(states, 'Pune', 'Unassigned', null, null).isEmpty());
        Test.stopTest();
    }

    @IsTest static void testChart() {
        createTestData();

        Test.startTest();
        List<APFS_CoOpsTeamDashboardController.DailyStatusCount> chart = 
            APFS_CoOpsTeamDashboardController.getReadyForDisbursalByDay(null, null);
        Test.stopTest();

        System.assert(!chart.isEmpty());
        System.assert(chart[0].day.contains(' ')); // e.g., "20 Nov"
    }

    @IsTest static void testEmptyStates() {
        Test.startTest();
        Map<String, Map<String, List<Map<String, Object>>>> r = 
            APFS_CoOpsTeamDashboardController.getOpsTeamPerformance(new List<String>(), null, null);
        Test.stopTest();
        System.assertEquals(0, r.size());
    }
}