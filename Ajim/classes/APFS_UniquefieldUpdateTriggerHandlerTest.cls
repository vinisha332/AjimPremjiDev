@isTest
public class APFS_UniquefieldUpdateTriggerHandlerTest {

    @testSetup
    static void setupTestData() {
        // Create contacts with Class Ten and Class Twelve data
        List<Contact> contacts = new List<Contact>();

        contacts.add(new Contact(
            FirstName = 'John',
            LastName = 'Doe',
            Class_Ten_Year_Of_Passing__c = '2020',
            Class_Ten_Exam_Centre_State__c = 'Madhya Pradesh',
            Class_Ten_Rollno__c = '1001',
            Class_Twelve_Year_Of_Passing__c = '2022',
            Class_Twelve_Exam_Centre_State__c = 'Madhya Pradesh',
            Class_Twelve_Rollno__c = '2001'
        ));

        contacts.add(new Contact(
            FirstName = 'Jane',
            LastName = 'Doe',
            Class_Ten_Year_Of_Passing__c = '2021',
            Class_Ten_Exam_Centre_State__c = 'Rajasthan',
            Class_Ten_Rollno__c = '1002',
            Class_Twelve_Year_Of_Passing__c = '2023',
            Class_Twelve_Exam_Centre_State__c = 'Rajasthan',
            Class_Twelve_Rollno__c = '2002'
        ));

        insert contacts;
        Scholarship__c testScholarship = new Scholarship__c(
            Is_Active__c = true,
            Scholarship_Name__c = 'Test Scholarship'
        );
        insert testScholarship;

        // Create a test scholarship edition
        Scholarship_Edition__c testEdition = new Scholarship_Edition__c(
            Year__c = '2025',
            Scholarship__c = testScholarship.Id,
            Number_Of_Installments_Per_Year__c = 2,
            Total_Amount_Per_Installment__c = 1000.00
        );
        insert testEdition;

        // Create a test scholarship round
        Scholarship_Round__c testRound = new Scholarship_Round__c(
            Scholarship_Edition__c = testEdition.Id,
            Round_End_Date__c = Date.today().addMonths(1),
            Round_Type__c = 'Regular',
            Round_Number__c = 1
        );
        insert testRound;


        // Create associated applications for these contacts
        List<Application__c> applications = new List<Application__c>();
        for (Contact con : contacts) {
            applications.add(new Application__c(Contact__c = con.Id, Scholarship_Round__c = testRound.Id,
                Application_External_Status__c = 'Application Under Review'));
            
        }
        insert applications;
    }

    @isTest
    static void testHandleContactAfterUpdate() {
        // Retrieve the contacts to update
        List<Contact> contacts = [SELECT Id, Class_Ten_Year_Of_Passing__c, Class_Ten_Exam_Centre_State__c, 
                                         Class_Ten_Rollno__c, Class_Twelve_Year_Of_Passing__c, 
                                         Class_Twelve_Exam_Centre_State__c, Class_Twelve_Rollno__c 
                                  FROM Contact];

        for (Contact con : contacts) {
            // Modify Class Ten and Class Twelve fields to trigger updates
            if (con.Class_Ten_Exam_Centre_State__c == 'Madhya Pradesh') {
                con.Class_Ten_Exam_Centre_State__c = 'Rajasthan';  // Update Class Ten state
            }

            if (con.Class_Twelve_Exam_Centre_State__c == 'Rajasthan') {
                con.Class_Twelve_Rollno__c = '3001';  // Update Class Twelve roll number
                con.Class_Twelve_Exam_Centre_State__c = 'Madhya Pradesh'; // Trigger update on Class Twelve state
            }
        }

        // Start the test and update the contacts
        Test.startTest();
        update contacts;
        Test.stopTest();

        
    }
}