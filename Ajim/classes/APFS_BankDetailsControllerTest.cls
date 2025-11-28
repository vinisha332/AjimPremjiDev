@isTest
private class APFS_BankDetailsControllerTest {


    @isTest
    static void testGetBankDetailsByContactId() {
        // Setup test data
        Contact testContact = new Contact(FirstName = 'Test', LastName = 'Contact', Email = 'testcontact@example.com');
        insert testContact;

        Bank_Detail__c bankDetail = new Bank_Detail__c(
            Contact__c = testContact.Id,
            Encrypted_Bank_Account_Number__c = '1234567890',
            Bank_Ifsc_Code__c = 'SAMPLEIFSC',
            Name = 'Sample Bank',
            Branch_Name__c = 'Sample Branch',
            Bank_Details_Consent__c = true
        );
        insert bankDetail;

        Test.startTest();
        List<Bank_Detail__c> results = APFS_BankDetailsController.getBankDetailsByContactId(testContact.Id);
        Test.stopTest();
        
        // Assert the results
        System.assertNotEquals(null, results, 'Results should not be null.');
        System.assertEquals(1, results.size(), 'There should be one bank detail.');
        System.assertEquals('Sample Bank', results[0].Name, 'Bank name should match.');
        System.assertEquals('Sample Branch', results[0].Branch_Name__c, 'Branch name should match.');
    }
    @isTest
    static void testGetIFSCDetailsWithValidIFSC() {
        // Create test data
        Bank_Database__c testBank = new Bank_Database__c(
            Bank_Name__c = 'Test Bank',
            Branch_Name__c = 'Test Branch',
            IFSC_Code__c = 'TEST123456'
        );
        insert testBank;

        // Call the method with the valid IFSC code
        Test.startTest();
        List<Bank_Database__c> result = APFS_BankDetailsController.getIFSCDetails('TEST123456');
        Test.stopTest();

        // Verify the results
        System.assertEquals(1, result.size(), 'Expected one record to be returned');
        System.assertEquals('Test Bank', result[0].Bank_Name__c, 'Bank name does not match');
        System.assertEquals('Test Branch', result[0].Branch_Name__c, 'Branch name does not match');
        System.assertEquals('TEST123456', result[0].IFSC_Code__c, 'IFSC code does not match');
    }
    
    }