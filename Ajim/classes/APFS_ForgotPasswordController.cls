/**
 * @description       : Controller to handle custom reset/forgot password  for apfs site.
 * @author            : owais.ahanger@cloudodyssey.co
 * @last modified on  : 17-07-2024
 * @last modified by  : owais.ahanger@cloudodyssey.co
 * Test Class		  : APFS_ForgotPasswordControllerTest
**/
public without sharing class APFS_ForgotPasswordController {

    // Wrapper class to hold user details
    public class UserDetails {
        @AuraEnabled
        public String userId { get; set; }
        @AuraEnabled
        public String mobilePhone { get; set; }

        public UserDetails(String userId, String mobilePhone) {
            this.userId = userId;
            this.mobilePhone = mobilePhone;
        }
    }

 /**
     * @description       : Resets the password for the user with the given username by sending an OTP to their registered mobile number.
     * @param username    : The username of the user requesting a password reset.
     * @return UserDetails: An instance of UserDetails containing the userId and phone number of the user.
     * @throws APFS_CustomException : Exception thrown if the user does not exist or if there is an error in sending the OTP.
     */
    @AuraEnabled
    public static UserDetails resetPassword(String username) {
        try {
            // Find the user by username
            List<User> uniqueUser = [SELECT Id,ContactId FROM User WHERE Username = :username LIMIT 1];
            if (uniqueUser.isEmpty()) {
                throw new APFS_CustomException('User does not exist.');
            }
            // Get the contact Id,FirstName and MobilePhone from the user ID
        	List<Contact> uniqueContact = [SELECT Id,FirstName,MobilePhone FROM Contact WHERE Id = :uniqueUser[0].ContactId LIMIT 1];
           
            //Send OTP to registered mobile number. TO DO ADD AS PER TEMPLATE
            APFS_ApplicantMobileOtpHandler.sendOtp(uniqueContact[0].MobilePhone);
             // Return user ID and phone number
            return new UserDetails(uniqueUser[0].Id, uniqueContact[0].MobilePhone);
        } catch (Exception e) {
            throw new APFS_CustomException('Failed to reset password: ' + e.getMessage());
        }
    }
    
    
    /**
 * @description       : Sends an OTP to the mobile number associated with the provided Aadhaar number.
 * @param aadhaarNumber : The Aadhaar number submitted by the user.
 * @return UserDetails  : An instance of UserDetails containing the contact ID and phone number.
 * @throws APFS_CustomException : If contact is not found or OTP sending fails.
 */
@AuraEnabled
public static UserDetails sendOtpByAadhaar(String aadhaarNumber) {
    try {
        if (String.isBlank(aadhaarNumber)) {
            throw new APFS_CustomException('Aadhaar number cannot be empty.');
        }

        // Query Contact by Aadhaar number
        List<Contact> contacts = [SELECT Id, FirstName, MobilePhone 
                                  FROM Contact 
                                  WHERE Aadhaar_Number__c = :aadhaarNumber 
                                  LIMIT 1];

        if (contacts.isEmpty()) {
            throw new APFS_CustomException('No contact found with the provided Aadhaar number.');
        }

        Contact contact = contacts[0];

        if (String.isBlank(contact.MobilePhone)) {
            throw new APFS_CustomException('Mobile number not found for the contact.');
        }

        // Send OTP to mobile number
        APFS_ApplicantMobileOtpHandler.sendOtp(contact.MobilePhone);

        // Return contact ID and mobile number in UserDetails
        return new UserDetails(contact.Id, contact.MobilePhone);

    } catch (Exception e) {
        throw new APFS_CustomException('Failed to send OTP by Aadhaar: ' + e.getMessage());
    }
}

    
    
    /**
 * @description: Accepts Aadhaar number, generates username, finds User, and returns a response.
 * @param aadhaarNumber Aadhaar number entered by user.
 * @return Success message if user found, or error message otherwise.
 * @throws APFS_CustomException if contact/user not found or any error occurs.
 */
@AuraEnabled
public static String generateUsernameAndSendSmsByAadhaar(String aadhaarNumber) {
    try {
        if (String.isBlank(aadhaarNumber) || aadhaarNumber.length() != 12) {
            throw new APFS_CustomException('Invalid Aadhaar number.');
        }

        // Get the Contact associated with the Aadhaar number
        List<Contact> contacts = [
            SELECT Id, LastName, Aadhaar_Number__c, MobilePhone,Preferred_Communication_Language__c
            FROM Contact
            WHERE Aadhaar_Number__c = :aadhaarNumber
            LIMIT 1
        ];

        if (contacts.isEmpty()) {
            throw new APFS_CustomException('No contact found with the provided Aadhaar number.');
        }

        Contact contact = contacts[0];

        // Fetch User based on Contact Id
        List<User> userList = [
            SELECT Id, Username
            FROM User
            WHERE ContactId = :contact.Id
            LIMIT 1
        ];

        if (userList.isEmpty()) {
            throw new APFS_CustomException('No user found for the given Aadhaar number.');
        }

        // Extract username and remove domain
        String fullUsername = userList[0].Username;
        String usernameForSms = fullUsername.endsWith('@applicant.com')
            ? fullUsername.replace('@applicant.com', '')
            : fullUsername;

        // SMS variables (use LastName if available)
        Map<String, String> vars = new Map<String, String>{
            'var' => 'Hello',  
            'var1' => String.isBlank(contact.LastName) ? 'Applicant' : contact.LastName,
            'var2' => usernameForSms.toUpperCase()
        };
         String templateName='Forgot_UserName_English';
                      String language = (contact.Preferred_Communication_Language__c != null) ? contact.Preferred_Communication_Language__c.trim().toLowerCase() : 'english';
                           if (language == 'english') {
                            templateName = 'Forgot_UserName_English';
                        } else if (language == 'kannada') {
                            templateName = 'Forgot_UserName_Kannada';
                        } else if (language == 'hindi') {
                            templateName = 'Forgot_UserName_Hindi';
                        }    
            

        APFS_Msg91UtilityController.sendSms(contact.MobilePhone,templateName, vars);

        return 'You will receive your username via SMS.';
    } catch (Exception e) {
        throw new APFS_CustomException('Failed to retrieve username: ' + e.getMessage());
    }
}


 /**
     * @description       : Changes the password for the user with the given userId.
     * @param userId      : The Id of the user whose password is to be changed.
     * @param password    : The new password to be set for the user.
     * @throws APFS_CustomException : Exception thrown if there is an error in changing the password.
     */
    @AuraEnabled
    public static void changePassword(Id userId,String password) {
        try{
          
            System.setPassword(userId, password);
            system.debug('Community user password changed successfully!');
        }catch(Exception e){
            if (e.getMessage().contains('invalid repeated password')) {
                throw new APFS_CustomException('You cannot use your old password.Please select a different password.');
            } else {
                throw new APFS_CustomException('An unexpected error occurred: ' + e.getMessage());
            }
            	
        }
        
    }

}