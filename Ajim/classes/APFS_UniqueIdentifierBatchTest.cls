@isTest
private class APFS_UniqueIdentifierBatchTest {

    @isTest
    static void testBatchExecution() {
        // Create test data
        List<Application__c> applications = new List<Application__c>();
        List<Contact> contacts = new List<Contact>();
        
        for (Integer i = 0; i < 10; i++) {
            // Create and insert Contact records
            Contact contact = new Contact(
                LastName = 'Test' + i,
                Class_Ten_Rollno__c = '10' + i,
                Class_Ten_Exam_Centre_State__c = 'State' + i,
                Class_Ten_Year_Of_Passing__c = '2024',
                Class_Twelve_Rollno__c = '12' + i,
                Class_Twelve_Exam_Centre_State__c = 'State' + i,
                Class_Twelve_Year_Of_Passing__c = '2024'
            );
            contacts.add(contact);
        }
        
        insert contacts;
        Scholarship__c testScholarship = new Scholarship__c(
            Is_Active__c = true,
            Scholarship_Name__c = 'Test Scholarship'
        );
        insert testScholarship;

        // Create a test scholarship edition
        Scholarship_Edition__c testEdition = new Scholarship_Edition__c(
            Year__c = '2024',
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


        // Create and insert Application__c records linked to the Contacts
        for (Contact contact : contacts) {
            Application__c application = new Application__c(
                Contact__c = contact.Id,
                Scholarship_Round__c = testRound.Id,
                Application_External_Status__c = 'Application Under Review'
            );
            applications.add(application);
        }
        
        insert applications;

        // Start the batch job
        Test.startTest();
        APFS_UniqueIdentifierBatch batch = new APFS_UniqueIdentifierBatch();
        Database.executeBatch(batch);
        Test.stopTest();

        // Verify the results
        List<Contact> updatedContacts = [SELECT Id, Class_Ten_Rollno_Unique_Identifier__c, Class_Twelve_Rollno_Unique_Identifier__c FROM Contact WHERE Id IN :contacts];

        for (Contact contact : updatedContacts) {
            System.assertNotEquals(null, contact.Class_Ten_Rollno_Unique_Identifier__c, 'Unique identifier for Class 10 should not be null');
            System.assertNotEquals(null, contact.Class_Twelve_Rollno_Unique_Identifier__c, 'Unique identifier for Class 12 should not be null');
        }
    }
}