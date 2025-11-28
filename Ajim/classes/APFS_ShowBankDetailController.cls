public with sharing class APFS_ShowBankDetailController {
    @AuraEnabled(cacheable=true)
    public static Bank_Detail__c getBankDetailByContactId(string contactId) {
        system.debug('contact'+contactId);
        return [SELECT Id,Contact__c, Name,Bank_Ifsc_Code__c,Encrypted_Bank_Account_Number__c FROM Bank_Detail__c WHERE Contact__c = :contactId LIMIT 1];

    }

}