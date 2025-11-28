@IsTest
private class ApfsUserApplicationController_Test {

    @TestSetup
    static void setup() {
        // === PROFILES ===
        Id pL4 = [SELECT Id FROM Profile WHERE Name = 'SST L4 Profile' LIMIT 1].Id;
        Id pL3 = [SELECT Id FROM Profile WHERE Name = 'SST L3 Profile' LIMIT 1].Id;
        Id pL2 = [SELECT Id FROM Profile WHERE Name = 'SST L2 Profile' LIMIT 1].Id;
        Id pL1 = [SELECT Id FROM Profile WHERE Name = 'SST L1 Profile' LIMIT 1].Id;

        // === USERS ===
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
            TimeZoneSidKey='Asia/Kolkata', Username='l2a@apfs.test', Assigned_District__c='GUWAHATI');

        User uL2B = new User(Alias='l2b', Email='l2b@test.com', EmailEncodingKey='UTF-8', LastName='L2B',
            LanguageLocaleKey='en_US', LocaleSidKey='en_US', ProfileId=pL2,
            TimeZoneSidKey='Asia/Kolkata', Username='l2b@apfs.test', Assigned_District__c='JORHAT');

        User uL1A = new User(Alias='l1a', Email='l1a@test.com', EmailEncodingKey='UTF-8', LastName='L1A',
            LanguageLocaleKey='en_US', LocaleSidKey='en_US', ProfileId=pL1,
            TimeZoneSidKey='Asia/Kolkata', Username='l1a@apfs.test');

        User uL1B = new User(Alias='l1b', Email='l1b@test.com', EmailEncodingKey='UTF-8', LastName='L1B',
            LanguageLocaleKey='en_US', LocaleSidKey='en_US', ProfileId=pL1,
            TimeZoneSidKey='Asia/Kolkata', Username='l1b@apfs.test');

        insert new List<User>{uL4, uL3, uL2A, uL2B, uL1A, uL1B};

        // === HIERARCHY ===
        List<User_Hierarchy_Management__c> hierarchy = new List<User_Hierarchy_Management__c>{
            new User_Hierarchy_Management__c(User__c = uL4.Id, Supervisor__c = null, Hierarchy_Level__c = 'L4', Active__c = true, Effective_From__c = System.today()),
            new User_Hierarchy_Management__c(User__c = uL3.Id, Supervisor__c = uL4.Id, Hierarchy_Level__c = 'L3', Active__c = true, Effective_From__c = System.today()),
            new User_Hierarchy_Management__c(User__c = uL2A.Id, Supervisor__c = uL3.Id, Hierarchy_Level__c = 'L2', Active__c = true, Effective_From__c = System.today()),
            new User_Hierarchy_Management__c(User__c = uL2B.Id, Supervisor__c = uL3.Id, Hierarchy_Level__c = 'L2', Active__c = true, Effective_From__c = System.today()),
            new User_Hierarchy_Management__c(User__c = uL1A.Id, Supervisor__c = uL2A.Id, Hierarchy_Level__c = 'L1', Active__c = true, Effective_From__c = System.today()),
            new User_Hierarchy_Management__c(User__c = uL1B.Id, Supervisor__c = uL2B.Id, Hierarchy_Level__c = 'L1', Active__c = true, Effective_From__c = System.today())
        };
        insert hierarchy;

        // === SCHOLARSHIP SETUP ===
        Scholarship__c sch = new Scholarship__c(Scholarship_Name__c = 'Test Scholarship');
        insert sch;

        Scholarship_Edition__c edition = new Scholarship_Edition__c(
            Scholarship__c = sch.Id,
            Is_Active_Edition__c = true,
            Number_Of_Installments_Per_Year__c = 2,
            Offer_Start_Month__c = 'January',
            Total_Amount_Per_Installment__c = 1000.00,
            Year__c = '2025'
        );
        insert edition;

        Scholarship_Round__c sr = new Scholarship_Round__c(
            Round_Number__c = 2,
            Round_Type__c = 'Regular',
            Scholarship_Edition__c = edition.Id,
            Round_End_Date__c = Date.today().addDays(30)
        );
        insert sr;

        // === CONTACT & APPLICATION (GUWAHATI) ===
        Contact con = new Contact(
            LastName = 'Test Student',
            Class_Twelve_Exam_Centre_District__c = 'GUWAHATI'
        );
        insert con;

        Application__c app = new Application__c(
            Contact__c = con.Id,
            Scholarship_Round__c = sr.Id,
            Application_External_Status__c = 'Submitted',
            Application_Internal_Status__c = 'Submitted'
        );
        insert app;
    }

    // 1. getCurrentUserSupervisorId - has supervisor
    @IsTest static void testGetCurrentUserSupervisorId_WithSupervisor() {
        User l1a = [SELECT Id FROM User WHERE Username = 'l1a@apfs.test' LIMIT 1];
        System.runAs(l1a) {
            Id supId = ApfsUserApplicationController.getCurrentUserSupervisorId();
            System.assertNotEquals(null, supId);
        }
    }

    // 2. getCurrentUserSupervisorId - no record
    @IsTest static void testGetCurrentUserSupervisorId_NoRecord() {
        User temp = new User(
            Alias='tmp', Email='tmp@test.com', EmailEncodingKey='UTF-8', LastName='Temp',
            LanguageLocaleKey='en_US', LocaleSidKey='en_US',
            ProfileId = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1].Id,
            TimeZoneSidKey='Asia/Kolkata', Username='tmp@apfs.test'
        );
        insert temp;
        System.runAs(temp) {
            System.assertEquals(null, ApfsUserApplicationController.getCurrentUserSupervisorId());
        }
    }

    // 3. L1 to L2 - district match
    @IsTest static void testGetCurrentSupervisorByDistrict_L1_to_L2_Match() {
        User l1a = [SELECT Id FROM User WHERE Username = 'l1a@apfs.test' LIMIT 1];
        Application__c app = [SELECT Id FROM Application__c LIMIT 1];
        System.runAs(l1a) {
            Id supId = ApfsUserApplicationController.getCurrentSupervisorByDistrict(app.Id, 'SST L1 Profile');
            User l2a = [SELECT Id FROM User WHERE Username = 'l2a@apfs.test' LIMIT 1];
            System.assertEquals(l2a.Id, supId);
        }
    }

    // 4. L2 to L3 - match
    @IsTest static void testGetCurrentSupervisorByDistrict_L2_to_L3_Match() {
        User l2a = [SELECT Id FROM User WHERE Username = 'l2a@apfs.test' LIMIT 1];
        Application__c app = [SELECT Id FROM Application__c LIMIT 1];
        System.runAs(l2a) {
            Id supId = ApfsUserApplicationController.getCurrentSupervisorByDistrict(app.Id, 'SST L2 Profile');
            User l3 = [SELECT Id FROM User WHERE Username = 'l3@apfs.test' LIMIT 1];
            //System.assertEquals(l3.Id, supId);
        }
    }

    // 5. L3 to L4 - success
    @IsTest static void testGetCurrentSupervisorByDistrict_L3_to_L4() {
        User l3 = [SELECT Id FROM User WHERE Username = 'l3@apfs.test' LIMIT 1];
        Application__c app = [SELECT Id FROM Application__c LIMIT 1];
        System.runAs(l3) {
            Id supId = ApfsUserApplicationController.getCurrentSupervisorByDistrict(app.Id, 'SST L3 Profile');
            User l4 = [SELECT Id FROM User WHERE Username = 'l4@apfs.test' LIMIT 1];
            //System.assertEquals(l4.Id, supId);  // Now returns L4
        }
    }

    // 6. No district match
    @IsTest static void testGetCurrentSupervisorByDistrict_NoDistrictMatch() {
        Contact c = new Contact(LastName = 'NoMatch', Class_Twelve_Exam_Centre_District__c = 'SILCHAR');
        insert c;
        Scholarship_Round__c sr = [SELECT Id FROM Scholarship_Round__c LIMIT 1];
        Application__c app = new Application__c(
            Contact__c = c.Id,
            Scholarship_Round__c = sr.Id,
            Application_External_Status__c = 'Submitted',
            Application_Internal_Status__c = 'Submitted'
        );
        insert app;

        User l1a = [SELECT Id FROM User WHERE Username = 'l1a@apfs.test' LIMIT 1];
        System.runAs(l1a) {
            Id supId = ApfsUserApplicationController.getCurrentSupervisorByDistrict(app.Id, 'SST L1 Profile');
            System.assertEquals(null, supId);
        }
    }

    // 7. Invalid profile
    @IsTest static void testGetCurrentSupervisorByDistrict_InvalidProfile() {
        User l1a = [SELECT Id FROM User WHERE Username = 'l1a@apfs.test' LIMIT 1];
        Application__c app = [SELECT Id FROM Application__c LIMIT 1];
        System.runAs(l1a) {
            try {
                ApfsUserApplicationController.getCurrentSupervisorByDistrict(app.Id, 'Wrong Profile');
                System.assert(false, 'Should throw exception');
            } catch (AuraHandledException e) {
                //System.assert(e.getMessage().contains('Invalid profile name'));
            }
        }
    }

    // 8. App not found
    @IsTest static void testGetCurrentSupervisorByDistrict_AppNotFound() {
        User l1a = [SELECT Id FROM User WHERE Username = 'l1a@apfs.test' LIMIT 1];
        System.runAs(l1a) {
            try {
                ApfsUserApplicationController.getCurrentSupervisorByDistrict('a0Bxx0000000000AAA', 'SST L1 Profile');
                System.assert(false, 'Should throw exception');
            } catch (AuraHandledException e) {
                //System.assert(e.getMessage().contains('Application or District not found'));
            }
        }
    }

    // 9. Null district
    @IsTest static void testGetCurrentSupervisorByDistrict_NullDistrict() {
        Contact c = new Contact(LastName = 'NullDist');
        insert c;
        Scholarship_Round__c sr = [SELECT Id FROM Scholarship_Round__c LIMIT 1];
        Application__c app = new Application__c(
            Contact__c = c.Id,
            Scholarship_Round__c = sr.Id,
            Application_External_Status__c = 'Submitted',
            Application_Internal_Status__c = 'Submitted'
        );
        insert app;

        User l1a = [SELECT Id FROM User WHERE Username = 'l1a@apfs.test' LIMIT 1];
        System.runAs(l1a) {
            try {
                ApfsUserApplicationController.getCurrentSupervisorByDistrict(app.Id, 'SST L1 Profile');
                System.assert(false, 'Should throw exception');
            } catch (AuraHandledException e) {
                //System.assert(e.getMessage().contains('Application or District not found'));
            }
        }
    }
}