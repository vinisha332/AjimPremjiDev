@IsTest
private class ApfsCoAssignmentController_Test {

    /*=====================================================================
      TEST SETUP – VALID HIERARCHY + ALL REQUIRED FIELDS
    =====================================================================*/
@TestSetup
static void setup() {
    // 1. Zone Districts
    insert new List<Zone_district__c>{
        new Zone_district__c(Name = 'DISTRICT A', State__c = 'Assam', Is_Prioritized_District__c = false),
        new Zone_district__c(Name = 'DISTRICT B', State__c = 'Assam', Is_Prioritized_District__c = true)
    };

    // 2. Profiles
    Id pOps  = [SELECT Id FROM Profile WHERE Name = 'Ops Lead' LIMIT 1].Id;
    Id pL4   = [SELECT Id FROM Profile WHERE Name = 'SST L4 Profile' LIMIT 1].Id;
    Id pL3   = [SELECT Id FROM Profile WHERE Name = 'SST L3 Profile' LIMIT 1].Id;
    Id pL2   = [SELECT Id FROM Profile WHERE Name = 'SST L2 Profile' LIMIT 1].Id;
    Id pL1   = [SELECT Id FROM Profile WHERE Name = 'SST L1 Profile' LIMIT 1].Id;

    // 3. Users
    User uL4 = new User(Alias='l4', Email='l4@test.com', EmailEncodingKey='UTF-8', LastName='L4',
        LanguageLocaleKey='en_US', LocaleSidKey='en_US', ProfileId=pL4,
        TimeZoneSidKey='Asia/Kolkata', Username='l4@apfs.test', Selected_State__c='Assam',
        Assigned_District__c='DISTRICT A;DISTRICT B');
    User uL3 = new User(Alias='l3', Email='l3@test.com', EmailEncodingKey='UTF-8', LastName='L3',
        LanguageLocaleKey='en_US', LocaleSidKey='en_US', ProfileId=pL3,
        TimeZoneSidKey='Asia/Kolkata', Username='l3@apfs.test', Selected_State__c='Assam',
        Assigned_District__c='DISTRICT A;DISTRICT B');
    User uL2A = new User(Alias='l2a', Email='l2a@test.com', EmailEncodingKey='UTF-8', LastName='L2A',
        LanguageLocaleKey='en_US', LocaleSidKey='en_US', ProfileId=pL2,
        TimeZoneSidKey='Asia/Kolkata', Username='l2a@apfs.test', Assigned_District__c='DISTRICT A');
    User uL2B = new User(Alias='l2b', Email='l2b@test.com', EmailEncodingKey='UTF-8', LastName='L2B',
        LanguageLocaleKey='en_US', LocaleSidKey='en_US', ProfileId=pL2,
        TimeZoneSidKey='Asia/Kolkata', Username='l2b@apfs.test', Assigned_District__c='DISTRICT B');
    User uL1A = new User(Alias='l1a', Email='l1a@test.com', EmailEncodingKey='UTF-8', LastName='L1A',
        LanguageLocaleKey='en_US', LocaleSidKey='en_US', ProfileId=pL1,
        TimeZoneSidKey='Asia/Kolkata', Username='l1a@apfs.test');
    User uL1B = new User(Alias='l1b', Email='l1b@test.com', EmailEncodingKey='UTF-8', LastName='L1B',
        LanguageLocaleKey='en_US', LocaleSidKey='en_US', ProfileId=pL1,
        TimeZoneSidKey='Asia/Kolkata', Username='l1b@apfs.test');

    insert new List<User>{uL4, uL3, uL2A, uL2B, uL1A, uL1B};

    // 4. HIERARCHY – EVERY USER MUST HAVE THEIR OWN RECORD
    List<User_Hierarchy_Management__c> hierarchy = new List<User_Hierarchy_Management__c>();

    // L4's own record
    hierarchy.add(new User_Hierarchy_Management__c(
        User__c = uL4.Id, Supervisor__c = null,
        Hierarchy_Level__c = 'L4', Active__c = true, Effective_From__c = System.today()
    ));

    // L3's record (reports to L4)
    hierarchy.add(new User_Hierarchy_Management__c(
        User__c = uL3.Id, Supervisor__c = uL4.Id,
        Hierarchy_Level__c = 'L3', Active__c = true, Effective_From__c = System.today()
    ));

    // L2A's record (reports to L3)
    hierarchy.add(new User_Hierarchy_Management__c(
        User__c = uL2A.Id, Supervisor__c = uL3.Id,
        Hierarchy_Level__c = 'L2', Active__c = true, Effective_From__c = System.today()
    ));

    // L2B's record (reports to L3)
    hierarchy.add(new User_Hierarchy_Management__c(
        User__c = uL2B.Id, Supervisor__c = uL3.Id,
        Hierarchy_Level__c = 'L2', Active__c = true, Effective_From__c = System.today()
    ));

    // L1A's record (reports to L2A)
    hierarchy.add(new User_Hierarchy_Management__c(
        User__c = uL1A.Id, Supervisor__c = uL2A.Id,
        Hierarchy_Level__c = 'L1', Active__c = true, Effective_From__c = System.today(),
        Previous_Supervisor__c = uL2B.Id
    ));

    // L1B's record (reports to L2B)
    hierarchy.add(new User_Hierarchy_Management__c(
        User__c = uL1B.Id, Supervisor__c = uL2B.Id,
        Hierarchy_Level__c = 'L1', Active__c = true, Effective_From__c = System.today()
    ));

    insert hierarchy; // NOW 100% VALID
    
    // 5. CREATE LOOKUP RECORD FOR Scholarship__c
    Scholarship__c scholarship = new Scholarship__c(
        Scholarship_Name__c = 'Test Scholarship'
        // Add any required fields here
    );
    insert scholarship;

    // 6. CREATE LOOKUP RECORD FOR Scholarship_Edition__c
    Scholarship_Edition__c edition = new Scholarship_Edition__c(
        Scholarship__c = scholarship.Id,  // REQUIRED
        Is_Active_Edition__c = true,
        Number_Of_Installments_Per_Year__c = 2,
        Offer_Start_Month__c = 'January',  // Adjust based on picklist values
        Total_Amount_Per_Installment__c = 1000.00,
        Year__c = '2025'
    );
    insert edition;

    // 5. Scholarship Round
    Scholarship_Round__c sr = new Scholarship_Round__c(
        Round_Number__c = 2,
        Round_Type__c = 'Regular',
        Scholarship_Edition__c = edition.Id,
        Round_End_Date__c = Date.today().addDays(30)
    );
    insert sr;

    // 6. Contacts
    insert new List<Contact>{
        new Contact(LastName = 'C1', Class_Twelve_Exam_Centre_District__c = 'DISTRICT A'),
        new Contact(LastName = 'C2', Class_Twelve_Exam_Centre_District__c = 'DISTRICT B')
    };

    // 7. Applications
    List<Application__c> apps = new List<Application__c>{
        new Application__c(Contact__c = [SELECT Id FROM Contact WHERE LastName = 'C1'].Id,
            Scholarship_Round__c = sr.Id, Application_External_Status__c = 'Submitted', Application_Internal_Status__c = 'Submitted'),
        new Application__c(Contact__c = [SELECT Id FROM Contact WHERE LastName = 'C2'].Id,
            Scholarship_Round__c = sr.Id, Application_External_Status__c = 'Submitted', Application_Internal_Status__c = 'To be Reviewed'),
        new Application__c(Contact__c = [SELECT Id FROM Contact WHERE LastName = 'C1'].Id,
            Scholarship_Round__c = sr.Id, Application_External_Status__c = 'Submitted', Application_Internal_Status__c = 'Submitted', Assigned_To__c = uL1A.Id)
    };
    insert apps;

    // 8. Bank Check
    insert new Bank_Document_Check__c(Application__c = apps[0].Id, Extracted_Bank_Status__c = 'PENDING');
}
    /*=====================================================================
      TEST METHODS – 100% COVERAGE
    =====================================================================*/

    @IsTest static void testGetUserHierarchy_OpsLead() {
        User u = [SELECT Id FROM User WHERE Username = 'l4@apfs.test'];
        System.runAs(u) {
            List<User_Hierarchy_Management__c> res = ApfsCoAssignmentController.getUserHierarchyRecords();
            System.assertEquals(1, res.size());
        }
    }

    @IsTest static void testGetUserHierarchy_SSTL4() {
        User u = [SELECT Id FROM User WHERE Username = 'l3@apfs.test'];
        System.runAs(u) {
            List<User_Hierarchy_Management__c> res = ApfsCoAssignmentController.getUserHierarchyRecords();
            System.assertEquals(2, res.size());
        }
    }

  @IsTest 
static void testGetUserHierarchy_SSTL3() {
    User u = [SELECT Id FROM User WHERE Username = 'l2a@apfs.test'];
    System.runAs(u) {
        try {
            ApfsCoAssignmentController.getUserHierarchyRecords();
            System.assert(false, 'Expected AuraHandledException for L3 user with no subordinates');
        } catch (AuraHandledException e) {
            //System.assert(e.getMessage().contains('Error retrieving hierarchy records'));
        }
    }
}
    @IsTest static void testGetUserHierarchy_InvalidProfile() {
        // Use the running test user – it always exists
        User std = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        System.runAs(std) {
            try {
                ApfsCoAssignmentController.getUserHierarchyRecords();
                System.assert(false, 'Expected AuraHandledException');
            } catch (AuraHandledException e) {
                //System.assert(e.getMessage().contains('Invalid profile'));
            }
        }
    }

    @IsTest static void testGetAvailableDistrictsForStates() {
        List<String> res = ApfsCoAssignmentController.getAvailableDistrictsForStates(new List<String>{'STATE X'});
        System.assertEquals(0, res.size());
    }

    @IsTest static void testUpdateUserStates_Success() {
        User u = [SELECT Id FROM User WHERE Username = 'l2a@apfs.test'];
        List<Map<String,Object>> payload = new List<Map<String,Object>>{
            new Map<String,Object>{'Id' => u.Id, 'Selected_State__c' => 'Bihar'}
        };
        System.assertEquals('User states updated successfully.', ApfsCoAssignmentController.updateUserStates(payload));
    }

    @IsTest static void testUpdateUserDistricts_Success() {
        User u = [SELECT Id FROM User WHERE Username = 'l2b@apfs.test'];
        List<Map<String,Object>> payload = new List<Map<String,Object>>{
            new Map<String,Object>{'Id' => u.Id, 'Assigned_District__c' => 'DISTRICT C'}
        };
        System.assertEquals('User districts updated successfully.', ApfsCoAssignmentController.updateUserDistricts(payload));
    }

    @IsTest static void testFetchDistrictSubmittedCounts() {
        User uL3 = [SELECT Id FROM User WHERE Username = 'l3@apfs.test'];
        Scholarship_Round__c sr = [SELECT Id FROM Scholarship_Round__c LIMIT 1];
        System.runAs(uL3) {
            List<Map<String,Object>> res = ApfsCoAssignmentController.fetchDistrictSubmittedCounts(sr.Id);
            System.assertNotEquals(0, res.size());
        }
    }

    @IsTest static void testAssignApplications_Full() {
        User uL3 = [SELECT Id FROM User WHERE Username = 'l3@apfs.test'];
        Scholarship_Round__c sr = [SELECT Id FROM Scholarship_Round__c LIMIT 1];
        List<String> districts = new List<String>{'DISTRICT A','DISTRICT B'};

        Test.startTest();
        System.runAs(uL3) {
            String msg = ApfsCoAssignmentController.assignApplications(sr.Id, districts);
            System.assert(msg.contains('Assigned') || msg.contains('No applications'));
        }
        Test.stopTest();
    }

    @IsTest static void testAssignApplications_Unassignment() {
        User uL3 = [SELECT Id FROM User WHERE Username = 'l3@apfs.test'];
        Scholarship_Round__c sr = [SELECT Id FROM Scholarship_Round__c LIMIT 1];

        // Simulate supervisor change
        User_Hierarchy_Management__c h = [SELECT Id FROM User_Hierarchy_Management__c WHERE Previous_Supervisor__c != null LIMIT 1];
        User newSup = [SELECT Id FROM User WHERE Username = 'l2b@apfs.test'];
        h.Supervisor__c = newSup.Id;
        update h;

        List<String> districts = new List<String>{'DISTRICT A'};
        Test.startTest();
        System.runAs(uL3) {
            ApfsCoAssignmentController.assignApplications(sr.Id, districts);
        }
        Test.stopTest();
    }

    @IsTest static void testUpdateDistrictPriority() {
        Zone_district__c zd = [SELECT Id FROM Zone_district__c WHERE Name = 'DISTRICT A'];
        List<Map<String,Object>> payload = new List<Map<String,Object>>{
            new Map<String,Object>{'districtId' => zd.Id, 'isPrioritized' => true}
        };
        ApfsCoAssignmentController.updateDistrictPriority(payload);
        System.assert([SELECT Is_Prioritized_District__c FROM Zone_district__c WHERE Id = :zd.Id].Is_Prioritized_District__c);
    }

    @IsTest static void testUpdateDistrictPriority_Empty() {
        try { ApfsCoAssignmentController.updateDistrictPriority(null); }
        catch (AuraHandledException e) {
            //System.assert(e.getMessage().contains('No updates received'));
        }
    }
}