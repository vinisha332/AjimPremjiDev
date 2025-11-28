public without sharing class APFS_ApplicationNewAdmissionCls {

    /**
     * Creates a new admission record and uploads associated files.
     * 
     * @param admissionFields Map containing key-value pairs for Admission fields.
     * @param base64Data List of base64 encoded file data.
     * @param fileName List of file names for the uploaded documents.
     * @param documentType List of document types associated with each file.
     * @param applicationId The Id of the associated application.
     * @return Id of the created Admission record.
     * @throws APFS_CustomException If an error occurs during record creation or file upload.
     */
   @AuraEnabled
    public static Id createAdmissionAndUploadFiles(
        Map<String, Object> admissionFields,
        List<String> base64Data, 
        List<String> fileName, 
        List<String> documentType, 
        Id applicationId
    ) {
        Id admissionId;
        System.debug('admissionFields+' + admissionFields);
        try {
            // Step 1: Deactivate existing admissions related to the same Application and Contact
            Id contactId = (Id) admissionFields.get('Contact__c');
            Id appId = (Id) admissionFields.get('Application__c');
            
            // Query existing admissions
            List<Admission__c> existingAdmissions = [SELECT Id, Is_Active__c, Contact__c, Application__c 
                                                      FROM Admission__c 
                                                      WHERE Application__c = :appId 
                                                      AND Contact__c = :contactId 
                                                      AND Is_Active__c = true];

            // Deactivate all old admissions
            if (!existingAdmissions.isEmpty()) {
                for (Admission__c oldAdmission : existingAdmissions) {
                    oldAdmission.Is_Active__c = false;
                }
                update existingAdmissions;  // Update all old admissions to inactive
                System.debug('Deactivated ' + existingAdmissions.size() + ' old admissions.');
            }

            // Step 2: Create the new Admission record
            Admission__c newAdmission = new Admission__c();
            for (String key : admissionFields.keySet()) {
                newAdmission.put(key, admissionFields.get(key));
            }
            insert newAdmission;
            admissionId = newAdmission.Id;
            System.debug('Created Admission record with Id: ' + admissionId);

            // Step 3: Upload files if admission creation was successful
            if (!base64Data.isEmpty() && admissionId != null) {
                uploadFiles(base64Data, fileName, documentType, applicationId, newAdmission.Contact__c);
            }
        } catch (Exception e) {
            System.debug('Error in createAdmissionAndUploadFiles: ' + e.getMessage());
            throw new APFS_CustomException('Error creating admission and uploading files: ' + e.getMessage());
        }
        return admissionId;
    }

    public static void uploadFiles(
        List<String> base64Data, 
        List<String> fileName, 
        List<String> documentType, 
        Id applicationId,
        Id contactId
    ) {
        try {
            // Ensure contact is valid
            if (contactId == null) {
                throw new APFS_CustomException('Contact not found for the application.');
            }

            for (Integer i = 0; i < base64Data.size(); i++) {
                System.debug('Processing file index: ' + i);                
                ContentVersion newContentVersion = createNewContentVersion(
                    base64Data[i], 
                    fileName[i], 
                    documentType[i], 
                    applicationId,
                    contactId 
                );

                if (newContentVersion != null && newContentVersion.Id != null) {
                    System.debug('Created ContentVersion: ' + newContentVersion);
                    linkFileToContact(newContentVersion, contactId); 
                } else {
                    throw new APFS_CustomException('Failed to insert ContentVersion for file: ' + fileName[i]);
                }
            }

        } catch (Exception e) {
            System.debug('Exception occurred in uploadFiles: ' + e.getMessage());
            throw new APFS_CustomException('Error uploading files: ' + e.getMessage());
        }
    }

    private static ContentVersion createNewContentVersion(String base64Data, String fileName, String documentType, Id applicationId, Id contactId) {
        ContentVersion contentVersion = new ContentVersion();
        contentVersion.VersionData = EncodingUtil.base64Decode(base64Data);
        contentVersion.Title = fileName;
        contentVersion.PathOnClient = fileName;
        contentVersion.Applicant_Document_Type__c = documentType;
        if(applicationId != null){
        	contentVersion.Application__c = applicationId;
        }
        contentVersion.Contact__c = contactId;    
        contentVersion.Applicant_Document_Status__c = 'Verified';

        if (Test.isRunningTest()) {
            try {
                Id networkId = [SELECT Id FROM Network LIMIT 1].Id;
                contentVersion.NetworkId = networkId;
            } catch (Exception e) {
                System.debug('NetworkId not found during test: ' + e.getMessage());
            }
        }

        try {
            Database.insert(contentVersion);
            System.debug('Inserted ContentVersion with Id: ' + contentVersion.Id);  
        } catch (Exception e) {
            System.debug('Error inserting ContentVersion: ' + e.getMessage());
            throw new APFS_CustomException('Error inserting file: ' + e.getMessage());
        }
        return contentVersion;
    }

    private static void linkFileToContact(ContentVersion contentVersion, Id contactId) {
        System.debug('Linking ContentVersion to Contact');
        try {
            ContentDocumentLink contentDocumentLink = new ContentDocumentLink();
            contentDocumentLink.ContentDocumentId = [SELECT ContentDocumentId 
                                                     FROM ContentVersion 
                                                     WHERE Id = :contentVersion.Id].ContentDocumentId;
            contentDocumentLink.LinkedEntityId = contactId;
            contentDocumentLink.ShareType = 'V'; 
            contentDocumentLink.Visibility = 'AllUsers';
            insert contentDocumentLink;
        } catch (Exception ex) {
            throw new APFS_CustomException('Failed to associate the uploaded file with the contact: ' + ex.getMessage());
        }
    }
    @AuraEnabled
    public static void uploadBankFiles(
        List<String> base64Data, 
        List<String> fileName, 
        List<String> documentType, 
        Id contactId
    ) {
        try {
            if (contactId == null) {
                throw new APFS_CustomException('Contact not found for the application.');
            }

            for (Integer i = 0; i < base64Data.size(); i++) {
                ContentVersion newContentVersion = createNewContentVersion(
                    base64Data[i], 
                    fileName[i], 
                    documentType[i], 
                    null, 
                    contactId
                );

                if (newContentVersion != null && newContentVersion.Id != null) {
                    linkFileToContact(newContentVersion, contactId);
                } else {
                    throw new APFS_CustomException('Failed to insert ContentVersion for file: ' + fileName[i]);
                }
            }
        } catch (Exception e) {
            throw new APFS_CustomException('Error uploading files: ' + e.getMessage());
        }
    }

}