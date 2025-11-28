/**
* @description       : Shows/Creates available applications in the APFS experience site.
* @author            : owais.ahanger@cloudodyssey.co
* @last modified on  : 05-08-2025
* @last modified by  : girish.kumar@cloudodyssey.co
* Test Class         : APFS_ApplicationControllerTest
*/
public with sharing class APFS_ApplicationController {

    /**
    * @description       : Checks if the user has applied for a specific scholarship, regardless of round or edition.
    * @param userId      : The Id of the user.
    * @param scholarshipRoundId : The Id of the scholarship round.
    * @return List<Application__c> : The existing applications for the scholarship, if found.
    * @throws APFS_CustomException : Exception thrown if there is an error in fetching the application.
    */
    
    @AuraEnabled(cacheable=true)
    public static List<Application__c> hasAppliedForScholarship(Id userId, Id scholarshipRoundId) {
        System.debug('APFS_ApplicationController.hasAppliedForScholarship - Start');
        
        try {
            return getExistingApplication(userId, scholarshipRoundId);} catch (Exception e) { APFS_DebugLogUtility.logError('Class', 'APFS_ApplicationController', 'hasAppliedForScholarship', e.getMessage(), UserInfo.getUserId());throw new APFS_CustomException('Error fetching application: ' + e.getMessage());
                                                                                            } finally {
                                                                                                System.debug('APFS_ApplicationController.hasAppliedForScholarship - End');
                                                                                            }
    }
    
    /**
* @description       : Creates a new application for the user for a specific scholarship round if one does not already exist.
* @param userId      : The Id of the user.
* @param scholarshipRoundId : The Id of the scholarship round.
* @return Application__c : The newly created application.
* @throws APFS_CustomException : Exception thrown if the user has already applied for the scholarship round.
*/
    @AuraEnabled
    public static Application__c createApplication(Id userId, Id scholarshipRoundId) {
        System.debug('APFS_ApplicationController.createApplication - Start');     
        try {
            // Use the common method to check if an application exists
            List<Application__c> existingApplication = checkApplicationForSameScholarshipRound(userId, scholarshipRoundId);
            
            // If an existing application is found, throw an exception
            if (existingApplication != null) {throw new APFS_CustomException('User have already applied for this round.');}
            
            // Get the contact ID from the user ID
            Id contactId = [SELECT ContactId FROM User WHERE Id = :userId LIMIT 1].ContactId;
            
            // Create Application record safely with null checks
            Application__c newApplication = new Application__c(
                Contact__c = String.isNotBlank(contactId) ? contactId : null,
                Scholarship_Round__c = String.isNotBlank(scholarshipRoundId) ? scholarshipRoundId : null,
                Application_External_Status__c = 'Draft',
                OwnerId = String.isNotBlank(userId) ? userId : UserInfo.getUserId()
            );
            
            // Insert only if mandatory values exist
            if(newApplication.Contact__c != null && newApplication.Scholarship_Round__c != null){
                insert newApplication;
            }
            
            System.debug('APFS_ApplicationController.createApplication - Application created: ' + newApplication.Id);
            return newApplication;
        } catch (Exception e) {
            APFS_DebugLogUtility.logError('Class', 'APFS_ApplicationController', 'createApplication', e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('Error creating application: ' + e.getMessage());
        } finally {
            System.debug('APFS_ApplicationController.createApplication - End');
        }
    }
    
    
    
    /**
* @description       : Fetches the existing application for the user and active scholarship round if it exists.
* @param userId      : The Id of the user.
* @param scholarshipRoundId : The Id of the scholarship round.
* @return Application__c : The existing application if found, otherwise null.
* @throws APFS_CustomException : Exception thrown if there is an error in fetching the application.
*/
    private static List<Application__c> checkApplicationForSameScholarshipRound(Id userId, Id scholarshipRoundId) {
        System.debug('APFS_ApplicationController.checkApplicationForSameScholarshipRound - Start');
        
        try {
            // Get the contact ID from the user ID
            Id contactId = [SELECT ContactId FROM User WHERE Id = :userId LIMIT 1].ContactId;
            
            // Check if the application already exists
            List<Application__c> existingApplications = [
                SELECT Id,Name
                FROM Application__c
                WHERE Contact__c = :contactId AND Scholarship_Round__c = :scholarshipRoundId
                ORDER BY CreatedDate ASC
                
            ];
            
            System.debug('APFS_ApplicationController.checkApplicationForSameScholarshipRound - Existing applications count: ' + existingApplications.size());
            return existingApplications.isEmpty() ? null : existingApplications;} 
        catch (Exception e) { 
            APFS_DebugLogUtility.logError('Class', 
                                          'APFS_ApplicationController', 
                                          'checkApplicationForSameScholarshipRound', 
                                          e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('Error fetching existing application: ' + e.getMessage());
            
        } 
        finally {
            System.debug('APFS_ApplicationController.checkApplicationForSameScholarshipRound - End');
        }
    }
    
    /**
* @description       : Fetches the existing application for the user for a specific scholarship, ignoring round and edition.
* @param userId      : The Id of the user.
* @param scholarshipRoundId : The Id of the scholarship round.
* @return List<Application__c> : The existing application(s) if found.
* @throws APFS_CustomException : Exception thrown if there is an error in fetching the application.
*/
    
    private static List<Application__c> getExistingApplication(Id userId, Id scholarshipRoundId) {
        System.debug('APFS_ApplicationController.getExistingApplication - Start');
        
        try {
            
            
            // Step 1: Retrieve the Scholarship Edition ID associated with the Scholarship Round
            Id scholarshipEditionId = [
                SELECT Scholarship_Edition__c 
                FROM Scholarship_Round__c 
                WHERE Id = :scholarshipRoundId 
                LIMIT 1
            ].Scholarship_Edition__c;
            
            // Step 2: Retrieve the Scholarship ID associated with the Scholarship Edition
            Id scholarshipId = [
                SELECT Scholarship__c 
                FROM Scholarship_Edition__c 
                WHERE Id = :scholarshipEditionId 
                LIMIT 1
            ].Scholarship__c;
            
            if (scholarshipId == null) {throw new APFS_CustomException('No scholarship found for the provided scholarship round.');
                                       }
            
            // Fetch the contact ID associated with the user
            Id contactId = [SELECT ContactId FROM User WHERE Id = :userId LIMIT 1].ContactId;
            
            // Check if there are any existing applications for this scholarship, ignoring the round and edition
            List<Application__c> existingApplications = [
                SELECT Id, Name,Contact__c,Application_External_Status__c, Is_Renewal_Application__c,Scholarship_Round__c,CreatedDate,Withdraw_Requested_by_Student__c,Number_of_Times_Edited__c,Scholarship_Round__r.Round_End_Date__c
                FROM Application__c
                WHERE Contact__c = :contactId 
                AND Scholarship_Round__r.Scholarship_Edition__r.Scholarship__c =:scholarshipId
                ORDER BY CreatedDate ASC
            ];
            
            System.debug('APFS_ApplicationController.getExistingApplication - Existing applications count: ' + existingApplications.size());
            return existingApplications;} catch (Exception e) { APFS_DebugLogUtility.logError('Class', 'APFS_ApplicationController', 'getExistingApplication', e.getMessage(), UserInfo.getUserId());throw new APFS_CustomException('Error fetching existing application: ' + e.getMessage());
                                                              } finally {
                                                                  System.debug('APFS_ApplicationController.getExistingApplication - End');
                                                              }
    }
    
    
    /**
* @description       : Checks if there is an offer for the given application.
* @param applicationId : The Id of the application to check for offers.
* @return Boolean : Returns true if there is an offer, otherwise false.
* @throws APFS_CustomException : Exception thrown if there is an error in fetching the active offer.
*/
    
    @AuraEnabled(cacheable=true)
    public static Boolean hasActiveOffer(String applicationId) {
        System.debug('APFS_ApplicationController.hasActiveOffer - Start');
        
        try {
            // Query to count the offers for the application
            Integer offerCount = [
                SELECT COUNT() 
                FROM Application_Offer_Relation__c 
                WHERE Application__c = :applicationId 
                AND (Application__r.Application_Internal_Status__c = 'Offer Letter Issued' OR Application__r.Application_External_Status__c='Offer Documents Under Review' OR Application__r.Application_External_Status__c='Disbursement Complete' OR Application__r.Application_External_Status__c='Disbursement Fail' OR Application__r.Application_External_Status__c='Offer Document Needs Resubmission')
            ];
            System.debug('APFS_ApplicationController.hasActiveOffer -offers count: ' + offerCount);
            return offerCount > 0;} catch (Exception e) {APFS_DebugLogUtility.logError('Class', 'APFS_ApplicationController', 'hasActiveOffer', e.getMessage(), UserInfo.getUserId());throw new APFS_CustomException('Error occurred while fetching active offer: ' + e.getMessage());
                                                        } finally {
                                                            System.debug('APFS_ApplicationController.hasActiveOffer - End');
                                                        }
    }
    
    /**
* @description       : Creates a renewal application, an associated Admission record, and uploads files for the renewal application , i.e Proof Of Admission.
* @param parentApplicationId  : The Id of the parent application.
* @param applicationInternalStatus : The internal status to set on the new application.
* @param applicationExternalStatus : The external status to set on the new application.
* @param admissionDetails : Map containing the details for the admission record fields.
* @param base64DataList : List of Base64 encoded file data.
* @param fileNameList : List of file names for the files being uploaded.
* @param documentTypeList : List of document types for each file.
* @throws APFS_CustomException : Exception thrown if there is an error in creating the renewal application or uploading files.
*/
    
    @AuraEnabled
    public static String createRenewalApplication(Id parentApplicationId,
                                                  Map<String, Object> admissionDetails,
                                                  List<String> base64DataList, 
                                                  List<String> fileNameList, 
                                                  List<String> documentTypeList,
                                                  Boolean isMaterialChange,
                                                  String isMaterialChangeCaseDescription,
                                                  String fullAmountReceived,
                                                  String partialScholarshipAmount,
                                                  String scholarshipUsage,
                                                  String scholarshipUsageOther,
                                                  String amountSufficiency,
                                                  String scholarshipImpact,
                                                  String scholarshipImpactOther,
                                                  String mostHelpfulUsage,
                                                  String sufficencyOtherTextValue)  {
                                                      System.debug('APFS_ApplicationController.createRenewalApplication - Start');
                                                      
                                                      // Check if required parameters are provided
                                                      if (parentApplicationId == null) { throw new APFS_CustomException('Invalid parameters for creating renewal application.');
                                                                                       }
                                                      Savepoint sp;
                                                      try {
                                                          sp = Database.setSavepoint();
                                                          
                                                          
                                                          // Fetch parent application details
                                                          List<Application__c> parentApplicationInfo = [
                                                              SELECT Scholarship_Round__c, Contact__c, OwnerId 
                                                              FROM Application__c 
                                                              WHERE Id = :parentApplicationId 
                                                              LIMIT 1
                                                          ];
                                                          if (parentApplicationInfo.isEmpty()) { throw new APFS_CustomException('Parent application not found.');
                                                                                               }
                                                          
                                                          //Check if application is eligible for renewal
                                                          if (!isEligibleForRenewal(parentApplicationId)) {
                                                              throw new APFS_CustomException('The application is not eligible for renewal.');
                                                          }
                                                          
                                                          Decimal parsedAmount = String.isNotBlank(partialScholarshipAmount) ? Decimal.valueOf(partialScholarshipAmount) : null;
                                                          
                                                          
                                                          
                                                          // Create the renewal application
                                                          Application__c renewalApplication = new Application__c(
                                                              Parent_Renewal_Application__c = parentApplicationId,
                                                              Contact__c = parentApplicationInfo[0].Contact__c,
                                                              Scholarship_Round__c = parentApplicationInfo[0].Scholarship_Round__c,
                                                              OwnerId = parentApplicationInfo[0].OwnerId,
                                                              Is_Renewal_Application__c = true,
                                                              Is_Consent_Given__c=true,
                                                              Submission_Date__c=DateTime.now(),
                                                              Application_External_Status__c = 'Draft',
                                                              Application_Internal_Status__c = 'To Be Reviewed',
                                                              //2025
                                                              Full_Amount_Received__c = fullAmountReceived,
                                                              Partial_Amount_Received__c = parsedAmount,
                                                              Scholarship_Usage__c = scholarshipUsage,
                                                              Scholarship_Usage_Other__c = scholarshipUsageOther,
                                                              Amount_Sufficiency__c = amountSufficiency,
                                                              Scholarship_Impact__c = scholarshipImpact,
                                                              Scholarship_Impact_Other__c = scholarshipImpactOther,
                                                              Most_Helpful_Scholarship_Use__c=mostHelpfulUsage,
                                                              Amount_Sufficiency_Other__c=sufficencyOtherTextValue
                                                          );
                                                          
                                                          insert renewalApplication;
                                                          System.debug('APFS_ApplicationController.createRenewalApplication - Renewal application created: ' + renewalApplication.Id);
                                                          
                                                          // Call method to create Admission record for the renewal application
                                                          createAdmissionRecord(renewalApplication.Id,parentApplicationInfo[0].Contact__c,admissionDetails,isMaterialChange);
                                                          system.debug('Parent uploadFilesToServer'+parentApplicationInfo[0].Contact__c);
                                                          // Call method to upload  admission files for the renewal application
                                                          uploadFilesToServer( base64DataList, fileNameList, documentTypeList, renewalApplication.Id ,parentApplicationInfo[0].Contact__c);
                                                          
                                                          // Associate active offer from the parent application to the renewal application,
                                                          // If there's no change in course duration
                                                          // If there's change in courseduration, new offer will be created once confirmed by SST
                                                          // Untill use parent application active offer
                                                          
                                                          // Get Parent Application Offer Id
                                                          system.debug('Parent Application');
                                                          List<Application_Offer_Relation__c> activeOffersWithBalance = [
                                                              SELECT Offer__c 
                                                              FROM Application_Offer_Relation__c 
                                                              WHERE Application__c = :parentApplicationId 
                                                              AND Is_Active_Offer__c = true 
                                                              AND Offer_Balance_Amount__c > 0 
                                                              AND Offer_End_Date__c >= :Date.today()
                                                              ORDER BY CreatedDate DESC
                                                              LIMIT 1
                                                          ];
                                                          
                                                          if (activeOffersWithBalance.isEmpty()) {throw new APFS_CustomException('No active offer with a balance found for the parent application.');
                                                                                                 }
                                                          
                                                          Application_Offer_Relation__c newRelation = new Application_Offer_Relation__c();
                                                          newRelation.Application__c = renewalApplication.Id;
                                                          newRelation.Offer__c = activeOffersWithBalance[0].Offer__c;
                                                          
                                                          insert newRelation;
                                                          System.debug('APFS_ApplicationController.createRenewalApplication - Associated offer created for renewal application.');
                                                          
                                                          
                                                          
                                                          //Raise a ticket if change in admission course duration
                                                          if(isMaterialChange){ createMaterialChangeCase(renewalApplication.Id, parentApplicationInfo[0].Contact__c,isMaterialChangeCaseDescription);
                                                                              }
                                                          renewalApplication.Application_External_Status__c='Submitted';
                                                          update renewalApplication;
                                                          return renewalApplication != null ? renewalApplication.Id : null;} catch (Exception e) {Database.rollback(sp); // Roll back the transaction if any error occurs
                                                                                                                                                  APFS_DebugLogUtility.logError('Class', 'APFS_ApplicationController', 'createRenewalApplication', e.getMessage(), UserInfo.getUserId());
                                                                                                                                                  throw new APFS_CustomException('Error creating renewal application: ' + e.getMessage());
                                                                                                                                                 } finally {
                                                                                                                                                     System.debug('APFS_ApplicationController.createRenewalApplication - End');
                                                                                                                                                 }
                                                  }
    
    
    /**
* @description       : Creates an Admission record based on the details provided in a map.
* @param applicationId : The Id of the renewal application.
* @param contactId : The Id of the contact associated with the admission.
* @param admissionDetails : A map containing admission field details as key-value pairs.
* @throws APFS_CustomException : Throws an exception if there is an error during the creation of the admission record.
*/
    @TestVisible
    private static void createAdmissionRecord(Id applicationId, Id contactId, Map<String, Object> admissionDetails,Boolean isMaterialChange) {
        // Check for null or empty values in applicationId, contactId, and admissionDetails
        if (applicationId == null || contactId == null || admissionDetails == null || admissionDetails.isEmpty()) {throw new APFS_CustomException('Invalid admission details.');
                                                                                                                  }
        
        Admission__c newAdmission = new Admission__c();
        newAdmission.Application__c = applicationId;
        newAdmission.Contact__c = contactId;
        newADmission.Is_Material_Change__c=isMaterialChange;
        newAdmission.Is_Active__c=true;
        
        
        if (admissionDetails.containsKey('state') && !String.isEmpty((String) admissionDetails.get('state'))) {
            newAdmission.Institute_State__c = (String) admissionDetails.get('state');
        }
        if (admissionDetails.containsKey('district') && !String.isEmpty((String) admissionDetails.get('district'))) {
            newAdmission.Institute_District__c = (String) admissionDetails.get('district');
        }
        
        if (admissionDetails.containsKey('instituteName') && !String.isEmpty((String) admissionDetails.get('instituteName'))) {
            newAdmission.Name_Of_The_Institute__c = (String) admissionDetails.get('instituteName');
        }
        
        // Check and set the Other Name of Institute field
        if (admissionDetails.containsKey('otherInstituteName') && !String.isEmpty((String) admissionDetails.get('otherInstituteName'))) {
            newAdmission.Other_Name_Of_Institute__c = (String) admissionDetails.get('otherInstituteName');
        }
        
        // Check and set the Course Type field
        if (admissionDetails.containsKey('courseType') && !String.isEmpty((String) admissionDetails.get('courseType'))) {
            newAdmission.Course_Type__c = (String) admissionDetails.get('courseType');
        }
        
        // Check and set the Course Category field
        if (admissionDetails.containsKey('courseCategory') && !String.isEmpty((String) admissionDetails.get('courseCategory'))) {
            newAdmission.Course_Category__c = (String) admissionDetails.get('courseCategory');
        }
        
        // Check and set the Other Course Category field
        if (admissionDetails.containsKey('otherCourseCategory') && !String.isEmpty((String) admissionDetails.get('otherCourseCategory'))) {
            newAdmission.Other_Course_Category__c = (String) admissionDetails.get('otherCourseCategory');
        }
        
        // Check and set the Course Name field
        if (admissionDetails.containsKey('courseName') && !String.isEmpty((String) admissionDetails.get('courseName'))) {
            newAdmission.Course_Name__c = (String) admissionDetails.get('courseName');
        }
        
        // Check and set the Course System field
        if (admissionDetails.containsKey('courseSystem') && !String.isEmpty((String) admissionDetails.get('courseSystem'))) {
            newAdmission.Course_System__c = (String) admissionDetails.get('courseSystem');
        }
        
        // Check and set the Course Duration field
        if (admissionDetails.containsKey('courseDuration') && admissionDetails.get('courseDuration') != null) {
            newAdmission.Course_Duration_In_Years__c = (String) admissionDetails.get('courseDuration');
        }
        
        // Check and set the Course Start Date field
        if (admissionDetails.containsKey('courseStartDate') && admissionDetails.get('courseStartDate') != null) {
            newAdmission.Course_Start_Date__c = (String) admissionDetails.get('courseStartDate');
        }
        
        // Check and set the Year of Studying field
        if (admissionDetails.containsKey('yearOfStudying') && admissionDetails.get('yearOfStudying') != null) {
            newAdmission.Course_Year_Of_Studying__c = (String) admissionDetails.get('yearOfStudying');
        }
        
        // Attempt to insert the new admission record, handling any exceptions
        try {
            insert newAdmission;System.debug('New admission record created with ID: ' + newAdmission.Id);} catch (Exception e) {APFS_DebugLogUtility.logError('Class', 'APFS_ApplicationController', 'createAdmissionRecord', e.getMessage(), UserInfo.getUserId());throw new APFS_CustomException('Error creating admission record: ' + e.getMessage());
                                                                                                                               }
    }
    
    
    /**
* @description to handle file upload and association with the contact and application id.
*              Supports single and multiple file uploads.
* @param base64DataList A list of Base64 encoded file data.
* @param fileNameList A list of file names corresponding to the files being uploaded.
* @param documentTypeList A list of document types corresponding to the files being uploaded (e.g., "Proof Of Admission").
* @throws APFS_CustomException If any error occurs during the file upload process.
*/
    
    @TestVisible
    private static void  uploadFilesToServer(List<String> base64DataList, List<String> fileNameList, List<String> documentTypeList, Id applicationId , Id contactId) {
        
        if (base64DataList == null || base64DataList.isEmpty()) { throw new APFS_CustomException('File data cannot be empty.');
                                                                }
        if (fileNameList == null || fileNameList.isEmpty()) { throw new APFS_CustomException('File name cannot be empty.');
                                                            }
        if (documentTypeList == null || documentTypeList.isEmpty()) {throw new APFS_CustomException('Document type cannot be empty.');
                                                                    }
        if (applicationId == null) {throw new APFS_CustomException('Application not found.');
                                   }
        if (contactId == null) { throw new APFS_CustomException('Contact not found.');
                               }
        
        
        try {
            
            // Iterate over the list of files and process each file
            for (Integer i = 0; i < base64DataList.size(); i++) {
                String base64Data = base64DataList[i];
                String fileName = fileNameList[i];
                String documentType = documentTypeList[i];
                
                // Create the new ContentVersion (file upload)
                ContentVersion contentVersion = createContentVersion(base64Data, fileName, documentType,applicationId, contactId);
                
                // Link the uploaded file to the contact and application
                linkFileToContact(contentVersion, contactId);}} catch (Exception ex) {throw new APFS_CustomException('An unexpected error occurred during the file upload process: ' + ex.getMessage());
                                                                                     }
    }
    
    
    /**
* @description Creates a new ContentVersion (file) in Salesforce.
* @param base64Data The Base64 encoded file data.
* @param fileName The name of the file being uploaded.
* @param documentType The type of document being uploaded (e.g., "Proof Of Admission").
* @param contactId The Id of the contact to associate the file with.
* @param applicationId The Id of the application to associate the file with.
* @return ContentVersion The newly created ContentVersion object.
* @throws APFS_CustomException If the file creation fails.
*/
    
    private static ContentVersion createContentVersion(String base64Data, String fileName, String documentType,Id applicationId, Id contactId) {
        try {
            ContentVersion contentVersion = new ContentVersion();
            contentVersion.VersionData = EncodingUtil.base64Decode(base64Data);
            contentVersion.Title = fileName;
            contentVersion.PathOnClient = fileName;
            contentVersion.Applicant_Document_Type__c = documentType;
            contentVersion.Contact__c = contactId;
            contentVersion.Application__c=applicationId;
            contentVersion.Applicant_Document_Status__c = 'Uploaded';
            
            // Network association for test environments
            if (Test.isRunningTest()) {
                Id networkId = [SELECT Id FROM Network LIMIT 1].Id;
                contentVersion.NetworkId = networkId;
            }
            
            insert contentVersion;
            return contentVersion;} catch (Exception ex) {throw new APFS_CustomException('Failed to create the new file: ' + ex.getMessage());
                                                         }
    }
    
    /**
* @description Creates a ContentDocumentLink to associate the file with the contact.
* @param contentDocumentId The ContentDocumentId of the file.
* @param contactId The Id of the contact to link the file to.
* @throws APFS_CustomException If the link creation fails.
*/
    
    private static void linkFileToContact(ContentVersion contentVersion , Id contactId) {
        try {
            ContentDocumentLink contentDocumentLink = new ContentDocumentLink();
            contentDocumentLink.ContentDocumentId = [
                SELECT ContentDocumentId 
                FROM ContentVersion 
                WHERE Id = :contentVersion.Id
            ].ContentDocumentId;
            contentDocumentLink.LinkedEntityId = contactId;
            contentDocumentLink.ShareType = 'V'; // Viewer permission
            contentDocumentLink.Visibility = 'AllUsers';
            insert contentDocumentLink;} catch (Exception ex) {throw new APFS_CustomException('Failed to associate the uploaded file with the contact: ' + ex.getMessage());
                                                              }
    }
    
    
    /**
* @description       : Checks if an application qualifies for renewal based on specific conditions.
* @param applicationId : The Id of the application to check.
* @return Boolean : Returns true if the application qualifies for renewal, otherwise false.
* @throws APFS_CustomException : Exception thrown if there is an error in fetching renewal eligibility.
*/
    
    
    //Changes done on 21/07/2025 by Girish to change the renewal application based on last year internal status by removing 6 months waiting period
    @AuraEnabled(cacheable=true)
    public static Boolean isEligibleForRenewal(Id applicationId) {
        try {
            // Fetch the current application
            Application__c currentApplication = [
                SELECT Application_External_Status__c, Application_Internal_Status__c
                FROM Application__c 
                WHERE Id = :applicationId 
                LIMIT 1
            ];
            
            // NEW: Internal status must be 'Sent for Renewal' AND external status must be 'Disbursement Complete'
            if (currentApplication.Application_Internal_Status__c != 'Renewal Notification Sent' || 
                currentApplication.Application_External_Status__c != 'Disbursement Complete') {return false;
                                                                                              }
            
            // Check if the application has an existing child/renewal application
            Integer childCount = [
                SELECT COUNT() 
                FROM Application__c 
                WHERE Parent_Renewal_Application__c = :applicationId
            ];
            
            if (childCount > 0) {return false;
                                }
            
            // Check if the parent application has an active offer with a balance greater than 0
            // and if the current date is less than or equal to the offer's end date
            List<Application_Offer_Relation__c> activeOffersWithBalance = [
                SELECT Offer__c 
                FROM Application_Offer_Relation__c 
                WHERE Application__c = :applicationId 
                AND Is_Active_Offer__c = true 
                AND Offer_Balance_Amount__c > 0
                AND Offer_End_Date__c >= :Date.today()
                LIMIT 1
            ];
            
            if (activeOffersWithBalance.isEmpty()) {
                return false;
            }
            
            // Check the most recent disbursement transaction date
            Disbursement__c latestDisbursement = [
                SELECT Transaction_Posting_Date__c
                FROM Disbursement__c
                WHERE Application__c = :applicationId AND Transaction_Successful__c = true
                ORDER BY Transaction_Posting_Date__c DESC
                LIMIT 1
            ];
            
            if (latestDisbursement == null || latestDisbursement.Transaction_Posting_Date__c == null) {return false;}
            
            
            return true;
            
        } catch (Exception e) {
            APFS_DebugLogUtility.logError('Class', 'APFS_ApplicationController', 'isEligibleForRenewal', e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('Error checking renewal eligibility: ' + e.getMessage());
        }
    } 
    
    
    
    /**
* @description       : Creates a Case for material change when required.
* @param applicationId : The Id of the renewal application.
* @param contactId : The Id of the contact associated with the case.
* @param caseDescription : The description of the case to be created.
* @throws APFS_CustomException : Throws an exception if there is an error during the creation of the case.
*/
    @TestVisible
    private static void createMaterialChangeCase(Id applicationId, Id contactId, String caseDescription) {
        try {
            Case newCase = new Case(
                Subject = 'Change In Admission Course Duration',
                Description = caseDescription,
                Origin = 'Scholarship Portal',
                Status = 'New',
                Application__c = applicationId,
                ContactId = contactId,
                OwnerId = UserInfo.getUserId()
            );
            insert newCase;System.debug('New case created with ID: ' + newCase.Id);} catch (Exception e) {APFS_DebugLogUtility.logError('Class', 'APFS_ApplicationController', 'createMaterialChangeCase', 'Error creating case for material change: ' + e.getMessage(), UserInfo.getUserId());throw new APFS_CustomException('Error creating case for material change: ' + e.getMessage());
                                                                                                         }
    }
    
    
    
    /**
* @description       : Retrieves the disbursement history for the given application IDs with a successful transaction status.
* @param applicationIds : List of application IDs for which the disbursement history is to be fetched.
* @return List<Disbursement__c> : List of disbursement records with successful transaction status.
* @throws APFS_CustomException : Custom exception thrown if any error occurs during the fetch process.
*/
    @AuraEnabled(cacheable=true)
    public static List<Disbursement__c> getSuccessfulDisbursements(List<Id> applicationIds) {
        
        if (applicationIds == null || applicationIds.isEmpty()) {
            throw new APFS_CustomException('No application IDs provided.');
        }
        
        try {
            // Fetching disbursement records with a successful transaction status
            List<Disbursement__c> successfulDisbursements = [
                SELECT Id, Application__c,Application__r.Name, Transaction_Posting_Date__c, Payment_Amount__c, Transaction_Id__c, Transaction_Successful__c
                FROM Disbursement__c
                WHERE Application__c IN :applicationIds AND Transaction_Successful__c =true
                ORDER BY Transaction_Posting_Date__c ASC
            ];
            
            // Log the number of records fetched
            System.debug('APFS_ApplicationController.getDisbursementHistory - Records fetched: ' + successfulDisbursements.size());
            return successfulDisbursements;} catch (Exception e) {APFS_DebugLogUtility.logError('Class', 'APFS_ApplicationController', 'getDisbursementHistory', e.getMessage(), UserInfo.getUserId());throw new APFS_CustomException('Error fetching disbursement history: ' + e.getMessage());
                                                                 }
    }
    
    
}