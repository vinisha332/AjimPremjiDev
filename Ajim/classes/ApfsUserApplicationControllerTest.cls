@IsTest
public class ApfsUserApplicationControllerTest {

    @TestSetup
    static void setupTestData() {
        // Create a test user to act as the current user
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User testUser = new User(
            FirstName = 'Test',
            LastName = 'User',
            Email = 'testuser@example.com',
            Username = 'testuser_' + System.currentTimeMillis() + '@example.com',
            Alias = 'tusr',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = p.Id,
            LanguageLocaleKey = 'en_US'
        );
        insert testUser;

        // Create a supervisor user
        User supervisorUser = new User(
            FirstName = 'Supervisor',
            LastName = 'User',
            Email = 'supervisor@example.com',
            Username = 'supervisor_' + System.currentTimeMillis() + '@example.com',
            Alias = 'supv',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = p.Id,
            LanguageLocaleKey = 'en_US'
        );
        insert supervisorUser;

        // Create User_Hierarchy_Management__c mapping
        User_Hierarchy_Management__c mapping = new User_Hierarchy_Management__c(
            User__c = testUser.Id,
            Supervisor__c = supervisorUser.Id
        );
        insert mapping;
    }

    @IsTest
    static void testGetCurrentUserSupervisorId_WithMapping() {
        // Retrieve test user created in setup
        User testUser = [SELECT Id FROM User WHERE Alias = 'tusr' LIMIT 1];

        // Run the test as that user
        System.runAs(testUser) {
            Test.startTest();
            ApfsUserApplicationController.getCurrentUserSupervisorId();
            ApfsUserApplicationController.getDistrictByUser();
            Test.stopTest();

        }
    }

    @IsTest
    static void testGetCurrentUserSupervisorId_NoMapping() {
        // Create a new user without a mapping
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User noMappingUser = new User(
            FirstName = 'NoMapping',
            LastName = 'User',
            Email = 'nomapping@example.com',
            Username = 'nomapping_' + System.currentTimeMillis() + '@example.com',
            Alias = 'nmap',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = p.Id,
            LanguageLocaleKey = 'en_US'
        );
        insert noMappingUser;

        // Run as user without mapping
        System.runAs(noMappingUser) {
            Test.startTest();
            Id supervisorId = ApfsUserApplicationController.getCurrentUserSupervisorId();
            Test.stopTest();

            System.assertEquals(null, supervisorId, 'Supervisor Id should be null when no mapping exists');
        }
    }
    
    @Istest
    static void fetchSupervisorofDistrict(){
        Contact contact = new Contact(
            FirstName = 'Tese3t',
            LastName = 'Contaect',
            Email = 'testcontact@example.com',
            MobilePhone = '9053456784',
            Class_Twelve_Exam_Centre_State__c = 'Test State',
            Class_Twelve_Exam_Centre_District__c = 'Test District',
            Referred_By_APF_Or_Partners__c = 'Yes'
        );
        insert contact;
        Scholarship__c scholarship = new Scholarship__c(
            Scholarship_Name__c = 'Test Scholarship Name',
            Is_Active__c = true
        );
        insert scholarship;

        Scholarship_Edition__c edition = new Scholarship_Edition__c(
            Is_Active_Edition__c = true,
            Total_Amount_Per_Installment__c = 300000,
            Number_Of_Installments_Per_Year__c = 3,
            Year__c = '2024',
            Scholarship__c = scholarship.Id
        );
        insert edition;

        Scholarship_Round__c round = new Scholarship_Round__c(
            Is_Active_Round__c = true,
            Round_End_Date__c = Date.today().addDays(30),
            Round_Type__c = 'Regular',
            Round_Number__c = 1,
            Scholarship_Edition__c = edition.Id
        );
        insert round;

        Application__c app = new Application__c(
    		Contact__c = contact.Id, 
            Scholarship_Round__c = round.Id,
            Application_External_Status__c = 'Draft',
            Application_Internal_Status__c = 'Submitted',
            Submission_Date__c = DateTime.now()
        );
        insert app;

            Test.startTest();
            ApfsUserApplicationController.getCurrentSupervisorByDistrict(app.Id, 'SST L2 Profile');
            Test.stopTest();


    }
}