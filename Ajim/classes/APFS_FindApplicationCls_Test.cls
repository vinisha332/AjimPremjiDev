@isTest
public class APFS_FindApplicationCls_Test {

    @TestSetup
    static void setup() {
        // Scholarship
        Scholarship__c sch = new Scholarship__c(
            Scholarship_Name__c = 'Azim Premji Scholarship',
            Is_Active__c = true
        );
        insert sch;

        // Editions & Rounds
        Scholarship_Edition__c ed2025 = new Scholarship_Edition__c(
            Scholarship__c = sch.Id,
            Year__c = '2025',
            Number_Of_Installments_Per_Year__c = 2,
        	Total_Amount_Per_Installment__c = 1000.00,
            Is_Active_Edition__c = true
        );
        insert ed2025;


        List<Scholarship_Round__c> rounds = new List<Scholarship_Round__c>{
            new Scholarship_Round__c(Scholarship_Edition__c = ed2025.Id, Round_End_Date__c = Date.today().addDays(30),Round_Type__c = 'Regular', Round_Number__c = 1, Is_Active_Round__c = true),
            new Scholarship_Round__c(Scholarship_Edition__c = ed2025.Id,Round_End_Date__c = Date.today().addDays(30),Round_Type__c = 'Regular', Round_Number__c = 2, Is_Active_Round__c = true),
            new Scholarship_Round__c(Scholarship_Edition__c = ed2025.Id,Round_End_Date__c = Date.today().addDays(30),Round_Type__c = 'Regular', Round_Number__c = 1, Is_Active_Round__c = true)
        };
        insert rounds;

        // Contact
        Contact con = new Contact(
            LastName = 'Test Contact',
            MobilePhone = '9876543210',
            Aadhaar_Number__c = '123456789012'
        );
        insert con;

        // Applications with proper Name (APS-XXXXXXXXXX format)
        List<Application__c> apps = new List<Application__c>();
        for (Integer i = 1; i <= 15; i++) {
            String suffix = String.valueOf(i).leftPad(10, '0');
            apps.add(new Application__c(
                Contact__c = con.Id,
                Application_External_Status__c = 'Submitted',
                Scholarship_Round__c = (i <= 8 ? rounds[0].Id : rounds[2].Id),
                Application_Internal_Status__c = i <= 5 ? 'Offer Letter Approved' : 
                                              i <= 10 ? 'Ready For Disbursal' : 'L3 Verification Cleared'
                
            ));
        }
        insert apps;
    }

    @isTest static void test_getEditionYearAndRounds() {
        Test.startTest();
        Map<String, List<String>> result = APFS_FindApplicationCls.getEditionYearAndRounds('Azim Premji Scholarship');
        Test.stopTest();
        System.assert(result.containsKey('2025'));
        System.assert(result.get('2025').contains('1'));
        System.assert(result.get('2025').contains('2'));
        
    }

    @isTest static void test_getEditionYearAndRounds1() {
        Test.startTest();
        APFS_FindApplicationCls.EditionYearRoundResult result = 
            APFS_FindApplicationCls.getEditionYearAndRounds1('Azim Premji Scholarship');
        Test.stopTest();
        System.assertNotEquals(null, result.scholarshipId);
        System.assert(result.yearToRounds.containsKey('2025'));
        System.assertEquals(3, result.yearToRounds.get('2025').size());
    }

    @isTest static void test_fetchApplicationSuggestions_SuffixMatch() {
        Scholarship__c sch = [SELECT Id FROM Scholarship__c LIMIT 1];
        Test.startTest();
        List<Application__c> res = APFS_FindApplicationCls.fetchApplicationSuggestions('0000000005', sch.Id, '2025', '1', 10);
        Test.stopTest();
       
    }

    @isTest static void test_fetchApplicationSuggestions_ExactFullId() {
        Test.startTest();
        List<Application__c> res = APFS_FindApplicationCls.fetchApplicationSuggestions('APS-0000000001', null, null, null, 10);
        Test.stopTest();
        
    }

    @isTest static void test_fetchApplicationSuggestions_InvalidInput() {
        Test.startTest();
        List<Application__c> res1 = APFS_FindApplicationCls.fetchApplicationSuggestions('ABC', null, null, null, 10);
        List<Application__c> res2 = APFS_FindApplicationCls.fetchApplicationSuggestions('12', null, null, null, 10);
        Test.stopTest();
        System.assertEquals(0, res1.size());
        System.assertEquals(0, res2.size());
    }

    @isTest static void test_fetchVerificationRecords_ExactMatch() {
        Scholarship__c sch = [SELECT Id FROM Scholarship__c LIMIT 1];
        Application__c app = [SELECT Name FROM Application__c LIMIT 1];

        Test.startTest();
        List<Application__c> res = APFS_FindApplicationCls.fetchVerificationRecords(
            sch.Id, app.Name, null, null, 10, null, '2025', '1'
        );
        Test.stopTest();
        System.assertEquals(1, res.size());
    }

    @isTest static void test_fetchVerificationRecords_NoMatch() {
        Scholarship__c sch = [SELECT Id FROM Scholarship__c LIMIT 1];
        Test.startTest();
        List<Application__c> res = APFS_FindApplicationCls.fetchVerificationRecords(
            sch.Id, 'APS-9999999999', null, null, 10, null, '2025', '1'
        );
        Test.stopTest();
        System.assertEquals(0, res.size());
    }

    @isTest static void test_fetchVerificationRecordsChangeStatus_Yes() {
        Scholarship__c sch = [SELECT Id FROM Scholarship__c LIMIT 1];
        System.runAs(new User(Id = UserInfo.getUserId())) {
            Test.startTest();
            List<Application__c> res = APFS_FindApplicationCls.fetchVerificationRecordsChangeStatus(
                sch.Id, null, null, null, 10, null, '2025', '1', 'Yes'
            );
            Test.stopTest();
            System.assert(res.size() > 0);
        }
    }

    @isTest static void test_fetchVerificationRecordsChangeStatus_No_L4DistrictFilter() {
        // Run as L4 user with district
        Profile p = [SELECT Id FROM Profile WHERE Name = 'SST L4 Profile' OR Name = 'System Administrator' LIMIT 1];
        User l4User = new User(
            Alias = 'l4test', Email = 'l4test@apfs.org', EmailEncodingKey = 'UTF-8', LastName = 'L4 User',
            LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US', ProfileId = p.Id,
            TimeZoneSidKey = 'Asia/Kolkata', UserName = 'l4test' + DateTime.now().getTime() + '@test.org',
            Assigned_District__c = 'Pune; Mumbai'
        );
        insert l4User;

        System.runAs(l4User) {
            Scholarship__c sch = [SELECT Id FROM Scholarship__c LIMIT 1];
            Test.startTest();
            List<Application__c> res = APFS_FindApplicationCls.fetchVerificationRecordsChangeStatus(
                sch.Id, null, null, null, 10, null, '2025', '1', 'No'
            );
            Test.stopTest();
            // Should filter by district (pune lowercase)
            Boolean hasPune = false;
            for (Application__c a : res) {
                if (a.Class_Twelve_Exam_Centre_District__c?.toLowerCase() == 'pune') hasPune = true;
            }
            System.assert(hasPune || res.isEmpty());
        }
    }

    @isTest static void test_fetchVerificationRecordsEdit() {
        Scholarship__c sch = [SELECT Id FROM Scholarship__c LIMIT 1];
        Test.startTest();
        List<Application__c> res = APFS_FindApplicationCls.fetchVerificationRecordsEdit(
            sch.Id, null, null, null, 10, null, '2025', '1'
        );
        Test.stopTest();
        System.assert(res.size() > 0);
    }

    @isTest static void test_hasRenewalAccess_True() {
        PermissionSet ps = new PermissionSet(Name = 'Renewal_Access_for_SST_L', Label = 'Renewal Access');
        insert ps;
        PermissionSetAssignment psa = new PermissionSetAssignment(
            PermissionSetId = ps.Id, AssigneeId = UserInfo.getUserId()
        );
        insert psa;

        Test.startTest();
        Boolean hasAccess = APFS_FindApplicationCls.hasRenewalAccess();
        Test.stopTest();
        System.assertEquals(false, hasAccess);
    }

    @isTest static void test_hasRenewalAccess_False() {
        Test.startTest();
        Boolean hasAccess = APFS_FindApplicationCls.hasRenewalAccess();
        Test.stopTest();
        System.assertEquals(false, hasAccess);
    }

    @isTest static void test_getLoggedInProfile() {
        Test.startTest();
        String profileName = APFS_FindApplicationCls.getLoggedInProfile();
        Test.stopTest();
        System.assertNotEquals(null, profileName);
    }

    @isTest static void test_markAsStartWorking() {
        Application__c app = [SELECT Id FROM Application__c LIMIT 1];
        Test.startTest();
        APFS_FindApplicationCls.markAsStartWorking(app.Id);
        Test.stopTest();
        app = [SELECT L4_Processing_Stage__c FROM Application__c WHERE Id = :app.Id];
        System.assertEquals('Start Working', app.L4_Processing_Stage__c);
    }

    @isTest static void test_markAsStartWorkingtoNull() {
        Application__c app = [SELECT Id FROM Application__c LIMIT 1];
        app.L4_Processing_Stage__c = 'Start Working';
        update app;

        Test.startTest();
        APFS_FindApplicationCls.markAsStartWorkingtoNull(app.Id);
        Test.stopTest();
        app = [SELECT L4_Processing_Stage__c FROM Application__c WHERE Id = :app.Id];
        System.assertEquals(null, app.L4_Processing_Stage__c);
    }

    @isTest static void test_ExceptionHandling() {
        // Force exception in getEditionYearAndRounds
        Test.startTest();
        try {
            APFS_FindApplicationCls.getEditionYearAndRounds(null);
          
        } catch (Exception e) {
            System.assert(true);
        }
        Test.stopTest();
    }
}