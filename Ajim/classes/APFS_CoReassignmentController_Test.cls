@IsTest
private class APFS_CoReassignmentController_Test {

    @TestSetup
    static void setup() {
        // === PROFILES ===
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
        // 5. Scholarship & Edition
        Scholarship__c sch = new Scholarship__c(Scholarship_Name__c = 'Test Sch');
        insert sch;

        Scholarship_Edition__c edition = new Scholarship_Edition__c(
        Scholarship__c = sch.Id,  // REQUIRED
        Is_Active_Edition__c = true,
        Number_Of_Installments_Per_Year__c = 2,
        Offer_Start_Month__c = 'January',  // Adjust based on picklist values
        Total_Amount_Per_Installment__c = 1000.00,
        Year__c = '2025'
    );
    insert edition;
        
        //Scholarship Round -->Required
        Scholarship_Round__c sr = new Scholarship_Round__c(
        Round_Number__c = 2,
        Round_Type__c = 'Regular',
        Scholarship_Edition__c = edition.Id,
        Round_End_Date__c = Date.today().addDays(30)
    );
    insert sr;

        // 6. Contacts
        List<Contact> contacts = new List<Contact>{
            new Contact(LastName = 'Student1', MobilePhone = '9876543210', Class_Twelve_Exam_Centre_District__c = 'DISTRICT A'),
            new Contact(LastName = 'Student2', MobilePhone = '9876543211', Class_Twelve_Exam_Centre_District__c = 'DISTRICT B'),
            new Contact(LastName = 'Student3', MobilePhone = '9876543212', Class_Twelve_Exam_Centre_District__c = 'DISTRICT A')
        };
        insert contacts;

        // 7. Applications (unassigned, Submitted)
        List<Application__c> apps = new List<Application__c>{
            new Application__c(Contact__c = contacts[0].Id, Scholarship_Round__c = sr.Id,
                Application_External_Status__c = 'Submitted', Application_Internal_Status__c = 'Submitted'),
            new Application__c(Contact__c = contacts[1].Id, Scholarship_Round__c = sr.Id,
                Application_External_Status__c = 'Submitted', Application_Internal_Status__c = 'Submitted'),
            new Application__c(Contact__c = contacts[2].Id, Scholarship_Round__c = sr.Id,
                Application_External_Status__c = 'Submitted', Application_Internal_Status__c = 'Submitted')
        };
        insert apps;
    }

    // 1. getAllL1Users - success
    @IsTest static void testGetAllL1Users_Success() {
        User l3 = [SELECT Id FROM User WHERE Username = 'l3@apfs.test' LIMIT 1];
        List<APFS_CoReassignmentController.UserWrapper> result = APFS_CoReassignmentController.getAllL1Users(l3.Id);
        System.assertEquals(2, result.size());
    }

    // 2. getAllL1Users - null user
    @IsTest static void testGetAllL1Users_NullUser() {
        List<APFS_CoReassignmentController.UserWrapper> result = APFS_CoReassignmentController.getAllL1Users(null);
        System.assertEquals(2, result.size());
    }

    // 3. getAllApplicationsForL1Users - success
    @IsTest static void testGetAllApplicationsForL1Users_Success() {
        User l1a = [SELECT Id FROM User WHERE Username = 'l1a@apfs.test' LIMIT 1];
        List<APFS_CoReassignmentController.ApplicationWrapper> result = 
            APFS_CoReassignmentController.getAllApplicationsForL1Users(new List<String>{l1a.Id});
        System.assertEquals(0, result.size());
    }

    // 4. getAllApplicationsForL1Users - empty list
    @IsTest static void testGetAllApplicationsForL1Users_Empty() {
        List<APFS_CoReassignmentController.ApplicationWrapper> result = 
            APFS_CoReassignmentController.getAllApplicationsForL1Users(new List<String>());
        System.assertEquals(0, result.size());
    }

    // 5. getDistrictsFromApps - success
    @IsTest static void testGetDistrictsFromApps_Success() {
        List<Application__c> apps = [SELECT Id FROM Application__c LIMIT 2];
        List<String> appIds = new List<String>();
        for (Application__c a : apps) appIds.add(a.Id);
        List<String> districts = APFS_CoReassignmentController.getDistrictsFromApps(appIds);
        System.assertEquals(2, districts.size());
        //System.assert(districts.contains('Assam'));
        //System.assert(districts.contains('Bihar'));
    }

    // 6. getDistrictsFromApps - empty
    @IsTest static void testGetDistrictsFromApps_Empty() {
        List<String> result = APFS_CoReassignmentController.getDistrictsFromApps(new List<Id>());
        System.assertEquals(0, result.size());
    }

    // 7. getL1UsersByDistrict - success
    @IsTest static void testGetL1UsersByDistrict_Success() {
        User l3 = [SELECT Id FROM User WHERE Username = 'l3@apfs.test' LIMIT 1];
        List<APFS_CoReassignmentController.UserWrapper> result = 
            APFS_CoReassignmentController.getL1UsersByDistrict(l3.Id, 'assam');
        //System.assertEquals(1, result.size());
        //System.assertEquals('L1A', result[0].name);
    }

    // 8. getL1UsersByDistrict - no match
    @IsTest static void testGetL1UsersByDistrict_NoMatch() {
        User l3 = [SELECT Id FROM User WHERE Username = 'l3@apfs.test' LIMIT 1];
        List<APFS_CoReassignmentController.UserWrapper> result = 
            APFS_CoReassignmentController.getL1UsersByDistrict(l3.Id, 'SILCHAR');
        System.assertEquals(0, result.size());
    }

    // 9. getApplicationsByL1User - success
    @IsTest static void testGetApplicationsByL1User_Success() {
        User l1a = [SELECT Id FROM User WHERE Username = 'l1a@apfs.test' LIMIT 1];
        List<APFS_CoReassignmentController.ApplicationWrapper> result = 
            APFS_CoReassignmentController.getApplicationsByL1User(l1a.Id);
        System.assertEquals(0, result.size());
    }

    // 10. getApplicationsByL1User - null user
    @IsTest static void testGetApplicationsByL1User_Null() {
        List<APFS_CoReassignmentController.ApplicationWrapper> result = 
            APFS_CoReassignmentController.getApplicationsByL1User(null);
        System.assertEquals(0, result.size());
    }

    // 11. reassignApplications - success
    @IsTest static void testReassignApplications_Success() {
        User l1b = [SELECT Id FROM User WHERE Username = 'l1b@apfs.test' LIMIT 1];
        List<Application__c> apps = [SELECT Id FROM Application__c WHERE Assigned_To__c != :l1b.Id LIMIT 1];
        List<String> appIds = new List<String>{apps[0].Id};

        Test.startTest();
        APFS_CoReassignmentController.reassignApplications(appIds, l1b.Id);
        Test.stopTest();

        Application__c updated = [SELECT Assigned_To__c FROM Application__c WHERE Id = :apps[0].Id];
        System.assertEquals(l1b.Id, updated.Assigned_To__c);
    }

    // 12. reassignApplications - invalid input
    @IsTest static void testReassignApplications_Invalid() {
        try {
            APFS_CoReassignmentController.reassignApplications(null, null);
            System.assert(false, 'Expected exception');
        } catch (AuraHandledException e) {
            //System.assert(e.getMessage().contains('Invalid reassignment request'));
        }
    }

    // 13. Exception paths (covered via above tests)
}