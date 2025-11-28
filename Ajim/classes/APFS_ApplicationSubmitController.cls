/**
* @description       : Apex controller for managing application submission and document URL validation in the APFS system.
*                      Handles updating application status, verifying document URLs, and capturing geolocation data.
* @author            : Owais Ahanger
* @last modified on  : 09-08-2025
* @last modified by  : Owais Ahanger
* Test Class         : APFS_ApplicationSubmitControllerTest
*/
public without sharing class APFS_ApplicationSubmitController {

/**
* @description  Wrapper class to encapsulate document URLs and provide validation logic.
*               Used to store URLs for various required documents and check their presence.
*/
public class DocumentURLsWrapper {
    @AuraEnabled public String aadharCardUrl;
    @AuraEnabled public String classTenMarksCardUrl;
    @AuraEnabled public String classTwelveMarksCardUrl;
    @AuraEnabled public String passportPhotoUrl;
    @AuraEnabled public String signatureImageUrl;
    @AuraEnabled public String bankProofUrl;
    @AuraEnabled public String admissionProofUrl;
    
    /**
* @description  Checks if all document URLs are present (non-blank).
* @return       Boolean indicating whether all URLs are non-blank.
*/
    public Boolean areAllURLsPresent() {
        return String.isNotBlank(aadharCardUrl) &&
            String.isNotBlank(classTenMarksCardUrl) &&
            String.isNotBlank(classTwelveMarksCardUrl) &&
            String.isNotBlank(passportPhotoUrl) &&
            String.isNotBlank(signatureImageUrl) &&
            String.isNotBlank(bankProofUrl) &&
            String.isNotBlank(admissionProofUrl);
    }
    
    /**
* @description  Retrieves a list of names for documents with missing URLs.
* @return       List of strings containing names of documents with blank URLs.
*/
    public List<String> getMissingDocumentNames() {
        List<String> missingDocs = new List<String>();
        if (String.isBlank(aadharCardUrl)) missingDocs.add('Aadhar Card');
        if (String.isBlank(classTenMarksCardUrl)) missingDocs.add('Class Ten Marks Card');
        if (String.isBlank(classTwelveMarksCardUrl)) missingDocs.add('Class Twelve Marks Card');
        if (String.isBlank(passportPhotoUrl)) missingDocs.add('Passport Photo');
        if (String.isBlank(signatureImageUrl)) missingDocs.add('Signature Image');
        if (String.isBlank(bankProofUrl)) missingDocs.add('Bank Proof');
        if (String.isBlank(admissionProofUrl)) missingDocs.add('Admission Proof');
        return missingDocs;
    }
}


/**
* @description  Updates the status and details of an application record to 'Submitted'.
*               Sets external and internal status, submission date, consent, device type, IP address, and geolocation data.
*               Uses session IP dynamically; falls back to provided IP if API fails.
* @param        applicationId  The ID of the application to update.
* @param        deviceType     The type of device used for submission (e.g., Mobile, Desktop).
* @param        ipAddress      The IP address used for submission of application (fallback).
* @param        latitude       The latitude of the user's location.
* @param        longitude      The longitude of the user's location.
* @throws       APFS_CustomException  If the application ID is invalid, the record is not found, or an error occurs during update.
*/
@AuraEnabled
public static void UpdateApplicationStatus(Id applicationId, String deviceType) {
    if (applicationId == null) {
        throw new APFS_CustomException('Invalid application ID provided.');
    }
    
    try {        
        // Fetch Application
        Application__c application = [
            SELECT Id, Application_External_Status__c, Application_Internal_Status__c, 
            Submission_Date__c, Is_Consent_Given__c, Device_Type__c, 
            IP_Address__c, City__c, State__c, Postal_Code__c, Latitude__c, Longitude__c
            FROM Application__c
            WHERE Id = :applicationId
            LIMIT 1
        ];
        
        if (application != null) {
            application.Application_External_Status__c = 'Submitted';
            application.Application_Internal_Status__c = 'Submitted';
            application.Submission_Date__c = DateTime.now();
            application.Is_Consent_Given__c = true;
            application.Device_Type__c = deviceType;
            update application;
        } else {
            throw new APFS_CustomException('Application record not found.');
        }
    } catch (Exception e) {
        System.debug('Exception in UpdateApplicationStatus: ' + e.getMessage());
        throw new APFS_CustomException('Error while submitting application: ' + e.getMessage());
    }
}

/**
* @description  Checks if all required document URLs are present for a given application and contact.
*               Queries Contact, Bank_Details__c, and Admission__c to verify document URLs.
* @param        applicationId  The ID of the application.
* @param        contactId      The ID of the contact associated with the application.
* @return       Boolean indicating whether all required document URLs are non-blank.
* @throws       APFS_CustomException  If the application ID or contact ID is invalid or an error occurs during query.
*/
@AuraEnabled
public static Boolean areAllDocumentURLsPresent(Id applicationId, Id contactId) {
    if (applicationId == null || contactId == null) {
        throw new APFS_CustomException('Invalid application ID or contact ID provided.');
    }
    
    try {
        // Query Contact with related Bank_Details__c and Admission__c records
        Contact contact = [
            SELECT Id,
            Azure_Aadhar_Card_Url__c,
            Azure_Class_Ten_Marks_Card_Url__c,
            Azure_Class_Twelve_Marks_Card_Url__c,
            Azure_Passport_Photo_Url__c,
            Azure_Signature_Image_Url__c,
            (SELECT Id, Azure_Bank_Proof_Url__c FROM Bank_Details__r LIMIT 1),
            (SELECT Id, Azure_Admission_Proof_Url__c FROM Admissions__r WHERE Application__c = :applicationId LIMIT 1)
            FROM Contact
            WHERE Id = :contactId
            LIMIT 1
        ];
        
        // Create wrapper instance
        DocumentURLsWrapper wrapper = new DocumentURLsWrapper();
        wrapper.aadharCardUrl = contact.Azure_Aadhar_Card_Url__c;
        wrapper.classTenMarksCardUrl = contact.Azure_Class_Ten_Marks_Card_Url__c;
        wrapper.classTwelveMarksCardUrl = contact.Azure_Class_Twelve_Marks_Card_Url__c;
        wrapper.passportPhotoUrl = contact.Azure_Passport_Photo_Url__c;
        wrapper.signatureImageUrl = contact.Azure_Signature_Image_Url__c;
        wrapper.bankProofUrl = contact.Bank_Details__r.isEmpty() ? null : contact.Bank_Details__r[0].Azure_Bank_Proof_Url__c;
        wrapper.admissionProofUrl = contact.Admissions__r.isEmpty() ? null : contact.Admissions__r[0].Azure_Admission_Proof_Url__c;
        
        // Return whether all URLs are present
        return wrapper.areAllURLsPresent();
    } catch (Exception e) {
        throw new APFS_CustomException('Error checking document URLs: ' + e.getMessage());
    }
} 

/**
* @description  Retrieves a list of missing document URLs for a given application and contact.
*               Queries Contact, Bank_Details__c, and Admission__c to identify missing URLs.
* @param        applicationId  The ID of the application.
* @param        contactId      The ID of the contact associated with the application.
* @return       List of strings containing names of documents with missing URLs.
* @throws       APFS_CustomException  If the application ID or contact ID is invalid or an error occurs during query.
*/
@AuraEnabled
public static List<String> getMissingDocumentURLs(Id applicationId, Id contactId) {
    if (applicationId == null || contactId == null) {
        throw new APFS_CustomException('Invalid application ID or contact ID provided.');
    }
    
    try {
        // Query Contact with related Bank_Details__c and Admission__c records
        Contact contact = [
            SELECT Id,
            Azure_Aadhar_Card_Url__c,
            Azure_Class_Ten_Marks_Card_Url__c,
            Azure_Class_Twelve_Marks_Card_Url__c,
            Azure_Passport_Photo_Url__c,
            Azure_Signature_Image_Url__c,
            (SELECT Id, Azure_Bank_Proof_Url__c FROM Bank_Details__r LIMIT 1),
            (SELECT Id, Azure_Admission_Proof_Url__c FROM Admissions__r WHERE Application__c = :applicationId LIMIT 1)
            FROM Contact
            WHERE Id = :contactId
            LIMIT 1
        ];
        
        // Create wrapper instance
        DocumentURLsWrapper wrapper = new DocumentURLsWrapper();
        wrapper.aadharCardUrl = contact.Azure_Aadhar_Card_Url__c;
        wrapper.classTenMarksCardUrl = contact.Azure_Class_Ten_Marks_Card_Url__c;
        wrapper.classTwelveMarksCardUrl = contact.Azure_Class_Twelve_Marks_Card_Url__c;
        wrapper.passportPhotoUrl = contact.Azure_Passport_Photo_Url__c;
        wrapper.signatureImageUrl = contact.Azure_Signature_Image_Url__c;
        wrapper.bankProofUrl = contact.Bank_Details__r.isEmpty() ? null : contact.Bank_Details__r[0].Azure_Bank_Proof_Url__c;
        wrapper.admissionProofUrl = contact.Admissions__r.isEmpty() ? null : contact.Admissions__r[0].Azure_Admission_Proof_Url__c;
        
        // Return list of missing document names
        return wrapper.getMissingDocumentNames();
    } catch (Exception e) {
        throw new APFS_CustomException('Error retrieving missing document URLs: ' + e.getMessage());
    }
}
}