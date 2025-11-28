/**
 * @description       : Fetching bank details based on the IFSC code and retrieving the bank details of a particular contact.
 * @author            : wasimuddin.sheikh@cloudodyssey.co
 * @last modified on  : 18-07-2024
 * @last modified by  : wasimuddin.sheikh@cloudodyssey.co
 * Test Class		  : 
**/
public without sharing class APFS_BankDetailsController {

    @AuraEnabled(cacheable=false)
    public static List<Bank_Detail__c> getBankDetailsByContactId(string contactId) {
        return [
            SELECT  Id,Parent_Guardian_Name__c, Encrypted_Bank_Account_Number__c, Bank_Ifsc_Code__c, Name, Branch_Name__c ,Bank_Details_Consent__c,Account_Holder_Name__c,City_Name__c
            FROM Bank_Detail__c 
            WHERE Contact__c = :contactId
        ];
    }

        @AuraEnabled(cacheable=true)
    public static List<Bank_Database__c> getIFSCDetails(String ifscCode) {
        try {
            return [SELECT Id, Bank_Name__c, Branch_Name__c, IFSC_Code__c, City__c
                    FROM Bank_Database__c 
                    WHERE IFSC_Code__c = :ifscCode 
                    LIMIT 1]; } catch (Exception e) {throw new AuraHandledException('Error retrieving bank details: ' + e.getMessage());
        }
    }
}