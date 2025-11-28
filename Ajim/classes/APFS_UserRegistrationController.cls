/**
 * @description       : Custom self registration controller for apfs experience site.
 * @author            : owais.ahanger@cloudodyssey.co
 * @last modified on  : 17-07-2024
 * @last modified by  : owais.ahanger@cloudodyssey.co
 * Test Class		  : APFS_UserRegistrationControllerTest
**/
public without sharing class APFS_UserRegistrationController {
    
	//Constants for profile and account owner name
    private static final string PROFILE_NAME='Scholarship Portal Applicant';
	private static final string CONTACT_OWNER=[SELECT Username__c FROM SCHOLARSHIP_PORTAL_DEFAULT_CONTACT_OWNER__mdt LIMIT 1].Username__c;
    
	 /*
    * Method to register a user with the given details. If successful, returns the new User's Id.
    * @param firstName: The first name of the user.
    * @param lastName: The last name of the user.
    * @param mobileNumber: The mobile number of the user.
    * @param aadhaarNumber: The Aadhaar number of the user.
    * @return Id: The Id of the newly created User.
    */
    @AuraEnabled
    public static Id registerUser(String lastName, String mobileNumber, String aadhaarNumber, String classTwelveState, String classTwelveDistrict, Boolean consentGiven, String selectedLanguage) {
        Savepoint sp = Database.setSavepoint();
        try {
             
                //Check if the Aadhaar number already exists
               	Integer duplicateAadhaar = [SELECT COUNT() FROM Contact WHERE Aadhaar_Number__c = :aadhaarNumber];
           		 if (duplicateAadhaar > 0) {
                throw new APFS_CustomException('Aadhaar number already registered.');
            	}
  				User_Name_Generator__c newUserName = new User_Name_Generator__c();
            	insert newUserName;

			newUserName = [SELECT Name FROM User_Name_Generator__c WHERE Id = :newUserName.Id];

            String rawName = newUserName.Name;
            
            // Remove the hyphen
            String generatedUsername = rawName.replace('-', '');
            
            // Output: U0000001
            System.debug('Generated Username: ' + generatedUsername);
            
            String uniqueUsername = generatedUsername + '@applicant.com';
			String communityName = generatedUsername.toLowerCase();
            // Check if the username already exists
            Integer existingUsers = [SELECT COUNT() FROM User WHERE Username = :uniqueUsername];
            if (existingUsers > 0) { throw new APFS_CustomException('Username already exists. Please try a different username.');
            }

            

            // Create the Contact
            Contact newContact = createContact(lastName,uniqueUsername, mobileNumber,aadhaarNumber,classTwelveState, classTwelveDistrict, consentGiven, selectedLanguage);

            // Create the User
            User newUser = createUser(lastName,uniqueUsername,communityName, newContact.Id);

            return newUser.Id;
        }  catch (Exception e) {
            Database.rollback(sp);
            throw new APFS_CustomException(e.getMessage());
        }
    }

	/*
    * Method to set the password for a given user.
    * @param userId: The Id of the user.
    * @param password: The new password to set.
    */

    @AuraEnabled
    public static void setPassword(Id userId, String password) {
        try{
            System.setPassword(userId, password);
            system.debug('Community user password set successfully!');
        }catch(Exception e){ throw new APFS_CustomException(e.getMessage());
        }
        
    }


	 /*
    * Private method to create a Contact record.
    * @param firstName: The first name of the contact.
    * @param lastName: The last name of the contact.
    * @param mobileNumber: The mobile number of the contact.
    * @param aadhaarNumber: The Aadhaar number of the contact.
    * @return Contact: The newly created Contact record.
    */
    private static Contact createContact(String lastName,String uniqueUsername, String mobileNumber, String aadhaarNumber,String classTwelveState, String classTwelveDistrict,Boolean consentGiven, String selectedLanguage ) {
        try {
 				Id preDefinedContactOwner=[SELECT Id FROM User WHERE Username=:CONTACT_OWNER LIMIT 1].Id;
            
                    String accountName = classTwelveDistrict +' '+classTwelveState;
                    Id predefinedAccountId;
                   
                    List<Account> accounts = [SELECT Id FROM Account WHERE Name = :accountName LIMIT 1];
                    if (!accounts.isEmpty()) {
                        predefinedAccountId = accounts[0].Id;
                    } else {
                        // Handle case when no matching account is found
                        throw new APFS_CustomException('No Account found for state: '+accountName);
                    } 
            Contact newContact = new Contact(
                LastName = lastName,
                AccountId = predefinedAccountId,
                MobilePhone = mobileNumber,
                Aadhaar_Number__c = aadhaarNumber,
                Data_Communication_Consent__c= consentGiven,
                Preferred_Communication_Language__c =selectedLanguage,
                Class_Twelve_Exam_Centre_State__c=classTwelveState,
                Class_Twelve_Exam_Centre_District__c=classTwelveDistrict,
                OwnerId=preDefinedContactOwner
            );
            insert newContact;
            return newContact;
        } catch (DmlException e) { throw new APFS_CustomException('Error creating contact: ' + e.getMessage());
        }
    }

    
    /*
    * Private method to create a User record.
    * @param firstName: The first name of the user.
    * @param lastName: The last name of the user.
    * @param mobileNumber: The mobile number of the user.
    * @param uniqueUsername: The unique username for the user.
    * @param communityName: The community nick name of user.
    * @param contactId: The Id of the associated Contact record.
    * @return User: The newly created User record.
    */
    private static User createUser(String lastName,String uniqueUsername,String communityName, Id contactId) {
        try {
        		
            	User newUser = new User(
                LastName = lastName,
                Username = uniqueUsername,
                CommunityNickname = communityName,
                Email = uniqueUsername,
                ContactId = contactId,
                ProfileId = [SELECT Id FROM Profile WHERE Name =:PROFILE_NAME LIMIT 1].Id,
                Alias = lastName.substring(0, 1).toLowerCase() + (lastName.length() > 4 ? lastName.substring(0, 4).toLowerCase() : lastName.toLowerCase()),
                TimeZoneSidKey = 'Asia/Kolkata',
                LocaleSidKey = 'en_IN',
                EmailEncodingKey = 'UTF-8',
                LanguageLocaleKey = 'en_US',
                IsActive = true
            );
            insert newUser;
            return newUser;
        } catch (DmlException e) { throw new APFS_CustomException('Error creating user: ' + e.getMessage());
        }
    }


    
    /**
     * Retrieves a list of states from the Scholarship_Available_States__mdt custom metadata type.
     * Used to populate state dropdowns in UI components.
     * 16/07/2025 by Girish Kumar B S
     * @return List<String> A list of state names available for scholarship selection.
     */
    @AuraEnabled(cacheable=true)
    public static List<String> getAvailableStates() {
        List<String> states = new List<String>();
        for (Scholarship_Available_States__mdt record : [
            SELECT State_Name__c FROM Scholarship_Available_States__mdt
        ]) {
            states.add(record.State_Name__c);
        }
        return states;
    }

     /**
     * Retrieves a list of states from the Scholarship_Available_States__mdt custom metadata type.
     * Used to populate state dropdowns in UI components.
     * 25/08/2025 by Girish Kumar B S
     * @return List<String> A list of Languages available for scholarship Communication.
     */
    @AuraEnabled(cacheable=true)
    public static List<String> getAvailableLanguages() {
        List<String> languages = new List<String>();
        for (Languages_For_Communication__mdt record : [
            SELECT Language__c FROM Languages_For_Communication__mdt
        ]) {
            languages.add(record.Language__c);
        }
        return languages;
    }
    

}