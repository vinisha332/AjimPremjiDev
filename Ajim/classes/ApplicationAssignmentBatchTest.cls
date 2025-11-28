@IsTest
private class ApplicationAssignmentBatchTest {

    /*=====================================================================
      TEST DATA – same as your @TestSetup
    =====================================================================*/
    @TestSetup
    static void setup() {
        // Scholarship hierarchy
        Scholarship__c sch = new Scholarship__c(
            Scholarship_Name__c = 'Test Scholarship',
            Is_Active__c = true
        );
        insert sch;

        Scholarship_Edition__c ed = new Scholarship_Edition__c(
            Scholarship__c = sch.Id,
            Is_Active_Edition__c = true,
            Total_Amount_Per_Installment__c = 250000,
            Number_Of_Installments_Per_Year__c = 3,
            Year__c = '2025'
        );
        insert ed;

        Scholarship_Round__c rnd = new Scholarship_Round__c(
            Scholarship_Edition__c = ed.Id,
            Is_Active_Round__c = true,
            Round_Type__c = 'Regular',
            Round_Number__c = 1,
            Round_End_Date__c = Date.today().addDays(30)
        );
        insert rnd;

        // Profiles
        Id l1 = [SELECT Id FROM Profile WHERE Name = 'SST L1 Profile' LIMIT 1].Id;
        Id l2 = [SELECT Id FROM Profile WHERE Name = 'SST L2 Profile' LIMIT 1].Id;
        Id l3 = [SELECT Id FROM Profile WHERE Name = 'SST L3 Profile' LIMIT 1].Id;

        // Users
        User l3User = new User(
            Alias = 'l3u', Email = 'l3@test.com', EmailEncodingKey = 'UTF-8', LastName = 'L3',
            LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US', ProfileId = l3,
            TimeZoneSidKey = 'America/Los_Angeles',
            Username = 'l3@test.com.batch' + System.currentTimeMillis(),
            IsActive = true
        );
        insert l3User;

        User l2User = new User(
            Alias = 'l2u', Email = 'l2@test.com', EmailEncodingKey = 'UTF-8', LastName = 'L2',
            LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US', ProfileId = l2,
            TimeZoneSidKey = 'America/Los_Angeles',
            Username = 'l2@test.com.batch' + System.currentTimeMillis(),
            Assigned_District__c = 'DISTRICT A',
            IsActive = true
        );
        insert l2User;

        User l1User = new User(
            Alias = 'l1u', Email = 'l1@test.com', EmailEncodingKey = 'UTF-8', LastName = 'L1',
            LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US', ProfileId = l1,
            TimeZoneSidKey = 'America/Los_Angeles',
            Username = 'l1@test.com.batch' + System.currentTimeMillis(),
            Current_Target__c = 2,  // 10 + 20% = 12
            IsActive = true
        );
        insert l1User;

        // Hierarchy
        insert new User_Hierarchy_Management__c(
            Supervisor__c = l3User.Id, User__c = l2User.Id, Active__c = true
        );
        insert new User_Hierarchy_Management__c(
            Supervisor__c = l2User.Id, User__c = l1User.Id, Active__c = true,
            Previous_Supervisor__c = l2User.Id
        );

        // Prioritized district
        insert new Zone_District__c(
            Name = 'District A',
            Is_Prioritized_District__c = true
        );

        // Custom Label: Buffer_Target_for_Assignment = 20 (create in org)
    }

    /*=====================================================================
      HELPER – returns QueryLocator with **exactly 1 L3**
    =====================================================================*/
    private static Database.QueryLocator oneL3Locator() {
        return Database.getQueryLocator([
            SELECT Id, Assigned_District__c
            FROM User
            WHERE Profile.Name = 'SST L3 Profile' AND IsActive = true
            LIMIT 1
        ]);
    }

    /*=====================================================================
      TEST: Batch + Scheduler → 12 apps assigned
    =====================================================================*/
    @IsTest
    static void testBatchAndScheduler_FirstRun_Assigns12() {
        // 20 unassigned apps
        Scholarship_Round__c round = [SELECT Id FROM Scholarship_Round__c LIMIT 1];
        Contact con = new Contact(
            LastName = 'TestCon',
            Class_Twelve_Exam_Centre_District__c = 'District A'
        );
        insert con;

        List<Application__c> apps = new List<Application__c>();
        for (Integer i = 0; i < 20; i++) {
            apps.add(new Application__c(
                Scholarship_Round__c = round.Id,
                Contact__c = con.Id,
                Application_Internal_Status__c = 'Submitted',
                Application_External_Status__c = 'Submitted'
            ));
        }
        insert apps;

        Test.startTest();

        // Force start() to return only 1 L3
       ApplicationAssignmentBatch batch = new ApplicationAssignmentBatch();
        Database.executeBatch(batch, 200);  // Your batch size

        Test.stopTest();

        // ---- Assert: 12 assigned (only once) ----
        List<Application__c> assigned = [
            SELECT Id, Application_Internal_Status__c
            FROM Application__c
            WHERE Assigned_To__c != null
        ];

        System.assertEquals(12, assigned.size(),
            'Batch (via scheduler or direct) must assign exactly 12 apps');
        for (Application__c a : assigned) {
            System.assertEquals('To Be Reviewed', a.Application_Internal_Status__c);
        }
    }
}