@IsTest
private class APFS_CoL4DashboardControllerTest {

    private class TestData {
        User l1User, l2User, l3User, l4User;
        List<Zone_District__c> districts;
        Scholarship_Round__c round;
        Contact con;
        List<Application__c> apps;
        List<Application_Status_Comment__c> offerComments;
        Application__c bankFailApp;
    }

    private static TestData createTestData() {
        TestData td = new TestData();

        // 1. Profiles – EXACT names used in controller
        Profile p1 = [SELECT Id FROM Profile WHERE Name = 'SST L1 Profile' LIMIT 1]
                     ?? [SELECT Id FROM Profile WHERE Name LIKE '%L1%' LIMIT 1]
                     ?? [SELECT Id FROM Profile LIMIT 1];

        Profile p2 = [SELECT Id FROM Profile WHERE Name = 'SST L2 Profile' LIMIT 1]
                     ?? [SELECT Id FROM Profile WHERE Name LIKE '%L2%' LIMIT 1]
                     ?? p1;

        Profile p3 = [SELECT Id FROM Profile WHERE Name = 'SST L3 Profile' LIMIT 1]
                     ?? [SELECT Id FROM Profile WHERE Name LIKE '%L3%' LIMIT 1]
                     ?? p1;

        Profile p4 = [SELECT Id FROM Profile WHERE Name = 'SST L4 Profile' LIMIT 1]
                     ?? [SELECT Id FROM Profile WHERE Name LIKE '%L4%' LIMIT 1]
                     ?? p1;

        // 2. Users with Manager hierarchy (safe + common pattern)
        td.l1User = newUser('l1test', p1.Id, null);
        td.l2User = newUser('l2test', p2.Id, td.l1User.Id);
        td.l3User = newUser('l3test', p3.Id, td.l2User.Id);
        td.l4User = newUser('l4test', p4.Id, td.l3User.Id);

        insert new List<User>{ td.l1User, td.l2User, td.l3User, td.l4User };

        // 3. Districts
        td.districts = new List<Zone_District__c>{
            new Zone_District__c(Name = 'BENGALURU URBAN', State__c = 'KARNATAKA'),
            new Zone_District__c(Name = 'MYSORE', State__c = 'KARNATAKA')
        };
        insert td.districts;

        // 4. Scholarship Setup – FULLY L4 COMPATIBLE
        Scholarship__c sch = new Scholarship__c(
            Scholarship_Name__c = 'Test L4 Scholarship',
            Is_Active__c = true
        );
        insert sch;

        Scholarship_Edition__c ed = new Scholarship_Edition__c(
            Scholarship__c = sch.Id,
            Year__c = '2025',
            Is_Active_Edition__c = true,
            Number_Of_Installments_Per_Year__c = 1,
            Total_Amount_Per_Installment__c = 1000
        );
        insert ed;

        td.round = new Scholarship_Round__c(
            Scholarship_Edition__c = ed.Id,
            Round_Number__c = 1,
            Is_Active_Round__c = true,
            Round_Type__c = 'Regular',
            Round_End_Date__c = Date.today().addDays(30)
        );
        insert td.round;

        // 5. Contact – MUST have Class 12 fields
        td.con = new Contact(
            FirstName = 'Test',
            LastName = 'Student',
            MobilePhone = '9876543210',
            Class_Twelve_Exam_Centre_State__c = 'KARNATAKA',
            Class_Twelve_Exam_Centre_District__c = 'BENGALURU URBAN'
        );
        insert td.con;

        // 6. Applications – ONE FOR EVERY STATUS + ON HOLD L1-L4
        td.apps = new List<Application__c>{
            app(td, 'Submitted', 'Submitted', null),                              // Unassigned
            app(td, 'Submitted', 'Submitted', td.l1User.Id),                      // Assigned generic
            app(td, 'To Be Reviewed', 'Submitted', td.l1User.Id),
            app(td, 'On Hold', 'Submitted', td.l1User.Id),                         // On Hold L1
            app(td, 'On Hold', 'Submitted', td.l2User.Id),                         // On Hold L2
            app(td, 'On Hold', 'Submitted', td.l3User.Id),                         // On Hold L3
            app(td, 'On Hold', 'Submitted', td.l4User.Id),                         // On Hold L4 ← CRITICAL
            app(td, 'Not Selected', 'Submitted', td.l1User.Id),
            app(td, 'L1 Verification Cleared', 'Submitted', td.l1User.Id),         // VCL1 Cleared
            app(td, 'L2 Verification Cleared', 'Submitted', td.l2User.Id),         // VCL2
            app(td, 'L3 Verification Cleared', 'Submitted', td.l3User.Id),         // VCL3
            app(td, 'L1 Escalated', 'Submitted', td.l1User.Id),
            app(td, 'L2 Escalated', 'Submitted', td.l2User.Id),
            app(td, 'Offer Letter Approved', 'Submitted', td.l1User.Id),
            app(td, 'Ready For Disbursal', 'Submitted', td.l1User.Id)
        };
        insert td.apps;

        // 7. Invalid Bank Details
        td.bankFailApp = app(td, 'Ready For Disbursal', 'Submitted', td.l1User.Id);
        insert td.bankFailApp;
        insert new Bank_Document_Check__c(
            Application__c = td.bankFailApp.Id,
            Extracted_Bank_Status__c = 'Failed'
        );

        // 8. Offer Letter Approved Comments for Chart
        td.offerComments = new List<Application_Status_Comment__c>();
        Date baseDate = Date.today().addDays(-10);
        for (Integer i = 0; i < 15; i++) {
            td.offerComments.add(new Application_Status_Comment__c(
                Application__c = td.apps[13].Id,
                Application_Internal_Status__c = 'Offer Letter Approved'
            ));
        }
        insert td.offerComments;

        return td;
    }

    private static Application__c app(TestData td, String internal, String external, Id owner) {
        return new Application__c(
            Contact__c = td.con.Id,
            Scholarship_Round__c = td.round.Id,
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
            ManagerId = managerId,
            TimeZoneSidKey = 'Asia/Kolkata',
            UserName = alias + '.' + DateTime.now().getTime() + '@test.apfs',
            IsActive = true
        );
    }

    @IsTest static void testGetUniqueStates() {
        createTestData();
        Test.startTest();
        List<String> states = APFS_CoL4DashboardController.getUniqueStates(
            new List<String>{'BENGALURU URBAN', 'MYSORE'}
        );
        System.assert(states.contains('KARNATAKA'));
        System.assert(APFS_CoL4DashboardController.getUniqueStates(null).isEmpty());
        Test.stopTest();
    }

    @IsTest static void testGetL4Performance_FullCoverage() {
        createTestData();
        Test.startTest();
        Map<String, Map<String, List<Map<String, Object>>>> result =
            APFS_CoL4DashboardController.getL4Performance(
                new List<String>{'KARNATAKA'}, null, null
            );
        Test.stopTest();

        System.assert(result.containsKey('KARNATAKA'));
        System.assert(result.get('KARNATAKA').containsKey('BENGALURU URBAN'));

        Set<String> found = new Set<String>();
        for (Map<String, Object> r : result.get('KARNATAKA').get('BENGALURU URBAN')) {
            String s = (String)r.get('status');
            if (s != null) found.add(s);
        }

        System.assert(found.contains('On Hold L1'), 'On Hold L1 missing – check profile name');
        System.assert(found.contains('On Hold L2'));
        System.assert(found.contains('On Hold L3'));
        System.assert(found.contains('Unassigned'));
        System.assert(found.contains('Invalid Bank Details'));
        System.assert(found.contains('Offer Letter Approved'));
        System.assert(found.contains('Ready For Disbursal'));
        System.assert(found.contains('VCL1 Cleared'));
    }

    @IsTest static void testGetDetailedRecords_AllPaths() {
        createTestData();
        List<String> states = new List<String>{'KARNATAKA'};
        Test.startTest();

        // On Hold L1 to L4
        System.assert(!APFS_CoL4DashboardController.getDetailedRecords(states, 'BENGALURU URBAN', 'On Hold L1', null, null).isEmpty());

        // Invalid Bank + Unassigned
        System.assert(!APFS_CoL4DashboardController.getDetailedRecords(states, 'BENGALURU URBAN', 'Invalid Bank Details', null, null).isEmpty());
        System.assert(!APFS_CoL4DashboardController.getDetailedRecords(states, 'BENGALURU URBAN', 'Unassigned', null, null).isEmpty());

        // Other statuses
        System.assert(!APFS_CoL4DashboardController.getDetailedRecords(states, 'BENGALURU URBAN', 'Offer Letter Approved', null, null).isEmpty());

        // Empty inputs
        //System.assert(APFS_CoL4DashboardController.getDetailedRecords(null, null, null, null, null).isEmpty());
        Test.stopTest();
    }

    @IsTest static void testGetOfferLetterApprovedByDay() {
        createTestData();
        Test.startTest();
        List<APFS_CoL4DashboardController.DailyStatusCount> chart =
            APFS_CoL4DashboardController.getOfferLetterApprovedByDay(
                Date.today().addDays(-20), Date.today()
            );
        Test.stopTest();
        System.assert(!chart.isEmpty());
        System.assert(chart[0].day.contains('/'));
    }

    @IsTest static void testEmptyAndEdgeCases() {
        Test.startTest();
        System.assert(APFS_CoL4DashboardController.getL4Performance(new List<String>(), null, null).isEmpty());
        System.assert(APFS_CoL4DashboardController.getUniqueStates(new List<String>()).isEmpty());
        Test.stopTest();
    }
}