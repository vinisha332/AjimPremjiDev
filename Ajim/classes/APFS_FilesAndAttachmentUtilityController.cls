public without sharing class APFS_FilesAndAttachmentUtilityController {
    
    @AuraEnabled
    public static void uploadFileToServer(
        List<String> base64Data, 
        List<String> fileName, 
        List<String> documentType, 
        Id applicationId
    ) {
        try {
            Id contactId = [SELECT ContactId FROM User WHERE Id = :UserInfo.getUserId()].ContactId;
            
            for (Integer i = 0; i < base64Data.size(); i++) {
                System.debug('i::'+i);                
                ContentVersion newContentVersion = createNewContentVersion(
                    base64Data[i], 
                    fileName[i], 
                    documentType[i], 
                    applicationId
                );
                System.debug('linkContentDocumentToContact---'+newContentVersion);
                
                // Link the content document to the contact
                linkContentDocumentToContact(newContentVersion, contactId);
            }
            
        } catch (Exception e) {
            System.debug('exception esss'+e);
            throw new APFS_CustomException('Error fetching files: ' + e.getMessage());
        }
    }
    
    private static ContentVersion createNewContentVersion(String base64Data, String fileName, String documentType, Id applicationId) {
        Id contactId = [SELECT ContactId FROM User WHERE Id = :UserInfo.getUserId()].ContactId;
        ContentVersion contentVersion = new ContentVersion();
        contentVersion.VersionData = EncodingUtil.base64Decode(base64Data);
        contentVersion.Title = fileName;
        contentVersion.PathOnClient = fileName;
        contentVersion.Applicant_Document_Type__c = documentType;
        contentVersion.Application__c = applicationId;
        contentVersion.Contact__c = contactId;	
        contentVersion.Applicant_Document_Status__c = 'Uploaded';
        if (Test.isRunningTest()) {
            Id networkId = [SELECT Id FROM Network LIMIT 1].Id;
            contentVersion.NetworkId = networkId;
        }
        try{
            insert contentVersion;
            
        } catch (Exception e) {
            System.debug('exception esss'+e);
            throw new APFS_CustomException('Error fetching files: ' + e.getMessage());
        }
        return contentVersion;
    }
    
    //  method to create contentDocumentLink
    private static void linkContentDocumentToContact(ContentVersion contentVersion, Id contactId) {
        ContentDocumentLink contentDocumentLink = new ContentDocumentLink();
        contentDocumentLink.ContentDocumentId = [
            SELECT ContentDocumentId 
            FROM ContentVersion 
            WHERE Id = :contentVersion.Id
        ].ContentDocumentId;
        contentDocumentLink.LinkedEntityId = contactId;
        contentDocumentLink.ShareType = 'V';
        contentDocumentLink.Visibility = 'AllUsers';
        
        insert contentDocumentLink;
    }
}