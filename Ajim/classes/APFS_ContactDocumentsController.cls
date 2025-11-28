/*
 * The APFS_ContactDocumentsController class provides several AuraEnabled methods to retrieve 
 * and manage files and related data for contacts and applications in Salesforce.
 * 
 * Key Functions:
 * - Retrieve file data for a specific ContentVersion in base64 format.
 * - Fetch active admission records linked to a contact and application.
 * - Retrieve bank details for a contact associated with a given application.
 * - Get the current user's profile name.
 * - Update the status and comments for a specific file.
 * - Fetch filtered and resubmission documents based on document type and status.
 * - Identify missing document types based on an application and contact's data.
 */
public without sharing class APFS_ContactDocumentsController {
	/**
     * Retrieves base64 encoded file data and file extension for the given ContentVersion Id.
     * @param contentVersionId The Id of the ContentVersion record.
     * @return A serialized JSON containing the base64 encoded file data and file extension.
     */
    @AuraEnabled(Cacheable=true)
    public static String getFileData(Id contentVersionId) {
        ContentVersion cv = [
            SELECT VersionData, FileExtension
            FROM ContentVersion
            WHERE Id = :contentVersionId
            LIMIT 1
        ];
        
        // Convert the binary VersionData to a base64 string
        Blob fileBlob = cv.VersionData;
        String base64Data = EncodingUtil.base64Encode(fileBlob);
        
        // Return the base64 encoded data and file extension
        return JSON.serialize(new Map<String, Object>{
            'base64Data' => base64Data,
                'fileExtension' => cv.FileExtension
                });
    }
    /**
     * Fetches the active admission record for a given contact and application.
     * @param contactId The Id of the Contact.
     * @param applicationId The Id of the Application.
     * @return A list of active Admission records.
     */
    
    @AuraEnabled(cacheable=false)
    public static List<Admission__c> getAdmissionRecords(Id contactId,Id applicationId) {
        List<Admission__c> admissionRecords = new List<Admission__c>();
        try {
            admissionRecords = [SELECT Id,Is_Active__c,Is_Material_Change__c, Application__c,Course_Type__c,Course_Year_Of_Studying__c,Course_Start_Date__c,College_Student_Id__c,Accommodation_Type__c, Contact__c,Course_Duration_In_Years__c,Year_Of_Admission__c, Name_Of_The_Institute__c, Other_Name_Of_Institute__c,Institute_State__c, Institute_District__c,Course_Name__c, Course_System__c,Course_Category__c,Other_Course_Category__c
                                FROM Admission__c
                                WHERE Contact__c = :contactId
                                AND Application__c =:applicationId
                                AND Is_Active__c = true
                                ORDER by CreatedDate DESC LIMIT 1];
            system.debug('Admiss ::: '+admissionRecords);
        } catch (Exception e) {APFS_DebugLogUtility.logError('Class', 'APFS_ContactDocumentsController', 'getAdmissionRecords', e.getMessage(), UserInfo.getUserId());
			throw new APFS_CustomException(e.getMessage());
        }
        return admissionRecords;
    }
    /**
     * Retrieves the bank details for a contact associated with a given application.
     * @param applicationId The Id of the Application.
     * @return A list of Bank_Detail records.
     */
    @AuraEnabled(cacheable=false)
    public static List<Bank_Detail__c> getBankDetail(String applicationId) {
        List<Bank_Detail__c> bankDetail = new List<Bank_Detail__c>();
        Id contactId = [SELECT Id, Name, 
                            (SELECT Id FROM Applications__r WHERE Id =: applicationId) 
                            FROM Contact 
                            WHERE Id IN (SELECT Contact__c FROM Application__c WHERE Id =: applicationId)][0].Id;
        if (String.isEmpty(contactId)) {throw new APFS_CustomException('Contact ID cannot be null or empty.');
        }
        try {
            bankDetail = [
                SELECT Id, Name,Account_Holder_Name__c, Parent_Guardian_Name__c, Bank_Ifsc_Code__c, Bank_Account_Type__c,Other_Bank_Account_Type__c,Encrypted_Bank_Account_Number__c,Branch_Name__c
                FROM Bank_Detail__c
                WHERE Contact__c = :contactId limit 1]; } catch (Exception e) {APFS_DebugLogUtility.logError('Class', 'APFS_ContactDocumentsController', 'getBankDetail', e.getMessage(), UserInfo.getUserId()); throw new APFS_CustomException(e.getMessage());
        }
        return bankDetail;
    }
    /**
     * Retrieves the profile name of the current user.
     * @return The profile name of the current user.
     */
    @AuraEnabled(cacheable=true)
    public static String getCurrentUserProfileName() {
        try {
            User currentUser = [SELECT Profile.Name FROM User WHERE Id = :UserInfo.getUserId()];
            return currentUser.Profile.Name; } catch (Exception e) {APFS_DebugLogUtility.logError('Class', 'APFS_ContactDocumentsController', 'getCurrentUserProfileName', e.getMessage(), UserInfo.getUserId()); throw new APFS_CustomException(e.getMessage());
        }
    }
     /**
     * Updates the document status and comment for a given ContentVersion.
     * @param contentVersionId The Id of the ContentVersion.
     * @param status The new document status.
     * @param comment Additional comment to add to the document.
     */
    @AuraEnabled
    public static void updateFileStatus(String contentVersionId, String status, String comment) {
        try {
            ContentVersion contentVersion = [SELECT Id, Applicant_Document_Status__c, Application_Document_Comment__c FROM ContentVersion WHERE Id = :contentVersionId LIMIT 1];
            
            contentVersion.Applicant_Document_Status__c = status;
            if (comment != null) {
                contentVersion.Application_Document_Comment__c = comment;
                contentVersion.Applicant_Document_Status__c = status;
            }
            
            update contentVersion; } catch (Exception e) {APFS_DebugLogUtility.logError('Class', 'APFS_ContactDocumentsController', 'updateFileStatus', e.getMessage(), UserInfo.getUserId()); throw new APFS_CustomException('Error updating the document status: ' + e.getMessage());
        }
    }
    public class ContentVersionWrapper {
        @AuraEnabled 
        public List<ContentVersion> documents { get; set; }
        public ContentVersionWrapper() {
            this.documents = new List<ContentVersion>();
        }
    }
     /**
     * Retrieves a filtered list of ContentVersion documents associated with a specific 
     * application. It fetches documents linked to the contact related to the application, 
     * excluding certain document types.
     *
     * @param applicationId The Id of the application for which documents are being fetched.
     * @return ContentVersionWrapper A wrapper containing a list of filtered ContentVersion documents.
     */
    @AuraEnabled(cacheable=true)
    public static ContentVersionWrapper getFilteredDocuments(Id applicationId) {
        ContentVersionWrapper resultWrapper = new ContentVersionWrapper();
        
        try {
            Id contactId = [SELECT Id, Name, 
                            (SELECT Id FROM Applications__r WHERE Id =: applicationId) 
                            FROM Contact 
                            WHERE Id IN (SELECT Contact__c FROM Application__c WHERE Id =: applicationId)][0].Id;
            List<ContentDocumentLink> contentDocumentLinks = [
                SELECT ContentDocumentId
                FROM ContentDocumentLink
                WHERE LinkedEntityId = :contactId
            ];
            Set<Id> contentDocumentIds = new Set<Id>();
            for (ContentDocumentLink link : contentDocumentLinks) {
                contentDocumentIds.add(link.ContentDocumentId);
            }
            
            // Fetch ContentVersion records based on Contact Only
            if (!contentDocumentIds.isEmpty()) {
                List<ContentVersion> contactDocuments = [
                    SELECT Id, Contact__c, Title, Applicant_Document_Type__c, Applicant_Document_Status__c, Application__c, 
                    FileType, FileExtension, ContentDocumentId, ContentUrl, VersionNumber, Application_Document_Comment__c,Contact__r.Is_Aadhaar_Available__c
                    FROM ContentVersion
                    WHERE ContentDocumentId IN :contentDocumentIds
                    AND IsLatest = true
                    AND Applicant_Document_Type__c!=Null
                    AND Applicant_Document_Type__c != 'College Admission Proof'
                    AND Applicant_Document_Type__c != 'College Fee Receipt'
                    AND Applicant_Document_Type__c != 'Offer Letter'
                    AND Applicant_Document_Type__c != 'Signed Scholarship Agreement'
                    Order by Applicant_Document_Type__c asc
                ];
                resultWrapper.documents.addAll(contactDocuments);
            }
            
            // Fetch ContentVersion records based on Application
            if (applicationId != null) {
                List<ContentVersion> applicationDocuments = [
                    SELECT Id, Contact__c, Title, Applicant_Document_Type__c, Applicant_Document_Status__c, Application__c, 
                    FileType, FileExtension, ContentDocumentId, ContentUrl, VersionNumber, Application_Document_Comment__c, Application__r.Id,Contact__r.Is_Aadhaar_Available__c
                    FROM ContentVersion
                    WHERE Application__c = :applicationId
                    AND ContentDocumentId IN :contentDocumentIds
                    AND IsLatest = true
                    AND Applicant_Document_Type__c!=Null
                    AND (Applicant_Document_Type__c = 'College Admission Proof' 
                         OR Applicant_Document_Type__c = 'College Fee Receipt' 
                         OR Applicant_Document_Type__c = 'Offer Letter'
                         OR Applicant_Document_Type__c = 'Signed Scholarship Agreement')
                    Order by Applicant_Document_Type__c asc
                ];
                resultWrapper.documents.addAll(applicationDocuments);
            }
            
            System.debug('Combined Documents: ' + resultWrapper.documents);
            
        } catch (Exception e) {APFS_DebugLogUtility.logError('Class', 'APFS_ContactDocumentsController', 'getFilteredDocuments', e.getMessage(), UserInfo.getUserId());
            System.debug('Error occurred: ' + e.getMessage());
           	throw new APFS_CustomException(e.getMessage());
        }
        return resultWrapper;
    }

    @AuraEnabled(cacheable=true)
    public static ContentVersionWrapper getFilteredDocumentForApplication(Id applicationId) {
        ContentVersionWrapper resultWrapper = new ContentVersionWrapper();
        
        try {
            
             // Get Application Created Date
            Application__c app = [
                SELECT Id, CreatedDate, Contact__c 
                FROM Application__c 
                WHERE Id = :applicationId
                LIMIT 1
            ];
            Datetime applicationCreatedDate = app.CreatedDate;

            Id contactId = [SELECT Id, Name, 
                            (SELECT Id FROM Applications__r WHERE Id =: applicationId) 
                            FROM Contact 
                            WHERE Id IN (SELECT Contact__c FROM Application__c WHERE Id =: applicationId)][0].Id;
            List<ContentDocumentLink> contentDocumentLinks = [
                SELECT ContentDocumentId
                FROM ContentDocumentLink
                WHERE LinkedEntityId = :contactId
            ];
            Set<Id> contentDocumentIds = new Set<Id>();
            for (ContentDocumentLink link : contentDocumentLinks) {
                contentDocumentIds.add(link.ContentDocumentId);
            }
            
            // Fetch ContentVersion records based on Contact Only
            if (!contentDocumentIds.isEmpty()) {
                List<ContentVersion> contactDocuments = [
                    SELECT Id, Contact__c, Title, Applicant_Document_Type__c, Applicant_Document_Status__c,
                        Application__c, FileType, FileExtension, ContentDocumentId, ContentUrl,
                        VersionNumber, Application_Document_Comment__c, Contact__r.Is_Aadhaar_Available__c,
                        CreatedDate
                    FROM ContentVersion
                    WHERE ContentDocumentId IN :contentDocumentIds
                    AND IsLatest = true
                    AND Applicant_Document_Type__c != null
                    AND Applicant_Document_Type__c NOT IN ('Offer Letter', 'Signed Scholarship Agreement')
                    AND CreatedDate >= :applicationCreatedDate 
                    ORDER BY Applicant_Document_Type__c ASC
                ];
                system.debug('Contact Documents ::: '+ contactDocuments);
                resultWrapper.documents.addAll(contactDocuments);
            }
            
            // Fetch ContentVersion records based on Application
            if (applicationId != null) {
                List<ContentVersion> applicationDocuments = [
                    SELECT Id, Contact__c, Title, Applicant_Document_Type__c, Applicant_Document_Status__c, Application__c, 
                    FileType, FileExtension, ContentDocumentId, ContentUrl, VersionNumber, Application_Document_Comment__c, Application__r.Id,Contact__r.Is_Aadhaar_Available__c
                    FROM ContentVersion
                    WHERE Application__c = :applicationId
                    AND ContentDocumentId IN :contentDocumentIds
                    AND IsLatest = true
                    AND Applicant_Document_Type__c!=Null
                    AND (
                          Applicant_Document_Type__c = 'Offer Letter'
                         OR Applicant_Document_Type__c = 'Signed Scholarship Agreement')
                    Order by Applicant_Document_Type__c asc
                ];
                resultWrapper.documents.addAll(applicationDocuments);
            }
            
            System.debug('Combined Documents: ' + resultWrapper.documents);
            
        } catch (Exception e) {APFS_DebugLogUtility.logError('Class', 'APFS_ContactDocumentsController', 'getFilteredDocuments', e.getMessage(), UserInfo.getUserId());
            System.debug('Error occurred: ' + e.getMessage());
           	throw new APFS_CustomException(e.getMessage());
        }
        return resultWrapper;
    }
    /**
     * Retrieves re-submission documents for a given application, focusing on documents 
     * that were rejected and are associated with the contact and application.
     *
     * @param applicationId The Id of the application for which re-submission documents are being fetched.
     * @return ContentWrapper A wrapper containing a list of re-submission ContentVersion documents.
     */
    @AuraEnabled(cacheable=true)
    public static ContentWrapper getReSubmissionDocuments(Id applicationId) {
        ContentWrapper resultWrapper = new ContentWrapper();
        
        try {
            Id contactId = [SELECT Id, Name, 
                            (SELECT Id FROM Applications__r WHERE Id =: applicationId) 
                            FROM Contact 
                            WHERE Id IN (SELECT Contact__c FROM Application__c WHERE Id =: applicationId)][0].Id;
            List<ContentDocumentLink> contentDocumentLinks = [
                SELECT ContentDocumentId
                FROM ContentDocumentLink
                WHERE LinkedEntityId = :contactId
            ];
            Set<Id> contentDocumentIds = new Set<Id>();
            for (ContentDocumentLink link : contentDocumentLinks) {
                contentDocumentIds.add(link.ContentDocumentId);
            }
            
            // Fetch ContentVersion records based on Contact Only
            if (!contentDocumentIds.isEmpty()) {
                List<ContentVersion> contactDocuments = [
                    SELECT Id, Contact__c, Title, Applicant_Document_Type__c, Applicant_Document_Status__c, Application__c, 
                    FileType, FileExtension, ContentDocumentId, ContentUrl, VersionNumber, Application_Document_Comment__c, VersionData, PathOnClient
                    FROM ContentVersion
                    WHERE ContentDocumentId IN :contentDocumentIds
                    AND IsLatest = true
                    AND Applicant_Document_Type__c!=Null
                    AND Applicant_Document_Status__c ='Rejected'
                   	AND Applicant_Document_Type__c != 'College Admission Proof'
                    AND Applicant_Document_Type__c != 'College Fee Receipt'
                    AND Applicant_Document_Type__c != 'Offer Letter'
                    AND Applicant_Document_Type__c != 'Signed Scholarship Agreement'
                    Order by Applicant_Document_Type__c asc
                ];
                
                for(ContentVersion version : contactDocuments) {
                    system.debug('title'+version.Title);
                    ContentVersionDataWrapper dataWrapper = new ContentVersionDataWrapper();
                    dataWrapper.title = version.Title;
                    dataWrapper.pathOnClient = version.PathOnClient;
                    dataWrapper.docType = version.Applicant_Document_Type__c;
                    dataWrapper.encodedVersionData = EncodingUtil.base64Encode(version.VersionData);
                    dataWrapper.comments = version.Application_Document_Comment__c;
                    dataWrapper.contentDocumentId = version.ContentDocumentId;
                    system.debug('dataWrapper'+dataWrapper);
                    resultWrapper.documents.add(dataWrapper);
                }
            }
            
            // Fetch ContentVersion records based on Application
            if (applicationId != null) {
                List<ContentVersion> applicationDocuments = [
                    SELECT Id, Contact__c, Title, Applicant_Document_Type__c, Applicant_Document_Status__c, Application__c, 
                    FileType, FileExtension, ContentDocumentId, ContentUrl, VersionNumber, VersionData, Application_Document_Comment__c, PathOnClient
                    FROM ContentVersion
                    WHERE Application__c = :applicationId
                    AND ContentDocumentId IN :contentDocumentIds
                    AND IsLatest = true
                    AND Applicant_Document_Type__c!=Null
                    AND Applicant_Document_Status__c ='Rejected'
                    AND (Applicant_Document_Type__c = 'College Admission Proof' 
                         OR Applicant_Document_Type__c = 'College Fee Receipt' 
                         OR Applicant_Document_Type__c = 'Offer Letter'
                         OR Applicant_Document_Type__c = 'Signed Scholarship Agreement')
                    Order by Applicant_Document_Type__c asc
                ];
                
                for(ContentVersion version : applicationDocuments) {
                    ContentVersionDataWrapper dataWrapper = new ContentVersionDataWrapper();
                    dataWrapper.title = version.Title;
                    dataWrapper.pathOnClient = version.PathOnClient;
                    dataWrapper.docType = version.Applicant_Document_Type__c;
                    dataWrapper.encodedVersionData = EncodingUtil.base64Encode(version.VersionData);
                    dataWrapper.comments = version.Application_Document_Comment__c;
                    dataWrapper.contentDocumentId = version.ContentDocumentId;
                    resultWrapper.documents.add(dataWrapper);
                }
            }
            
            System.debug('Combined Documents: ' + resultWrapper.documents);
            
        } catch (Exception e) {APFS_DebugLogUtility.logError('Class', 'APFS_ContactDocumentsController', 'getReSubmissionDocuments', e.getMessage(), UserInfo.getUserId());  throw new APFS_CustomException(e.getMessage());
        }
        return resultWrapper;
    }
    
    public class ContentVersionDataWrapper {
        @AuraEnabled public String title;
        @AuraEnabled public String pathOnClient;
        @AuraEnabled public String docType;
        @AuraEnabled public String encodedVersionData;
        @AuraEnabled public String comments;
        @AuraEnabled public String contentDocumentId;
    }
    
    public class ContentWrapper {
        @AuraEnabled public List<ContentVersionDataWrapper> documents = new List<ContentVersionDataWrapper>();
    }
    
    @AuraEnabled(cacheable=true)
    public static List<String> getMissingDocumentTypes(Id applicationId, String missingType) {
        try{
             
/* Contact contact = [SELECT Id, Referral_Partner_State__c,Is_Aadhaar_Available__c 
                           FROM Contact 
                           WHERE Id IN (SELECT Contact__c FROM Application__c WHERE Id = :applicationId)
                           LIMIT 1];*/
 Contact contact = [SELECT Id,Referral_Partner_State__c,Is_Aadhaar_Available__c,(SELECT Id, Is_Revised_Bank_Detail__c FROM Bank_Details__r LIMIT 1) FROM Contact WHERE Id IN (SELECT Contact__c FROM Application__c WHERE Id = :applicationId) LIMIT 1];
        Boolean isRevisedBankDetail = false;
        if (contact.Bank_Details__r != null && !contact.Bank_Details__r.isEmpty()) 
        {     
        isRevisedBankDetail = contact.Bank_Details__r[0].Is_Revised_Bank_Detail__c; 
        } 

            Id contactId = contact.Id;
            String contactState = contact.Referral_Partner_State__c;
            String aadharAvailable = contact.Is_Aadhaar_Available__c;
            
            
            List<ContentDocumentLink> contentDocumentLinks = [
                SELECT ContentDocumentId
                FROM ContentDocumentLink
                WHERE LinkedEntityId = :contactId
            ];
        
            Set<Id> contentDocumentIds = new Set<Id>();
            for (ContentDocumentLink link : contentDocumentLinks) {
                contentDocumentIds.add(link.ContentDocumentId);
            }
            // Fetch ContentVersion records based on Contact Only
            List<ContentVersion> existingDocuments = [
                SELECT Id, Applicant_Document_Type__c
                FROM ContentVersion
                WHERE ContentDocumentId IN :contentDocumentIds
                AND IsLatest = true
                AND Applicant_Document_Type__c!=Null
                   	AND Applicant_Document_Type__c != 'College Admission Proof'
                    AND Applicant_Document_Type__c != 'College Fee Receipt'
                    AND Applicant_Document_Type__c != 'Offer Letter'
                    AND Applicant_Document_Type__c != 'Signed Scholarship Agreement'
                ORDER BY Applicant_Document_Type__c ASC
            ];
            // Fetch ContentVersion records based on Application
            List<ContentVersion> existingDocumentsBasedOnApplication = [
                SELECT Id, Applicant_Document_Type__c
                FROM ContentVersion
                WHERE ContentDocumentId IN :contentDocumentIds
                AND Application__c = :applicationId
                AND IsLatest = true
                AND Applicant_Document_Type__c!=Null
                AND (Applicant_Document_Type__c = 'College Admission Proof' 
                         OR Applicant_Document_Type__c = 'College Fee Receipt' 
                         OR Applicant_Document_Type__c = 'Offer Letter'
                         OR Applicant_Document_Type__c = 'Signed Scholarship Agreement')
                ORDER BY Applicant_Document_Type__c ASC
            ];
        	system.debug('existingDocumentsBasedOnApplication'+existingDocumentsBasedOnApplication);
            Set<String> existingDocumentTypes = new Set<String>();
            for (ContentVersion doc : existingDocuments) {
                if (doc.Applicant_Document_Type__c != null) {
                    existingDocumentTypes.add(doc.Applicant_Document_Type__c);
                }
            }
            for (ContentVersion doc : existingDocumentsBasedOnApplication) {
                if (doc.Applicant_Document_Type__c != null) {
                    existingDocumentTypes.add(doc.Applicant_Document_Type__c);
                }
            }
            system.debug('existingDocumentTypes'+existingDocumentTypes);
        	/*
                @Previous Functionality: Previously, Class 8 marks card was mandatory if the partner's state was Uttar Pradesh.
                @New Functionality     : Now, Class 8 marks card is non-mandatory, regardless of the partner's state.
                @Future Consideration  : Instead of removing this condition entirely, it has simply been modified to make Class 8 optional,
                                         so it can be re-enabled in the future if required.
            */

            List<String> allDocumentTypes;
            // if (missingType == 'applicationDoc') { 
            //     allDocumentTypes = new List<String>{'Self Photo', 'Class Ten Marks Card', 'Class Twelve Marks Card', 'College Admission Proof'};
            //     if (contactState == 'Uttar Pradesh-123') {allDocumentTypes.add('Class Eight Marks Card');
            //     }
            //     if(aadharAvailable == 'Yes'){allDocumentTypes.add('Aadhaar Card');
            //     }
            if (missingType == 'applicationDoc') { 
                allDocumentTypes = new List<String>{'Self Photo', 'Aadhaar Card', 'Bank Proof', 'Signature'};
            }else if(missingType == 'All') { 
                allDocumentTypes = new List<String>{'Self Photo', 'Class Ten Marks Card', 'Class Twelve Marks Card', 'College Admission Proof','Bank Proof', 'Signed Scholarship Agreement'};
                if (contactState == 'Uttar Pradesh-123') {allDocumentTypes.add('Class Eight Marks Card');
                }
                if(aadharAvailable == 'Yes'){allDocumentTypes.add('Aadhaar Card');
                }
            }else {
                    allDocumentTypes = new List<String>{'Bank Proof', 'Signed Scholarship Agreement'};
                    
                    if (isRevisedBankDetail) { 
                        allDocumentTypes.add('Revised Bank Proof'); 
                    }
                }
        
            List<String> missingDocumentTypes = new List<String>();
            for (String docType : allDocumentTypes) {
                if (!existingDocumentTypes.contains(docType)) {
                    missingDocumentTypes.add(docType);
                }
            }
            System.debug('Missing Documents--' + missingDocumentTypes);
            return missingDocumentTypes; } catch (Exception e) {APFS_DebugLogUtility.logError('Class', 'APFS_ContactDocumentsController', 'getMissingDocumentTypes', e.getMessage(), UserInfo.getUserId()); throw new APFS_CustomException(e.getMessage());
        }        
    }

    @AuraEnabled
    public static void updateDocumentStatus(String contentDocumentId, String newStatus, String applicationId) {
        try {
            ContentVersion contentVersionRecord = [
                SELECT Id, Applicant_Document_Status__c, Applicant_Document_Type__c, Application__c 
                FROM ContentVersion 
                WHERE ContentDocumentId = :contentDocumentId 
                LIMIT 1
            ];            
            List<String> specialDocumentTypes = new List<String>{
                'College Admission Proof', 'College Fee Receipt', 'Offer Letter', 'Signed Scholarship Agreement'
            };
            
            if (!specialDocumentTypes.contains(contentVersionRecord.Applicant_Document_Type__c)) {
                contentVersionRecord.Applicant_Document_Status__c = newStatus;
            } else {contentVersionRecord.Application__c = applicationId;contentVersionRecord.Applicant_Document_Status__c = newStatus;
            }    
            update contentVersionRecord;
            } catch (Exception e) {APFS_DebugLogUtility.logError('Class', 'APFS_ContactDocumentsController', 'updateDocumentStatus', e.getMessage(), UserInfo.getUserId());throw new APFS_CustomException('Error updating document status: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static String createApplicationStatusComment(Id applicationId, String internalStatus, String comment,String rejectedResason) {
        try {
            Application_Status_Comment__c appStatusComment = new Application_Status_Comment__c();
            appStatusComment.Application__c = applicationId;
            appStatusComment.Application_Internal_Status__c = internalStatus;
            appStatusComment.Comment__c = comment;
            appStatusComment.Comment_Date__c = DateTime.now();
            if('Not Selected'.equals(internalStatus)){
                appStatusComment.Not_Selected_Draft_Reason__c = rejectedResason;
            }else if('On Hold'.equals(internalStatus)){
                appStatusComment.On_Hold_Reason__c = rejectedResason;
            }else if('Offer On Hold'.equals(internalStatus)){
                appStatusComment.Offer_On_Hold__c = rejectedResason;
            }else if('Offer Not Selected Draft'.equals(internalStatus)){
                appStatusComment.Offer_Not_Selected_Draft__c = rejectedResason;
            }else if('L1 Escalated'.equals(internalStatus)){
                appStatusComment.Escalated_Reason__c = rejectedResason;
            }else if('L2 Escalated'.equals(internalStatus)){
                appStatusComment.Escalated_Reason__c = rejectedResason;
            }

            // ✅ Determine hierarchy level based on logged-in user's Profile Name
        String userProfileName = [SELECT Profile.Name FROM User WHERE Id = :UserInfo.getUserId()].Profile.Name;

        if (userProfileName == 'SST L1 Profile') {
            appStatusComment.Hierarchy_Level__c = 'L1';
        } else if (userProfileName == 'SST L2 Profile') {
            appStatusComment.Hierarchy_Level__c = 'L2';
        } else if (userProfileName == 'SST L3 Profile') {
            appStatusComment.Hierarchy_Level__c = 'L3';
        }

            insert appStatusComment;
            
            return 'Success';} catch (Exception e) {APFS_DebugLogUtility.logError('Class', 'APFS_ContactDocumentsController', 'createApplicationStatusComment', e.getMessage(), UserInfo.getUserId());throw new APFS_CustomException('Error: ' + e.getMessage());
                              }
    }


    @AuraEnabled
    public static void deleteAllProcessedFiles(List<String> contentVersionIds) {
        try {
            List<ContentVersion> versions = [
                SELECT ContentDocumentId 
                FROM ContentVersion 
                WHERE Id IN :contentVersionIds
            ];
            Set<Id> contentDocumentIds = new Set<Id>();
            for(ContentVersion version : versions) {
                contentDocumentIds.add(version.ContentDocumentId);
            }
            if (!contentDocumentIds.isEmpty()) {
                delete [SELECT Id FROM ContentDocument WHERE Id IN :contentDocumentIds];
            }
        } catch (Exception e) {APFS_DebugLogUtility.logError('Class', 'APFS_ContactDocumentsController', 'deleteAllProcessedFiles', e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('Error deleting files: ' + e.getMessage());
        }
    }
    @AuraEnabled(cacheable=true)
    public static Map<String, List<String>> getDynamicPicklistValues(String sObjectTypeName, List<String> fieldApiNames) {
        Map<String, List<String>> picklistValuesMap = new Map<String, List<String>>();
        
        // Get the SObject describe using the provided type name
        Schema.DescribeSObjectResult sObjectDescribe = Schema.getGlobalDescribe().get(sObjectTypeName).getDescribe();

        for (String fieldApiName : fieldApiNames) {
            Schema.DescribeFieldResult fieldResult = sObjectDescribe.fields.getMap().get(fieldApiName).getDescribe();
            if (fieldResult != null && fieldResult.getType() == Schema.DisplayType.Picklist) {
                List<Schema.PicklistEntry> picklistEntries = fieldResult.getPicklistValues();
                List<String> values = new List<String>();
                for (Schema.PicklistEntry entry : picklistEntries) {
                    values.add(entry.getLabel());
                }
                picklistValuesMap.put(fieldApiName, values);
            }
        }
        return picklistValuesMap;
    }
    @AuraEnabled
    @future
    public static void MissingOrRejectedDocumentCount(Id applicationId, String missingType) {
        try{
            Contact contact = [SELECT Id, Referral_Partner_State__c, Is_Aadhaar_Available__c 
                               FROM Contact 
                               WHERE Id IN (SELECT Contact__c FROM Application__c WHERE Id = :applicationId)
                               LIMIT 1];
        
            Id contactId = contact.Id;
            String contactState = contact.Referral_Partner_State__c;
            String aadharAvailable = contact.Is_Aadhaar_Available__c;
        
            // Fetch ContentDocumentLinks for the Contact
            List<ContentDocumentLink> documentLinks = [
                SELECT ContentDocumentId 
                FROM ContentDocumentLink 
                WHERE LinkedEntityId = :contactId
            ];
        
            Set<Id> contentDocumentIds = new Set<Id>();
            for (ContentDocumentLink link : documentLinks) {
                contentDocumentIds.add(link.ContentDocumentId);
            }
        
            // Define document types for rejection and missing logic based on 'missingType'
            List<String> allDocumentTypesRejection;
            List<String> allDocumentTypes;
        	/*
                @Previous Functionality: Previously, Class 8 marks card was mandatory if the partner's state was Uttar Pradesh.
                @New Functionality     : Now, Class 8 marks card is non-mandatory, regardless of the partner's state.
                @Future Consideration  : Instead of removing this condition entirely, it has simply been modified to make Class 8 optional,
                                         so it can be re-enabled in the future if required.
            */
            if (missingType == 'applicationDoc') {
                allDocumentTypesRejection = new List<String>{'Self Photo', 'Class Ten Marks Card', 'Class Twelve Marks Card', 'College Admission Proof', 'Class Eight Marks Card', 'Aadhaar Card'};
                allDocumentTypes = new List<String>{'Self Photo', 'Class Ten Marks Card', 'Class Twelve Marks Card', 'College Admission Proof'};
                
                if (contactState == 'Uttar Pradesh-123') {allDocumentTypes.add('Class Eight Marks Card');
                }
                if (aadharAvailable == 'Yes') {allDocumentTypes.add('Aadhaar Card');
                }
        
            } else if (missingType == 'All') {
                allDocumentTypesRejection = new List<String>{'Self Photo', 'Class Ten Marks Card', 'Class Twelve Marks Card', 'College Admission Proof', 'Bank Proof', 'Signed Scholarship Agreement', 'Class Eight Marks Card', 'Aadhaar Card'};
                allDocumentTypes = new List<String>{'Self Photo', 'Class Ten Marks Card', 'Class Twelve Marks Card', 'College Admission Proof', 'Bank Proof', 'Signed Scholarship Agreement'};
                
                if (contactState == 'Uttar Pradesh-123') {allDocumentTypes.add('Class Eight Marks Card');
                }
                if (aadharAvailable == 'Yes') {allDocumentTypes.add('Aadhaar Card');
                }
        
            } else {
                allDocumentTypesRejection = new List<String>{'Bank Proof', 'Signed Scholarship Agreement'};
                allDocumentTypes = new List<String>{'Bank Proof', 'Signed Scholarship Agreement'};
            }
        
            // Count rejected documents based on the 'missingType' defined document types
            Integer rejectedCount = 0;
            if (!contentDocumentIds.isEmpty()) {
                rejectedCount = [SELECT COUNT() 
                                 FROM ContentVersion 
                                 WHERE ContentDocumentId IN :contentDocumentIds 
                                 AND Applicant_Document_Status__c = 'Rejected'
                                 AND IsLatest = true
                                 AND Applicant_Document_Type__c IN :allDocumentTypesRejection];
            }
        
            // Fetch existing documents based on the ContentDocumentIds
            Set<String> existingDocumentTypes = new Set<String>();
            if (!contentDocumentIds.isEmpty()) {
                    List<ContentVersion> existingDocuments = [
                    SELECT Id, Applicant_Document_Type__c
                    FROM ContentVersion
                    WHERE ContentDocumentId IN :contentDocumentIds
                    AND IsLatest = true
                    AND (Applicant_Document_Type__c != 'College Admission Proof'
                        AND Applicant_Document_Type__c != 'College Fee Receipt'
                        AND Applicant_Document_Type__c != 'Offer Letter'
                        AND Applicant_Document_Type__c != 'Signed Scholarship Agreement')
                    ORDER BY Applicant_Document_Type__c ASC
                ];
    
                List<ContentVersion> existingDocumentsBasedOnApplication = [
                    SELECT Id, Applicant_Document_Type__c
                    FROM ContentVersion
                    WHERE ContentDocumentId IN :contentDocumentIds
                    AND Application__c = :applicationId
                    AND IsLatest = true
                    AND (Applicant_Document_Type__c = 'College Admission Proof'
                        OR Applicant_Document_Type__c = 'College Fee Receipt'
                        OR Applicant_Document_Type__c = 'Offer Letter'
                        OR Applicant_Document_Type__c = 'Signed Scholarship Agreement')
                    ORDER BY Applicant_Document_Type__c ASC
                ];
    
                for (ContentVersion doc : existingDocuments) {
                    existingDocumentTypes.add(doc.Applicant_Document_Type__c);
                }
                for (ContentVersion doc : existingDocumentsBasedOnApplication) {
                    existingDocumentTypes.add(doc.Applicant_Document_Type__c);
                }
            }
        
            // Identify missing document types
            Integer missingDocumentCount = 0;
            for (String docType : allDocumentTypes) {
                if (!existingDocumentTypes.contains(docType)) {
                    missingDocumentCount++;
                }
            }
        
            // Aggregate the counts
            Integer totalCount = rejectedCount + missingDocumentCount;
        
            System.debug('Number of rejected documents based on missingType: ' + rejectedCount);
            System.debug('Missing Documents Count: ' + missingDocumentCount);
            System.debug('Total Document Count: ' + totalCount);
        
            // Update Application status if no documents are missing or rejected
            if (totalCount == 0) {
                Application__c application = [SELECT Id, Application_External_Status__c, Application_Internal_Status__c
                                              FROM Application__c
                                              WHERE Id = :applicationId
                                              LIMIT 1];
                application.Application_External_Status__c = 'Application Under Review';
                if (missingType == 'applicationDoc'){
                   application.Application_Internal_Status__c = 'Submitted';
                }else if(missingType == 'offerDoc'){
                    application.Application_Internal_Status__c = 'Offer Letter Approved';
                }else{
                    //need to add in future
                }
        
                update application;
                System.debug('Application updated to Under Review and Application Document Submitted');
            } else {
                System.debug('Documents are still missing or rejected. No update to application status.');
            }
         }catch (Exception e) {APFS_DebugLogUtility.logError('Class', 'APFS_ContactDocumentsController', 'MissingOrRejectedDocumentCount', e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException(e.getMessage());
         }
    }

    @AuraEnabled
    public static List<School__c> getSchoolManagementType(String schoolName) {
        try {
            if (String.isBlank(schoolName)) {
                throw new APFS_CustomException('schoolName cannot be null or empty.');
            }
 
            String query = 'SELECT Id, School_Name__c,School_Management_Type__c FROM School__c WHERE School_Name__c = :schoolName';
            List<School__c> schoolRecords = Database.query(query);
            return schoolRecords;
        }catch (Exception e) {
            APFS_DebugLogUtility.logError('Class', 'APFS_ContactDocumentsController', 'getSchoolManagementType', e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('Failed to fetch schools: ' + e.getMessage());
        } 
    }
     @AuraEnabled
    public static List<Institute__c> getInstituteManagement(String instituteName) {
        try {
            if (String.isBlank(instituteName)) {
                throw new APFS_CustomException('instituteName cannot be null or empty.');
            }
 
            String query = 'select id,Institute_Category__c,Institute_Management__c,Institute_State__c, Institute_District__c from Institute__c where Institute_Name__c=:instituteName';
            List<Institute__c> instituteRecords = Database.query(query);
            return instituteRecords;
        }catch (Exception e) {
            APFS_DebugLogUtility.logError('Class', 'APFS_ContactDocumentsController', 'getInstituteManagement', e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('Failed to fetch Institute Management: ' + e.getMessage());
        } 
    }
        public class ContentVersionWrapperForOffer {
        @AuraEnabled 
        public List<ContentVersion> documents { get; set; }
        public ContentVersionWrapperForOffer() {
            this.documents = new List<ContentVersion>();
        }
    }
    
    @AuraEnabled(cacheable=false)
    public static ContentVersionWrapperForOffer getApplicationDocuments(Id applicationId) {
        ContentVersionWrapperForOffer resultWrapper = new ContentVersionWrapperForOffer();
        
        try {
            Id contactId = [SELECT Id, Name, 
                            (SELECT Id FROM Applications__r WHERE Id =: applicationId) 
                            FROM Contact 
                            WHERE Id IN (SELECT Contact__c FROM Application__c WHERE Id =: applicationId)][0].Id;
            List<ContentDocumentLink> contentDocumentLinks = [
                SELECT ContentDocumentId
                FROM ContentDocumentLink
                WHERE LinkedEntityId = :contactId
            ];
            Set<Id> contentDocumentIds = new Set<Id>();
            for (ContentDocumentLink link : contentDocumentLinks) {
                contentDocumentIds.add(link.ContentDocumentId);
            }
            
            // Fetch ContentVersion records based on Contact Only
            if (!contentDocumentIds.isEmpty()) {
                List<ContentVersion> contactDocuments = [
                    SELECT Id, Contact__c, Title, Applicant_Document_Type__c, Applicant_Document_Status__c, Application__c, 
                    FileType, FileExtension, ContentDocumentId, ContentUrl, VersionNumber, Application_Document_Comment__c,L1_Comment__c,L2_Comment__c,L3_Comment__c
                    FROM ContentVersion
                    WHERE ContentDocumentId IN :contentDocumentIds
                    AND IsLatest = true
                    AND Applicant_Document_Type__c!=Null
                    Order by Applicant_Document_Type__c asc
                ];
                resultWrapper.documents.addAll(contactDocuments);
            }
            
            // Fetch ContentVersion records based on Application
            if (applicationId != null) {
                List<ContentVersion> applicationDocuments = [
                    SELECT Id, Contact__c, Title, Applicant_Document_Type__c, Applicant_Document_Status__c, Application__c,L1_Comment__c,L2_Comment__c,L3_Comment__c,
                    FileType, FileExtension, ContentDocumentId, ContentUrl, VersionNumber, Application_Document_Comment__c, Application__r.Id
                    FROM ContentVersion
                    WHERE Application__c = :applicationId
                    AND ContentDocumentId IN :contentDocumentIds
                    AND IsLatest = true
                    AND Applicant_Document_Type__c!=Null
                    
                    Order by Applicant_Document_Type__c asc
                ];
                resultWrapper.documents.addAll(applicationDocuments);
            }
            
            System.debug('Combined Documents for offer: ' + resultWrapper.documents.size());
            
        } catch (Exception e) {APFS_DebugLogUtility.logError('Class', 'APFS_ContactDocumentsController', 'getApplicationDocuments', e.getMessage(), UserInfo.getUserId());
           	throw new APFS_CustomException(e.getMessage());
        }
        return resultWrapper;
    }
    
    @AuraEnabled
    public static void deleteFilesByContentDocumentIds(List<Id> contentDocumentIds) {
        try {
            List<ContentDocument> documentsToDelete = [SELECT Id FROM ContentDocument WHERE Id IN :contentDocumentIds];
            if(!documentsToDelete.isEmpty()) {
                delete documentsToDelete;
            }
        } catch (Exception e) {APFS_DebugLogUtility.logError('Class', 'APFS_ContactDocumentsController', 'deleteFilesByContentDocumentIds', e.getMessage(), UserInfo.getUserId());
           	throw new APFS_CustomException(e.getMessage());
        }
    }
    
    // method to show Profile Photo based on contact
      @AuraEnabled
    public static List<DocumentWrapper> fetchprofileDocumentsByType(String documentType, string applicationId) {
           // Query to get contactId based on applicationId
            Id contactId = [SELECT Id, Name, 
                            (SELECT Id FROM Applications__r WHERE Id =: applicationId) 
                            FROM Contact 
                            WHERE Id IN (SELECT Contact__c FROM Application__c WHERE Id =: applicationId)
                           ][0].Id;
        system.debug('contactId'+contactId);
        List<DocumentWrapper> documentWrappers = new List<DocumentWrapper>();

        try {
            List<ContentDocumentLink> contentDocumentLinks = [
                SELECT ContentDocumentId
                FROM ContentDocumentLink
                WHERE LinkedEntityId = :contactId
            ];
            Set<Id> contentDocumentIds = new Set<Id>();
            for (ContentDocumentLink link : contentDocumentLinks) {
                contentDocumentIds.add(link.ContentDocumentId);
            }
          
            // Query for all ContentVersion records that match the contact and document type
            List<ContentVersion> contentVersions = [
                SELECT ContentDocumentId, Title 
                FROM ContentVersion 
                WHERE Contact__c =:contactId
                AND ContentDocumentId IN: contentDocumentIds
                AND Applicant_Document_Type__c = :documentType
                limit 1
            ];

            system.debug('contentVersions'+contentVersions);
            // Create DocumentWrapper objects for each ContentVersion record
            for (ContentVersion version : contentVersions) { if (version.ContentDocumentId != null && version.Title != null) {documentWrappers.add(new DocumentWrapper(version.ContentDocumentId, version.Title));
                }
                                                            system.debug('contentId'+version.ContentDocumentId);
            }
 
            // Return the list of DocumentWrapper objects
            return documentWrappers;
        } catch (Exception ex) {APFS_DebugLogUtility.logError('Class', 'APFS_BankAndAgreementFileController', 'fetchDocumentsByType', ex.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('Error fetching documents: ' + ex.getMessage());
           
        }
    } 
    
     /**
     * @description Wrapper class to hold ContentDocumentId and fileName.
     */
    public class DocumentWrapper {
        @AuraEnabled
        public String contentDocumentId;
        @AuraEnabled
        public String fileName;

        public DocumentWrapper(String contentDocumentId, String fileName) {this.contentDocumentId = contentDocumentId;
            this.fileName = fileName;
        }
    } 
    /**********************************************************
        @Method Name    : getApplicationIdByOffer
        @author         : Mandeep
        @description    : Based on Offer Id , this method will return the application 
						  from the junction object Application_Offer_Relation__c
        @param          : offer record Id
        @return         : Application list
   *********************************************************/
    @AuraEnabled(cacheable=true)
    public static List<Application_Offer_Relation__c> getApplicationByOffer(String offerId,String applicationId) {
    
        try {
            // Perform the query to get the related Application__c as a list
            List<Application_Offer_Relation__c> appOfferRelList = [
                SELECT Id,Application__c, Application__r.Id,Application__r.Name, Application__r.Contact__c, 
                       Application__r.Contact__r.Name, Application__r.Application_Internal_Status__c,Application__r.Application_External_Status__c,
                       Application__r.Scholarship_Round__r.Name, Offer__c 
                FROM Application_Offer_Relation__c 
                WHERE Offer__c = :offerId 
                AND Application__c =:applicationId
                ORDER BY CreatedDate DESC
            ];
    
            // Log the result for debugging
            System.debug('appOfferRelList: ' + appOfferRelList);
    
            // Return the list of Application_Offer_Relation__c
            return appOfferRelList;
    
        } catch (Exception e) {
            // Handle any exception and provide a meaningful message
            System.debug('An error occurred while fetching application data: ' + e.getMessage());
    
            // Log error with your custom debug log utility
            APFS_DebugLogUtility.logError('Class', 'APFS_ContactDocumentsController', 'getApplicationByOffer', e.getMessage(), UserInfo.getUserId());
    
            // Throw a custom exception with a meaningful error message
            throw new APFS_CustomException('Unable to fetch application data. Please try again.');
        }
    }
    
   /**
     * Retrieves a list of Application_Offer_Relation__c records for a specified application ID.
     * 
     * This method queries the Application_Offer_Relation__c object to fetch related offer details,
     * including Offer start and end dates, activity status, course duration, and scholarship amount.
     * If no records are found for the provided application ID, an empty list is returned.
     * 
     * @param applicationId - The ID of the Application__c record for which related offers are being queried.
     * @return List<Application_Offer_Relation__c> - A list of Application_Offer_Relation__c records containing offer details,
     *         or an empty list if no matching records are found.
     * @throws AuraHandledException - Custom exception message if an error occurs during query execution.
  */
  	@AuraEnabled(cacheable=true)
    public static List<Application_Offer_Relation__c> getOfferDetailsByApplicationId(Id applicationId) {
        try {
            // Query to fetch offer-related details for the given application ID
            List<Application_Offer_Relation__c> offerDataList = [
                SELECT Id,
                       Application__c,
                       Offer__c,
                	   Offer__r.Name,
                       Offer__r.Offer_Start_Date__c,
                       Offer__r.Offer_End_Date__c,
                       Offer__r.Is_Active__c,
                       Offer__r.Net_Course_Duration__c,
                       Offer__r.Total_Scholarship_Amount__c
                FROM Application_Offer_Relation__c
                WHERE Application__c = :applicationId
            ];

            // Return an empty list if no records are found to prevent null pointer issues
            if (offerDataList == null || offerDataList.isEmpty()) {
                return new List<Application_Offer_Relation__c>();
            }

            // Return the list of offer data if records are found
            return offerDataList;

        } catch (Exception e) {
            System.debug('Error in getOfferDetailsByApplicationId: ' + e.getMessage());
            APFS_DebugLogUtility.logError('Class', 'getOfferDetailsByApplicationId', 'getApplicationByOffer', e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('An error occurred while retrieving offer details. Please try again later.');
        }
    }
     @AuraEnabled(cacheable=true)
    public static List<Application_Offer_Relation__c> getActiveOfferByAppId(Id applicationId) {
        try {
            // Query to fetch offer-related details for the given application ID
            List<Application_Offer_Relation__c> offerDataList = [
                SELECT Id,Application__c,Application__r.Name,Offer__c,Offer__r.Name
                FROM Application_Offer_Relation__c
                WHERE Application__c = :applicationId
                AND Is_Active_Offer__c = true
                limit 1
            ];

            // Return an empty list if no records are found to prevent null pointer issues
            if (offerDataList == null || offerDataList.isEmpty()) {
                return new List<Application_Offer_Relation__c>();
            }

            // Return the list of offer data if records are found
            return offerDataList;

        } catch (Exception e) {
            System.debug('Error in getOfferDetailsByApplicationId: ' + e.getMessage());
            APFS_DebugLogUtility.logError('Class', 'getOfferDetailsByApplicationId', 'getActiveOfferByAppId', e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('An error occurred while retrieving offer details. Please try again later.');
        }
    }
    /**
     * This method retrieves missing document data for an application and filters the documents 
     * based on the provided criteria. It checks whether a given document type has mixed statuses 
     * (i.e., both 'Re Uploaded' and other statuses), and if so, excludes that document type from 
     * the results. It also checks if certain document types are required based on the contact's Aadhaar status.
     * 
     * The method performs the following steps:
     * 1. Retrieves the Contact and Application records associated with the given application ID.
     * 2. Fetches ContentDocumentLink records to get the ContentDocumentId associated with the contact.
     * 3. Retrieves ContentVersion records for the documents linked to the contact, ensuring that the documents
     *    have the necessary statuses (excluding specific document types like 'College Admission Proof').
     * 4. Builds a map of document types and their statuses to determine if a document type has mixed statuses.
     * 5. Filters and returns only the documents that:
     *    - Belong to the specified 'missingType'.
     *    - Have only one status, and that status must be 'Re Uploaded' (to exclude mixed status document types).
     *    - Match the required document types based on the application context and Aadhaar availability.
     * 6. Logs debug information for tracking the filtering process and excluded documents.
     * 
     * @param applicationId The ID of the application for which missing documents are being fetched.
     * @param missingType A string value that specifies the type of missing documents (e.g., 'applicationDoc', 'All', etc.). 
     * 
     * @return List<DocumentDataWrapper> A list of document wrappers containing the relevant documents that meet 
     *         the filtering criteria.
     * 
     * @throws APFS_CustomException If an error occurs while fetching or processing the data, an exception is thrown.
     */
    public class DocumentDataWrapper {
        @AuraEnabled public Id documentId;
        @AuraEnabled public Id contentDocumentId;  
        @AuraEnabled public String documentType;
        @AuraEnabled public String documentStatus;
        @AuraEnabled public String name;

    public DocumentDataWrapper(ContentVersion document) {
            this.documentId = document.Id;
            this.contentDocumentId = document.ContentDocumentId; 
            this.documentType = document.Applicant_Document_Type__c;
            this.documentStatus = document.Applicant_Document_Status__c;
            this.name = document.Title;
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<DocumentDataWrapper> getMissingDocumentData(Id applicationId, String missingType) {
        try {
            // Retrieve necessary data
            System.debug('Start retrieving Contact and Application data...');
            Contact contact = [SELECT Id, Is_Aadhaar_Available__c 
                               FROM Contact 
                               WHERE Id IN (SELECT Contact__c FROM Application__c WHERE Id = :applicationId)
                               LIMIT 1];
            System.debug('Retrieved Contact: ' + contact);
            
            Application__c app = [SELECT Id, Application_External_Status__c FROM Application__c WHERE Id = :applicationId];
            System.debug('Retrieved Application: ' + app);
    
            Id contactId = contact.Id;
            System.debug('Contact ID: ' + contactId);
    
            // Fetch ContentDocumentIds from ContentDocumentLink
            System.debug('Fetching ContentDocumentLink records...');
            List<ContentDocumentLink> contentDocumentLinks = [
                SELECT ContentDocumentId
                FROM ContentDocumentLink
                WHERE LinkedEntityId = :contactId
            ];
            System.debug('ContentDocumentLink records: ' + contentDocumentLinks);
    
            Set<Id> contentDocumentIds = new Set<Id>();
            for (ContentDocumentLink link : contentDocumentLinks) {
                contentDocumentIds.add(link.ContentDocumentId);
            }
            System.debug('ContentDocumentIds: ' + contentDocumentIds);
    
            // Fetch existing ContentVersion records for Contact and Application with 'Re Uploaded' status
            System.debug('Fetching existing ContentVersion records...');
            List<ContentVersion> existingDocuments = [
                SELECT Id, ContentDocumentId, Applicant_Document_Type__c, Applicant_Document_Status__c, Title
                FROM ContentVersion
                WHERE ContentDocumentId IN :contentDocumentIds
                AND IsLatest = true
                AND Applicant_Document_Status__c != null
                AND Applicant_Document_Type__c != null
                AND Applicant_Document_Type__c NOT IN ('College Admission Proof', 'College Fee Receipt', 'Offer Letter', 'Signed Scholarship Agreement')
                ORDER BY Applicant_Document_Type__c ASC
            ];
            System.debug('Existing Documents (Contact): ' + existingDocuments);
    
            List<ContentVersion> existingDocumentsBasedOnApplication = [
                SELECT Id, ContentDocumentId, Applicant_Document_Type__c, Applicant_Document_Status__c, Title
                FROM ContentVersion
                WHERE ContentDocumentId IN :contentDocumentIds
                AND Application__c = :applicationId
                AND IsLatest = true
                AND Applicant_Document_Status__c != null
                AND Applicant_Document_Type__c != null
                AND Applicant_Document_Type__c IN ('College Admission Proof', 'College Fee Receipt', 'Offer Letter', 'Signed Scholarship Agreement')
                ORDER BY Applicant_Document_Type__c ASC
            ];
            System.debug('Existing Documents (Application): ' + existingDocumentsBasedOnApplication);
    
            // Initialize a map to track document types with their statuses
            Map<String, Set<String>> documentStatusMap = new Map<String, Set<String>>();
    
            // Check for each document type if there is both 'Uploaded' and 'Re Uploaded'
            System.debug('Building documentStatusMap...');
            for (ContentVersion doc : existingDocuments) {
                String docType = doc.Applicant_Document_Type__c;
                if (!documentStatusMap.containsKey(docType)) {
                    documentStatusMap.put(docType, new Set<String>());
                }
                documentStatusMap.get(docType).add(doc.Applicant_Document_Status__c);
            }
            for (ContentVersion doc : existingDocumentsBasedOnApplication) {
                String docType = doc.Applicant_Document_Type__c;
                if (!documentStatusMap.containsKey(docType)) {
                    documentStatusMap.put(docType, new Set<String>());
                }
                documentStatusMap.get(docType).add(doc.Applicant_Document_Status__c);
            }
            System.debug('Document Status Map: ' + documentStatusMap);
    
            // Handle missingType logic to filter documents based on missingType
            List<String> requiredDocumentTypes = new List<String>();
    
            if (missingType == 'applicationDoc') { 
                requiredDocumentTypes = new List<String>{'Self Photo', 'Class Ten Marks Card', 'Class Twelve Marks Card', 'College Admission Proof'};
                if (contact.Is_Aadhaar_Available__c == 'Yes') {
                    requiredDocumentTypes.add('Aadhaar Card');
                }
            } else if (missingType == 'All') { 
                requiredDocumentTypes = new List<String>{'Self Photo', 'Class Ten Marks Card', 'Class Twelve Marks Card', 'College Admission Proof', 'Bank Proof', 'Signed Scholarship Agreement'};
                if (contact.Is_Aadhaar_Available__c == 'Yes') {
                    requiredDocumentTypes.add('Aadhaar Card');
                }
            } else {
                requiredDocumentTypes = new List<String>{'Bank Proof', 'Signed Scholarship Agreement'};
            }
    
            System.debug('Required Document Types: ' + requiredDocumentTypes);
    
            // Filter documents by checking if their status is exclusively 'Re Uploaded' or another status, and matching the required type
            List<DocumentDataWrapper> wrappedDocuments = new List<DocumentDataWrapper>();
            System.debug('Filtering Documents...');
            for (ContentVersion doc : existingDocuments) {
                String docType = doc.Applicant_Document_Type__c;
                
                // Only include document types that have no mixed statuses (both 'Re Uploaded' and another status)
                if (documentStatusMap.containsKey(docType) && documentStatusMap.get(docType).size() == 1 
                    && documentStatusMap.get(docType).contains('Re Uploaded')
                    && requiredDocumentTypes.contains(docType)) {
                    
                    wrappedDocuments.add(new DocumentDataWrapper(doc));
                    System.debug('Added Document (Contact): ' + doc);
                } else {
                    System.debug('Excluded Document (Contact): ' + doc);
                    System.debug('Missing Document Type (Contact): ' + docType);  // Debug statement for missing documents
                }
            }
    
            for (ContentVersion doc : existingDocumentsBasedOnApplication) {
                String docType = doc.Applicant_Document_Type__c;
    
                // Only include document types that have no mixed statuses (both 'Re Uploaded' and another status)
                if (documentStatusMap.containsKey(docType) && documentStatusMap.get(docType).size() == 1 
                    && documentStatusMap.get(docType).contains('Re Uploaded')
                    && requiredDocumentTypes.contains(docType)) {
                    
                    wrappedDocuments.add(new DocumentDataWrapper(doc));
                    System.debug('Added Document (Application): ' + doc);
                } else {
                    System.debug('Excluded Document (Application): ' + doc);
                    System.debug('Missing Document Type (Application): ' + docType);  // Debug statement for missing documents
                }
            }
    
            System.debug('Wrapped Re-uploaded Documents: ' + wrappedDocuments);
            return wrappedDocuments;
    
        } catch (Exception e) {
            APFS_DebugLogUtility.logError('Class', 'APFS_ContactDocumentsController', 'getMissingDocumentData', e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException(e.getMessage());
        }
    }

@AuraEnabled
public static void updateApplicantDocumentStatus(
    String contentVersionId, 
    String status, 
    String profileName, 
    String comment
) {
    try {
        // Query ContentVersion record
        ContentVersion cv = [
            SELECT Id, Applicant_Document_Status__c, 
                   L1_Comment__c, L2_Comment__c, L3_Comment__c
            FROM ContentVersion 
            WHERE Id = :contentVersionId 
            LIMIT 1
        ];
        
        // Update status
        cv.Applicant_Document_Status__c = status;

        // Update comment field based on profile
        if (profileName == 'SST L1 Profile') {
            cv.L1_Comment__c = comment;
        } else if (profileName == 'SST L2 Profile') {
            cv.L2_Comment__c = comment;
        } else if (profileName == 'SST L3 Profile') {
            cv.L3_Comment__c = comment;
        } else {
            // Default to L1_Comment__c if profile doesn’t match
          //  cv.L1_Comment__c = comment;
        }

        update cv;
    } catch (Exception e) {
        throw new AuraHandledException('Error updating document status: ' + e.getMessage());
    }
}

}