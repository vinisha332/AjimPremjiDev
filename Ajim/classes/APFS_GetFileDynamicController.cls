public without sharing class APFS_GetFileDynamicController {
    //file fetching for education,admission,and socio 
    @AuraEnabled
    public static List<FileWrapper> getFilesForTypes(List<String> documentTypes, Id appId) {
        Id contactId = [SELECT ContactId FROM User WHERE Id = :UserInfo.getUserId()].ContactId;
        List<FileWrapper> files = new List<FileWrapper>();
        
        try {
            List<ContentDocumentLink> contentDocumentLinks = [SELECT ContentDocumentId 
                                                              FROM ContentDocumentLink 
                                                              WHERE LinkedEntityId = :contactId];
            Set<Id> contentDocumentIds = new Set<Id>();
            for (ContentDocumentLink link : contentDocumentLinks) {
                contentDocumentIds.add(link.ContentDocumentId);
            }
            
            // Define specific document types that require the Application__c filter
            Set<String> specificDocumentTypes = new Set<String>{'College Admission Proof', 'College Fee Receipt', 'Offer Letter', 'Signed Scholarship Agreement'};
            Set<String> documentTypesSet = new Set<String>(documentTypes);
            
            // Check if there's any intersection
            documentTypesSet.retainAll(specificDocumentTypes);
            Boolean requiresAppIdFilter = !documentTypesSet.isEmpty();
    
            // Query ContentVersion with or without Application__c filter
            List<ContentVersion> contentVersions;
            if (requiresAppIdFilter) {
                contentVersions = [SELECT Id,ContentDocumentId, Title, VersionData, PathOnClient, Applicant_Document_Type__c
                                   FROM ContentVersion 
                                   WHERE ContentDocumentId IN :contentDocumentIds 
                                   AND IsLatest = true 
                                   AND Application__c = :appId
                                   AND Applicant_Document_Type__c IN :documentTypes];
            } else {
                contentVersions = [SELECT Id,ContentDocumentId, Title, VersionData, PathOnClient, Applicant_Document_Type__c
                                   FROM ContentVersion 
                                   WHERE ContentDocumentId IN :contentDocumentIds 
                                   AND IsLatest = true 
                                   AND Applicant_Document_Type__c IN :documentTypes];
            }
    
            // Create FileWrapper objects for each version
            for (ContentVersion version : contentVersions) {
                files.add(new FileWrapper(
                    version.Title,
                    version.PathOnClient,
                    version.Applicant_Document_Type__c,
                    EncodingUtil.base64Encode(version.VersionData),
                    version.ContentDocumentId
                ));
            }
        } catch (Exception e) {
            throw new APFS_CustomException('Error fetching files: ' + e.getMessage());
        }
        return files;
    }

    public class FileWrapper {
        @AuraEnabled
        public String title { get; set; }
        @AuraEnabled
        public String pathOnClient { get; set; }
        @AuraEnabled
        public String docType { get; set; }
        @AuraEnabled
        public String base64Data { get; set; }
        @AuraEnabled
        public String ContentDocumentId { get; set; }

        public FileWrapper(String title, String pathOnClient, String docType, String base64Data,String ContentDocumentId) {
            this.title = title;
            this.pathOnClient = pathOnClient;
            this.docType = docType;
            this.base64Data = base64Data;
            this.ContentDocumentId = ContentDocumentId;
        }
    }
        
    
            //================= code to delete file for all component==================================================================
    @AuraEnabled
    public static void deleteFileToServer(
        String deletefilename,
        string fileType,
        Id applicationId
    ) {
        try {
            // Retrieve the contact ID of the current user
            Id contactId = [SELECT ContactId FROM User WHERE Id = :UserInfo.getUserId()].ContactId;
            // Check for existing document using unique identifier and delete if it exists
            ContentVersion existingContentVersion = getContentVersionByIdentifier(deletefilename,  contactId, filetype,applicationId);
            
            // In case of admission docs, no need to delete if status is 'Pending'
            if (existingContentVersion != null) {
                deleteContentDocument(existingContentVersion.ContentDocumentId);
            }
            
        } catch (Exception e) {
            throw new AuraHandledException('Error deleting file: ' + e.getMessage());
        }
    }

    private static ContentVersion getContentVersionByIdentifier(String deletefilename, Id contactId,string fileType,Id applicationId) {
      List<ContentDocumentLink> contentDocumentLinks = [SELECT ContentDocumentId FROM ContentDocumentLink
                                                                     WHERE LinkedEntityId = :contactId];
            Set<Id> contentDocumentIds = new Set<Id>();
            for (ContentDocumentLink link : contentDocumentLinks) {
                contentDocumentIds.add(link.ContentDocumentId);
            }
            List<ContentVersion> contentVersions = [SELECT Id, Title,ContentDocumentId, VersionData, PathOnClient,Applicant_Document_Type__c,Application__c
               										 FROM ContentVersion WHERE ContentDocumentId IN :contentDocumentIds and Title=:deletefilename and Applicant_Document_Type__c=:fileType];
        return contentVersions.isEmpty() ? null : contentVersions[0];
    }

    private static void deleteContentDocument(Id contentDocumentId) {
        // Delete the ContentDocument, which will cascade delete associated ContentVersion and ContentDocumentLink records
        delete [SELECT Id FROM ContentDocument WHERE Id = :contentDocumentId];

    }
}