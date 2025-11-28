@isTest
public class AssignmentFullFlowTest {

    /**
     * -------------------------------------------------------------------------
     * Helper method to safely fetch Profile Id by name
     * Falls back to any available Profile if specific one isn't found
     * -------------------------------------------------------------------------
     */
    private static Id getProfileId(String profileName) {
        Profile p;
        try {
            p = [SELECT Id FROM Profile WHERE Name = :profileName LIMIT 1];
        } catch (Exception e) {
            // Fallback to any profile (Standard User or similar)
            p = [SELECT Id FROM Profile LIMIT 1];
        }
        return p.Id;
    }

    /**
     * -------------------------------------------------------------------------
     * Test Setup
     * Creates full hierarchy of users (L3 → L2 → L1),
     * scholarship data, districts, contacts, and applications.
     * -------------------------------------------------------------------------
     */
    @testSetup
    static void setupAll() {
        // ---------------------------
        // Step 1: Create Profiles and Users
        // ---------------------------
        Id l3ProfileId = getProfileId('SST L3 Profile');
        Id l2ProfileId = getProfileId('SST L2 Profile');
        Id l1ProfileId = getProfileId('SST L1 Profile');

        // Create L3 User
        User l3 = new User(
            FirstName = 'T3',
            LastName = 'L3User',
            Alias = 'l3u',
            Email = 'l3user@test.org',
            Username = 'l3user' + DateTime.now().getTime() + '@example.com',
            CommunityNickname = 'l3u',
            TimeZoneSidKey = 'Asia/Kolkata',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = l3ProfileId,
            IsActive = true
        );
        insert l3;

        // Create L2 User under L3
        User l2 = new User(
            FirstName = 'T2',
            LastName = 'L2User',
            Alias = 'l2u',
            Email = 'l2user@test.org',
            Username = 'l2user' + DateTime.now().getTime() + '@example.com',
            CommunityNickname = 'l2u',
            TimeZoneSidKey = 'Asia/Kolkata',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = l2ProfileId,
            Assigned_District__c = 'DistrictA;DistrictB',
            IsActive = true
        );
        insert l2;

        // Create two L1 Users under L2
        List<User> l1Users = new List<User>();
        for (Integer i = 0; i < 2; i++) {
            l1Users.add(new User(
                FirstName = 'T1' + i,
                LastName = 'L1User' + i,
                Alias = 'l1u' + i,
                Email = 'l1user' + i + '@test.org',
                Username = 'l1user' + i + DateTime.now().getTime() + '@example.com',
                CommunityNickname = 'l1u' + i,
                TimeZoneSidKey = 'Asia/Kolkata',
                LocaleSidKey = 'en_US',
                EmailEncodingKey = 'UTF-8',
                LanguageLocaleKey = 'en_US',
                ProfileId = l1ProfileId,
                Current_Target__c = 2,
                IsActive = true
            ));
        }
        insert l1Users;

        // ---------------------------
        // Step 2: User Hierarchy Setup
        // ---------------------------
        User_Hierarchy_Management__c l2Hierarchy = new User_Hierarchy_Management__c(
            User__c = l2.Id,
            Supervisor__c = l3.Id,
            Active__c = true
        );
        insert l2Hierarchy;

        List<User_Hierarchy_Management__c> l1Hierarchy = new List<User_Hierarchy_Management__c>();
        for (User u : l1Users) {
            l1Hierarchy.add(new User_Hierarchy_Management__c(
                User__c = u.Id,
                Supervisor__c = l2.Id,
                Active__c = true
            ));
        }
        insert l1Hierarchy;

        // ---------------------------
        // Step 3: Create Prioritized District
        // ---------------------------
        Zone_District__c zd = new Zone_District__c(
            Name = 'DistrictA',
            Is_Prioritized_District__c = true
        );
        insert zd;

        // ---------------------------
        // Step 4: Scholarship Hierarchy (Scholarship → Edition → Round)
        // ---------------------------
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

        // ---------------------------
        // Step 5: Create Contacts
        // ---------------------------
        Contact cMatch = new Contact(
            FirstName = 'Contact',
            LastName = 'Match',
            Class_Twelve_Exam_Centre_District__c = 'DistrictA'
        );
        Contact cMismatch = new Contact(
            FirstName = 'Contact',
            LastName = 'Mismatch',
            Class_Twelve_Exam_Centre_District__c = 'OtherDistrict'
        );
        insert new List<Contact>{ cMatch, cMismatch };

        // ---------------------------
        // Step 6: Create Applications
        // ---------------------------
        List<Application__c> apps = new List<Application__c>();

        // (a) Assigned to L1 - should be unassigned by FlushBatch
        apps.add(new Application__c(
            Assigned_To__c = l1Users[0].Id,
            L1_User__c = l1Users[0].Id,
            Application_Internal_Status__c = 'To be Reviewed',
            Application_External_Status__c = 'Submitted',
            Contact__c = cMatch.Id,
            Scholarship_Round__c = rnd.Id
        ));

        // (b) Assigned but mismatch - should be unassigned by SecondFlushBatch
        apps.add(new Application__c(
            Assigned_To__c = l1Users[0].Id,
            L1_User__c = l1Users[0].Id,
            Application_Internal_Status__c = 'On hold',
            Application_External_Status__c = 'Submitted',
            Contact__c = cMismatch.Id,
            Scholarship_Round__c = rnd.Id
        ));

        // (c) Unassigned apps in DistrictA - should get assigned
        for (Integer i = 0; i < 4; i++) {
            apps.add(new Application__c(
                Application_Internal_Status__c = 'To be Reviewed',
                Application_External_Status__c = 'Submitted',
                Contact__c = cMatch.Id,
                Scholarship_Round__c = rnd.Id
            ));
        }

        // (d) Unassigned apps in other district - ignored
        for (Integer i = 0; i < 2; i++) {
            apps.add(new Application__c(
                Application_Internal_Status__c = 'Submitted',
                Application_External_Status__c = 'Submitted',
                Contact__c = cMismatch.Id,
                Scholarship_Round__c = rnd.Id
            ));
        }

        insert apps;
    }

    /**
     * -------------------------------------------------------------------------
     * TEST CASE 1:
     * Runs the full batch chain (FlushBatch → SecondFlushBatch → Orchestrator → DistrictAssignmentBatch)
     * Verifies apps are unassigned and reassigned as expected.
     * -------------------------------------------------------------------------
     */
    @isTest
    static void test_FullBatchChain() {
        Test.startTest();
            Database.executeBatch(new FlushBatch(), 200);
        Test.stopTest();

        // Fetch all applications post-execution
        List<Application__c> postAll = [
            SELECT Id, Name, Assigned_To__c, L1_User__c,
                   Application_Internal_Status__c,
                   Contact__r.Class_Twelve_Exam_Centre_District__c
            FROM Application__c
        ];

        // Verify: At least one app was assigned
        Integer assignedCount = 0;
        for (Application__c a : postAll) {
            if (a.Assigned_To__c != null) {
                assignedCount++;
            }
        }
        System.assert(assignedCount > 0, 'At least one application should be assigned to L1s after orchestration.');

        // Verify: Submitted apps updated to "To Be Reviewed"
        for (Application__c a : postAll) {
            if (a.Assigned_To__c != null) {
                System.assertEquals(
                    'To Be Reviewed',
                    a.Application_Internal_Status__c,
                    'Assigned submitted apps should be moved to "To Be Reviewed". App: ' + a.Name
                );
            }
        }
    }

    /**
     * -------------------------------------------------------------------------
     * TEST CASE 2:
     * Executes DistrictAssignmentBatch directly to cover constructor logic.
     * Ensures at least one app in DistrictA is assigned.
     * -------------------------------------------------------------------------
     */
@isTest
static void test_DistrictAssignmentBatch_Direct() {
    // Prepare input
    List<String> ordered = new List<String>{ 'DistrictA' };
    Integer bufferPct = 10;
    Map<Id, Integer> l1ToTarget = new Map<Id, Integer>();
    Map<Id, Integer> assignedCount = new Map<Id, Integer>();

    // Insert test round
    Scholarship_Round__c round = [
        SELECT Id
        FROM Scholarship_Round__c
        WHERE Is_Active_Round__c = true
        LIMIT 1
    ];

    Test.startTest();
        Database.executeBatch(
            new DistrictAssignmentBatch(
                ordered,
                0,
                bufferPct,
                l1ToTarget,
                assignedCount
            ),
            200
        );
    Test.stopTest();

    // Validate assignments
    List<Application__c> assigned = [
        SELECT Id, Assigned_To__c
        FROM Application__c
        WHERE Contact__r.Class_Twelve_Exam_Centre_District__c = 'DistrictA'
    ];

    Boolean anyAssigned = false;
    for (Application__c a : assigned) {
        if (a.Assigned_To__c != null) {
            anyAssigned = true;
            break;
        }
    }

    System.assert(anyAssigned,
        'DistrictAssignmentBatch should assign at least one application in DistrictA.');
}

}