@isTest
public class APFS_ApplicationNewAdmissionClsTest {

    @isTest
    static void testCreateAdmissionAndUploadFiles() {
        // Test Data Setup
        Contact testContact = new Contact(
            FirstName = 'Test',
            LastName = 'Contact',
            Email = 'test.contact@example.com'
        );
        insert testContact;

        Scholarship__c scholarship = new Scholarship__c(
            Scholarship_Name__c = 'Test Scholarship'
        );
        insert scholarship;

        Scholarship_Edition__c activeEdition = new Scholarship_Edition__c(
            Scholarship__c = scholarship.Id,
            Total_Amount_Per_Installment__c = 300000,
            Number_Of_Installments_Per_Year__c = 3,
            Year__c = '2024',
            Offer_Start_Month__c = 'January',
            Is_Active_Edition__c = true
        );
        insert activeEdition;

        Scholarship_Round__c scholarRound = new Scholarship_Round__c(
            Is_Active_Round__c = true,
            Round_End_Date__c = Date.today().addDays(30),
            Round_Type__c = 'Regular',
            Round_Number__c = 1,
            Scholarship_Edition__c = activeEdition.Id
        );
        insert scholarRound;

        Application__c testApplication = new Application__c(
            Contact__c = testContact.Id,
            Scholarship_Round__c = scholarRound.Id,
            Application_External_Status__c = 'Submitted',
            Submission_Date__c = DateTime.now(),
            Application_Internal_Status__c = 'Offer Acceptance Document Submitted'
        );
        insert testApplication;

        // Create an existing active admission for the same Contact and Application
        Admission__c oldAdmission = new Admission__c(
            Contact__c = testContact.Id,
            Application__c = testApplication.Id,
            Course_Type__c = 'Undergraduate Degree',
            Course_Year_Of_Studying__c = '1',
            Course_Start_Date__c = '2020-08-01',
            College_Student_Id__c = 'ST654321',
            Accommodation_Type__c = 'Hostel',
            Course_Duration_In_Years__c = '4',
            Year_Of_Admission__c = '2021',
            Is_Active__c = true,
            Name_Of_The_Institute__c = 'Old Institute',
            Institute_State__c = 'Old State',
            Institute_District__c = 'Old District',
            Course_Name__c = 'Engineering'
        );
        insert oldAdmission;

        // Prepare the input data for the method
        Map<String, Object> admissionFields = new Map<String, Object>{
            'Contact__c' => testContact.Id,
            'Application__c' => testApplication.Id,
            'Course_Type__c' => 'Undergraduate Degree',
            'Course_Year_Of_Studying__c' => '2',
            'Course_Start_Date__c' => '2020-08-01',
            'College_Student_Id__c' => 'ST123456',
            'Accommodation_Type__c' => 'Hostel',
            'Course_Duration_In_Years__c' => '4',
            'Year_Of_Admission__c' => '2022',
            'Is_Active__c' => true,
            'Name_Of_The_Institute__c' => 'Test Institute',
            'Institute_State__c' => 'Test State',
            'Institute_District__c' => 'Test District',
            'Course_Name__c' => 'Engineering'
        };

        List<String> base64Data = new List<String>{ EncodingUtil.base64Encode(Blob.valueOf('Test File Content')) };
        List<String> fileName = new List<String>{ 'TestFile.pdf' };
        List<String> documentType = new List<String>{ 'College Admission Proof' };

        // Test Method Execution
        Test.startTest();
        Id newAdmissionId = APFS_ApplicationNewAdmissionCls.createAdmissionAndUploadFiles(
            admissionFields, base64Data, fileName, documentType, testApplication.Id
        );
        Test.stopTest();

        // Assertions
        System.assertNotEquals(null, newAdmissionId, 'The new admission should be created.');

        Admission__c newAdmission = [SELECT Id, Is_Active__c FROM Admission__c WHERE Id = :newAdmissionId];
        System.assert(newAdmission.Is_Active__c, 'The new admission should be active.');

        Admission__c oldAdmissionUpdated = [SELECT Id, Is_Active__c FROM Admission__c WHERE Id = :oldAdmission.Id];
        System.assert(!oldAdmissionUpdated.Is_Active__c, 'The old admission should be deactivated.');

        ContentVersion uploadedFile = [SELECT Id, Title FROM ContentVersion WHERE Title = 'TestFile.pdf'];
        System.assertNotEquals(null, uploadedFile, 'The file should be uploaded.');
    }
    
    @isTest
    static void testUploadBankFiles() {
        // Test Data Setup
        Contact testContact = new Contact(
            FirstName = 'Test',
            LastName = 'Contact',
            Email = 'test.contact@example.com'
        );
        insert testContact;

        // Prepare the input data for the method
        List<String> base64Data = new List<String>{
            EncodingUtil.base64Encode(Blob.valueOf('File Content 1')),
            EncodingUtil.base64Encode(Blob.valueOf('File Content 2'))
        };
        List<String> fileNames = new List<String>{ 'BankStatement1.pdf', 'BankStatement2.pdf' };
        List<String> documentTypes = new List<String>{ 'Bank Proof', 'Bank Proof' };

        // Test Method Execution
        Test.startTest();
        APFS_ApplicationNewAdmissionCls.uploadBankFiles(base64Data, fileNames, documentTypes, testContact.Id);
        Test.stopTest();

        // Assertions
        List<ContentVersion> uploadedFiles = [
            SELECT Title, FileType, ContentDocumentId 
            FROM ContentVersion 
            WHERE Title IN :fileNames
        ];
        System.assertEquals(2, uploadedFiles.size(), 'Two files should be uploaded.');

        for (ContentVersion file : uploadedFiles) {
            System.assertNotEquals(null, file.ContentDocumentId, 'ContentDocumentId should be populated.');
        }

        List<ContentDocumentLink> documentLinks = [
            SELECT ContentDocumentId, LinkedEntityId 
            FROM ContentDocumentLink 
            WHERE LinkedEntityId = :testContact.Id
        ];
        System.assertEquals(2, documentLinks.size(), 'Two files should be linked to the contact.');
    }
}