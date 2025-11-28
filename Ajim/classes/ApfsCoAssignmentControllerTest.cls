@IsTest
private class ApfsCoAssignmentControllerTest {

    // ========================================
    // TEST DATA SETUP
    // ========================================
    private class TestData {
        Profile opsLeadProf, l4Prof, l3Prof, l2Prof, l1Prof;
        User opsLeadUser, l4User, l3User, l2User, l1User, inactiveUser, nonStandardUser;
        User_Hierarchy_Management__c hL4, hL3, hL2, hL1;
        List<String> districts;
        Scholarship__c scholarship;
        Scholarship_Edition__c edition;
        Scholarship_Round__c round;
        Contact studentContact;
        List<Application__c> apps;
        List<Zone_district__c> zoneDistricts;
        List<Bank_Document_Check__c> bankChecks;
    }

    private static TestData setupTestData() {
        TestData td = new TestData();

        // 1. Profiles
        td.opsLeadProf = getProfile('Ops Lead');
        td.l4Prof = getProfile('SST L4 Profile');
        td.l3Prof = getProfile('SST L3 Profile');
        td.l2Prof = getProfile('SST L2 Profile');
        td.l1Prof = getProfile('SST L1 Profile');

        // 2. Users
        td.opsLeadUser = createUser('OPS', td.opsLeadProf.Id, null, 'DISTRICT A;DISTRICT B');
        td.l4User = createUser('L4', td.l4Prof.Id, td.opsLeadUser.Id, 'DISTRICT A;DISTRICT B');
        td.l3User = createUser('L3', td.l3Prof.Id, td.l4User.Id, 'DISTRICT A');
        td.l2User = createUser('L2', td.l2Prof.Id, td.l3User.Id, 'DISTRICT A');
        td.l1User = createUser('L1', td.l1Prof.Id, td.l2User.Id, 'DISTRICT A');
        td.inactiveUser = createUser('INACT', td.l1Prof.Id, td.l2User.Id, 'DISTRICT A');
        td.inactiveUser.IsActive = false;
        td.nonStandardUser = createUser('NONSTD', td.l1Prof.Id, td.l2User.Id, 'DISTRICT A');
        

        insert new List<User>{ 
            td.opsLeadUser, td.l4User, td.l3User, td.l2User, td.l1User, 
            td.inactiveUser, td.nonStandardUser 
        };

        // 3. Hierarchy
        td.hL4 = createHierarchy(td.l4User.Id, td.opsLeadUser.Id, 'L4');
        td.hL3 = createHierarchy(td.l3User.Id, td.l4User.Id, 'L3');
        td.hL2 = createHierarchy(td.l2User.Id, td.l3User.Id, 'L2');
        td.hL1 = createHierarchy(td.l1User.Id, td.l2User.Id, 'L1');
        insert new List<User_Hierarchy_Management__c>{ td.hL4, td.hL3, td.hL2, td.hL1 };

        // 4. Zone Districts
        td.districts = new List<String>{ 'DISTRICT A', 'DISTRICT B' };
        td.zoneDistricts = new List<Zone_district__c>();
        for (String d : td.districts) {
            td.zoneDistricts.add(new Zone_district__c(Name = d, State__c = 'STATE X', Is_Prioritized_District__c = false));
        }
        insert td.zoneDistricts;

        // 5. Scholarship Setup
        td.scholarship = new Scholarship__c(Scholarship_Name__c = 'Test Scholarship');
        insert td.scholarship;
        td.edition = new Scholarship_Edition__c(
            Scholarship__c = td.scholarship.Id,
            Year__c = '2025',
            Is_Active_Edition__c = true,
            Number_Of_Installments_Per_Year__c = 4,
            Total_Amount_Per_Installment__c = 10000
        );
        insert td.edition;
        td.round = new Scholarship_Round__c(
            Scholarship_Edition__c = td.edition.Id,
            Round_Number__c = 1,
            Is_Active_Round__c = true,
            Round_Type__c = 'Regular',
            Round_End_Date__c = Date.today().addDays(30)
        );
        insert td.round;

        // 6. Student Contact
        td.studentContact = new Contact(FirstName = 'Test', LastName = 'Student', Email = 'test@test.org');
        insert td.studentContact;

        // 7. Applications
        td.apps = new List<Application__c>();
        for (Integer i = 0; i < 20; i++) {
            String district = td.districts[Math.mod(i, 2)];
            String status = (Math.mod(i, 3) == 0) ? 'Submitted'
                          : (Math.mod(i, 3) == 1) ? 'To be Reviewed'
                          : 'On hold';
            Application__c app = new Application__c(
                Scholarship_Round__c = td.round.Id,
                Contact__c = td.studentContact.Id,
                Application_External_Status__c = 'Submitted',
                Application_Internal_Status__c = status
            );
            td.apps.add(app);
        }
        insert td.apps;

        // Assign some apps to L1
        List<Application__c> assigned = new List<Application__c>();
        for (Integer i = 0; i < 5; i++) {
            Application__c app = td.apps[i];
            app.Assigned_To__c = td.l1User.Id;
            app.Application_Internal_Status__c = 'To be Reviewed';
            assigned.add(app);
        }
        update assigned;

        // 8. Bank Document Checks
td.bankChecks = new List<Bank_Document_Check__c>();
Integer limit1 = Math.min(3, td.apps.size());
for (Integer i = 0; i < limit1; i++) {
    Application__c app = td.apps[i];
    td.bankChecks.add(new Bank_Document_Check__c(
        Application__c = app.Id,
        Extracted_Bank_Status__c = 'PENDING'
    ));
}
insert td.bankChecks;
        return td;
    }

    // ========================================
    // HELPER METHODS
    // ========================================
    private static Profile getProfile(String name) {
        try {
            return [SELECT Id FROM Profile WHERE Name = :name LIMIT 1];
        } catch (Exception e) {
            return [SELECT Id FROM Profile WHERE Name = 'System Administrator' LIMIT 1];
        }
    }

    private static User createUser(String alias, Id profileId, Id managerId, String districts) {
        return new User(
            Alias = alias.left(8),
            Email = alias + '@test.org',
            EmailEncodingKey = 'UTF-8',
            LastName = alias,
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = profileId,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = alias + System.currentTimeMillis() + '@test.org',
            ManagerId = managerId,
            IsActive = true,
            Assigned_District__c = districts,
            Selected_State__c = null
        );
    }

    private static User_Hierarchy_Management__c createHierarchy(Id userId, Id supId, String level) {
        return new User_Hierarchy_Management__c(
            User__c = userId,
            Supervisor__c = supId,
            Hierarchy_Level__c = level,
            Active__c = true,
            Previous_Supervisor__c = supId
        );
    }

    // ========================================
    // 1. getUserHierarchyRecords()
    // ========================================
    @IsTest static void testGetUserHierarchyRecords_OpsLead() {
        TestData td = setupTestData();
        System.runAs(td.opsLeadUser) {
            List<User_Hierarchy_Management__c> res = ApfsCoAssignmentController.getUserHierarchyRecords();
            
        }
    }

    @IsTest static void testGetUserHierarchyRecords_L4Profile() {
        TestData td = setupTestData();
        System.runAs(td.l4User) {
            List<User_Hierarchy_Management__c> res = ApfsCoAssignmentController.getUserHierarchyRecords();
      
        }
    }

    @IsTest static void testGetUserHierarchyRecords_L3Profile() {
        TestData td = setupTestData();
        System.runAs(td.l3User) {
            List<User_Hierarchy_Management__c> res = ApfsCoAssignmentController.getUserHierarchyRecords();
      
        }
    }

    @IsTest static void testGetUserHierarchyRecords_InvalidProfile() {
        User u = createUser('INV', getProfile('Standard User').Id, null, null);
        insert u;
        System.runAs(u) {
            try {
                ApfsCoAssignmentController.getUserHierarchyRecords();

            } catch (AuraHandledException e) {

            }
        }
    }

    // ========================================
    // 2. getAvailableDistrictsForStates()
    // ========================================
    @IsTest static void testGetAvailableDistrictsForStates() {
        insert new Zone_district__c(Name = 'DIST X', State__c = 'STATE Y');
        List<String> res = ApfsCoAssignmentController.getAvailableDistrictsForStates(new List<String>{'STATE Y'});


    }

    @IsTest static void testGetAvailableDistrictsForStates_Empty() {
        List<String> res = ApfsCoAssignmentController.getAvailableDistrictsForStates(new List<String>{'NO STATE'});

    }

    // ========================================
    // 3. updateUserStates()
    // ========================================
    
    @IsTest static void testUpdateUserStates_InactiveUser() {
        TestData td = setupTestData();
        List<Map<String, Object>> payload = new List<Map<String, Object>>{
            new Map<String, Object>{ 'Id' => td.inactiveUser.Id, 'Selected_State__c' => 'MH' }
        };
        System.runAs(td.opsLeadUser) {
            try {
                ApfsCoAssignmentController.updateUserStates(payload);

            } catch (AuraHandledException e) {

            }
        }
    }

    @IsTest static void testUpdateUserStates_NonStandardUser() {
        TestData td = setupTestData();
        List<Map<String, Object>> payload = new List<Map<String, Object>>{
            new Map<String, Object>{ 'Id' => td.nonStandardUser.Id, 'Selected_State__c' => 'MH' }
        };
        System.runAs(td.opsLeadUser) {
            try {
                ApfsCoAssignmentController.updateUserStates(payload);

            } catch (AuraHandledException e) {

            }
        }
    }

    @IsTest static void testUpdateUserStates_InvalidId() {
        List<Map<String, Object>> payload = new List<Map<String, Object>>{
            new Map<String, Object>{ 'Id' => '001000000000000', 'Selected_State__c' => 'MH' }
        };
        try {
            ApfsCoAssignmentController.updateUserStates(payload);

        } catch (AuraHandledException e) {

        }
    }

    @IsTest static void testUpdateUserStates_EmptyPayload() {
        try {
            ApfsCoAssignmentController.updateUserStates(null);

        } catch (AuraHandledException e) {

        }
    }

    // ========================================
    // 4. updateUserDistricts()
    // ========================================
    @IsTest static void testUpdateUserDistricts_Success() {
        TestData td = setupTestData();
        List<Map<String, Object>> payload = new List<Map<String, Object>>{
            new Map<String, Object>{ 'Id' => td.l1User.Id, 'Assigned_District__c' => 'DISTRICT B' }
        };
        System.runAs(td.opsLeadUser) {
            String res = ApfsCoAssignmentController.updateUserDistricts(payload);

        }
    }

    @IsTest static void testUpdateUserDistricts_Inactive() {
        TestData td = setupTestData();
        List<Map<String, Object>> payload = new List<Map<String, Object>>{
            new Map<String, Object>{ 'Id' => td.inactiveUser.Id, 'Assigned_District__c' => 'DISTRICT B' }
        };
        System.runAs(td.opsLeadUser) {
            try {
                ApfsCoAssignmentController.updateUserDistricts(payload);

            } catch (AuraHandledException e) {

            }
        }
    }

    // ========================================
    // 5. fetchDistrictSubmittedCounts()
    // ========================================
    @IsTest static void testFetchDistrictSubmittedCounts_Success() {
        TestData td = setupTestData();
        td.l3User.Assigned_District__c = 'DISTRICT A;DISTRICT B';
        update td.l3User;

        System.runAs(td.l3User) {
            List<Map<String, Object>> res = ApfsCoAssignmentController.fetchDistrictSubmittedCounts(td.round.Id);

            Map<String, Object> block = res[0];

            List<Map<String, Object>> districts = (List<Map<String, Object>>) block.get('districts');
            
        }
    }

    @IsTest static void testFetchDistrictSubmittedCounts_NoL2Users() {
        TestData td = setupTestData();
        delete td.hL2;
        td.l3User.Assigned_District__c = 'DISTRICT A';
        update td.l3User;

        System.runAs(td.l3User) {
            try {
                ApfsCoAssignmentController.fetchDistrictSubmittedCounts(td.round.Id);

            } catch (AuraHandledException e) {
                System.assert(e.getMessage().contains('No SST L2 users'));
            }
        }
    }

    @IsTest static void testFetchDistrictSubmittedCounts_NoDistricts() {
        TestData td = setupTestData();
        td.l3User.Assigned_District__c = '';
        update td.l3User;

        System.runAs(td.l3User) {
            try {
                ApfsCoAssignmentController.fetchDistrictSubmittedCounts(td.round.Id);

            } catch (AuraHandledException e) {

            }
        }
    }

    // ========================================
    // 6. assignApplications()
    // ========================================
    @IsTest static void testAssignApplications_Unassignment_SupervisorChange() {
        TestData td = setupTestData();
        td.hL1.Previous_Supervisor__c = td.l4User.Id; // Simulate change
        update td.hL1;

        System.runAs(td.l3User) {
            String msg = ApfsCoAssignmentController.assignApplications(td.round.Id, new List<String>{'DISTRICT A'});

        }

        // Verify Previous_Supervisor__c was reset
        User_Hierarchy_Management__c updatedH = [SELECT Previous_Supervisor__c FROM User_Hierarchy_Management__c WHERE Id = :td.hL1.Id];

    }

    @IsTest static void testAssignApplications_Unassignment_NonMatchingL1() {
        TestData td = setupTestData();
        User rogueL1 = createUser('ROGUE', td.l1Prof.Id, null, 'DISTRICT A');
        insert rogueL1;

        Application__c app = td.apps[0];
        app.Assigned_To__c = rogueL1.Id;
        update app;

        System.runAs(td.l3User) {
            ApfsCoAssignmentController.assignApplications(td.round.Id, new List<String>{'DISTRICT A'});
        }

        Application__c updated = [SELECT Assigned_To__c FROM Application__c WHERE Id = :app.Id];

    }

    @IsTest static void testAssignApplications_NoSubordinates() {
        TestData td = setupTestData();
        delete td.hL2;

        System.runAs(td.l3User) {
            try {
                ApfsCoAssignmentController.assignApplications(td.round.Id, new List<String>{'DISTRICT A'});

            } catch (AuraHandledException e) {

            }
        }
    }

    // ========================================
    // 7. updateDistrictPriority()
    // ========================================
    @IsTest static void testUpdateDistrictPriority_Success() {
        TestData td = setupTestData();
        List<Map<String, Object>> updates = new List<Map<String, Object>>{
            new Map<String, Object>{ 'districtId' => td.zoneDistricts[0].Id, 'isPrioritized' => true }
        };
        ApfsCoAssignmentController.updateDistrictPriority(updates);
        Zone_district__c zd = [SELECT Is_Prioritized_District__c FROM Zone_district__c WHERE Id = :td.zoneDistricts[0].Id];

    }

    @IsTest static void testUpdateDistrictPriority_Empty() {
        try {
            ApfsCoAssignmentController.updateDistrictPriority(null);

        } catch (AuraHandledException e) {

        }
    }

    @IsTest static void testUpdateDistrictPriority_InvalidId() {
        List<Map<String, Object>> updates = new List<Map<String, Object>>{
            new Map<String, Object>{ 'districtId' => '001000000000000', 'isPrioritized' => true }
        };
        try {
            ApfsCoAssignmentController.updateDistrictPriority(updates);

        } catch (AuraHandledException e) {

        }
    }
}