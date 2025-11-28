/******************************************************************************************/
/* Description : This test is for the class used to download content version files ContactsFileDownloadController
 * Date        : 06-06-2025
 * Author     : girish.kumar@cloudodyssey.co
/******************************************************************************************/
@isTest
private class ContactsFileDownloadControllerTest {

    @testSetup
    static void setupData() {
        // Create test Scholarship Edition
        Scholarship__c scholarship = new Scholarship__c(Scholarship_Name__c = 'Test Scholarship');
        insert scholarship;

        // Create an active Scholarship Edition
        Scholarship_Edition__c activeEdition = new Scholarship_Edition__c(
            Scholarship__c = scholarship.Id,
            Total_Amount_Per_Installment__c=300000,
            Number_Of_Installments_Per_Year__c=3,
            Year__c='2024',
            Is_Active_Edition__c = true
        );
        insert activeEdition;
        
        Scholarship_Round__c round = new Scholarship_Round__c(
            Scholarship_Edition__c = activeEdition.Id,
            Round_End_Date__c = Date.today().addMonths(1),
            Round_Type__c = 'Regular',
            Round_Number__c = 1
        );
        
        insert round;
        

        // Create test Contact
        Contact con = new Contact(FirstName = 'John', LastName = 'Doe', MobilePhone = '1234567890');
        
        insert con;

        // Create Application linked to Contact
        Application__c app = new Application__c(
            Application_External_Status__c = 'Application Under Review',
            Contact__c = con.Id,
            Scholarship_Round__c = round.Id
        );
        
        insert app;

        // Create ContentVersion record
        ContentVersion content = new ContentVersion(
            Title = 'TestDoc',
            PathOnClient = 'TestDoc.pdf',
            VersionData = Blob.valueOf('Sample data'),
            Contact__c = con.Id,
            Applicant_Document_Status__c = 'Verified',
            Applicant_Document_Type__c = 'Aadhaar Card'
        );
        insert content;
    }

    @isTest
    static void testGetDocStatusList() {
        Test.startTest();
        String result = ContactsFileDownloadController.getDocStatusList();
        System.assertNotEquals(null, result);
        Test.stopTest();
    }

    @isTest
    static void testGetDocTypeList() {
        Test.startTest();
        String result = ContactsFileDownloadController.getDocTypeList();
        System.assertNotEquals(null, result);
        Test.stopTest();
    }

    @isTest
    static void testListOfContacts() {
        Test.startTest();
        List<String> contactIds = ContactsFileDownloadController.listOfContacts(10, 'Verified', 'Aadhaar Card');
        System.assert(contactIds.size() > 0, 'Expected contact IDs to be returned');
        Test.stopTest();
    }

    @isTest
    static void testDownloadContactsFiles() {
        List<String> contactIds = ContactsFileDownloadController.listOfContacts(10, 'Verified', 'Aadhaar Card');
        Test.startTest();
        List<ContactsFileDownloadController.FileWrapper> files = ContactsFileDownloadController.downloadContactsFiles(contactIds, 'Verified', 'Aadhaar Card');
        System.assert(files.size() > 0, 'Expected files to be returned');
        System.assertNotEquals(null, files[0].fileContent);
        Test.stopTest();
    }
}