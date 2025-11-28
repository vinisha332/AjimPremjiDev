public class APFS_VerifierController {

    /**
     * Fetch a specific document by Application Id and Document Type
     *
     * @param applicationId The Application Id
     * @param documentType The Applicant Document Type to fetch
     * @return ContentVersionDataWrapper containing the document details
     */
 @AuraEnabled
public static ContentVersionDataWrapper getDocumentByType(String applicationId, String documentType) {
    ContentVersionDataWrapper dataWrapper = new ContentVersionDataWrapper();

    try {
        // Get the related Contact Id from Application
        Id contactId = [
            SELECT Contact__c 
            FROM Application__c 
            WHERE Id = :applicationId 
            LIMIT 1
        ].Contact__c;

        if (contactId == null) {
            throw new APFS_CustomException('No Contact linked to this Application.');
        }

        // Get all ContentDocumentIds linked to that Contact
        List<ContentDocumentLink> contentDocumentLinks = [
            SELECT ContentDocumentId
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :contactId
        ];

        Set<Id> contentDocumentIds = new Set<Id>();
        for (ContentDocumentLink link : contentDocumentLinks) {
            contentDocumentIds.add(link.ContentDocumentId);
        }

        List<String> documentTypesToCheck = new List<String>{documentType};
        // Only if the requested type is Bonafide Certificate, add fallback
        if (documentType == 'Bonafide Certificate') {
            documentTypesToCheck.add('College Fee Receipt');
        }

        if (!contentDocumentIds.isEmpty()) {
            ContentVersion version;
            for (String docType : documentTypesToCheck) {
                List<ContentVersion> matchedDocuments = [
                    SELECT Id, Title, Applicant_Document_Type__c, Applicant_Document_Status__c, 
                           Application__c, FileType, FileExtension, ContentDocumentId, L1_Comment__c, L2_Comment__c, L3_Comment__c, 
                           ContentUrl, VersionNumber, VersionData, PathOnClient, Application_Document_Comment__c
                    FROM ContentVersion
                    WHERE ContentDocumentId IN :contentDocumentIds
                    AND IsLatest = true
                    AND Applicant_Document_Type__c = :docType
                    LIMIT 1
                ];

                if (!matchedDocuments.isEmpty()) {
                    version = matchedDocuments[0];
                    break; // stop at the first found document
                }
            }

            if (version != null) {
                dataWrapper.Id = version.id;
                dataWrapper.title = version.Title;
                dataWrapper.pathOnClient = version.PathOnClient;
                dataWrapper.docType = version.Applicant_Document_Type__c;
                dataWrapper.status = version.Applicant_Document_Status__c;
                dataWrapper.encodedVersionData = EncodingUtil.base64Encode(version.VersionData);
                dataWrapper.comments = version.Application_Document_Comment__c;
                dataWrapper.contentDocumentId = version.ContentDocumentId;
                dataWrapper.contentVersionId = version.Id;
                dataWrapper.l1Comment = version.L1_Comment__c;
                dataWrapper.l2Comment = version.L2_Comment__c;
                dataWrapper.l3Comment = version.L3_Comment__c;
            }
        }

    } catch (Exception e) {
        // Log the error using a custom debug utility
        APFS_DebugLogUtility.logError(
            'Class', 
            'APFS_VerifierController', 
            'getDocumentByType', 
            e.getMessage(), 
            UserInfo.getUserId()
        );

        throw new APFS_CustomException(e.getMessage());
    }

    return dataWrapper;
}

    // Wrapper class for returning document data
    public class ContentVersionDataWrapper {
        @AuraEnabled public String Id;
        @AuraEnabled public String title;
        @AuraEnabled public String pathOnClient;
        @AuraEnabled public String docType;
        @AuraEnabled public String status; // new field
        @AuraEnabled public String encodedVersionData;
        @AuraEnabled public String comments;
        @AuraEnabled public String contentDocumentId;
        @AuraEnabled public String contentVersionId; // new field
        @AuraEnabled public String l1Comment;
        @AuraEnabled public String l2Comment;
        @AuraEnabled public String l3Comment;
    }
}