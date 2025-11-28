global class Apfs_AzureFileRetrieverBatch implements Database.Batchable<sObject>, Database.AllowsCallouts {
    
    // Map of document types to their source object and field
    private static final Map<String, String> DOC_TYPE_TO_SOURCE = new Map<String, String>{
        'Self Photo' => 'Contact.Azure_Passport_Photo_Url__c',
            'Signature' => 'Contact.Azure_Signature_Image_Url__c',
            'Aadhaar Card' => 'Contact.Azure_Aadhar_Card_Url__c',
            'Class Ten Marks Card' => 'Contact.Azure_Class_Ten_Marks_Card_Url__c',
            'Class Twelve Marks Card' => 'Contact.Azure_Class_Twelve_Marks_Card_Url__c',
            'College Fee Receipt' => 'Admission__c.Azure_Admission_Proof_Url__c',
            'Bonafide Certificate' => 'Admission__c.Azure_Admission_Proof_Url__c',
            'Bank Proof' => 'Bank_Detail__c.Azure_Bank_Proof_Url__c'
            };
                
                // Set of supported file extensions
                private static final Set<String> SUPPORTED_EXTENSIONS = new Set<String>{
                    'jpg', 'jpeg', 'png', 'pdf'
                        };
                            
                            // Map of document types to expected file extensions
                            private static final Map<String, Set<String>> DOC_TYPE_TO_EXPECTED_EXTENSIONS = new Map<String, Set<String>>{
                                'Self Photo' => new Set<String>{'jpg', 'jpeg', 'png'},
                                    'Signature' => new Set<String>{'jpg', 'jpeg', 'png'},
                                        'Aadhaar Card' => new Set<String>{'jpg', 'jpeg', 'png', 'pdf'},
                                            'Class Ten Marks Card' => new Set<String>{'jpg', 'jpeg', 'png', 'pdf'},
                                                'Class Twelve Marks Card' => new Set<String>{'jpg', 'jpeg', 'png', 'pdf'},
                                                    'College Fee Receipt' => new Set<String>{'jpg', 'jpeg', 'png', 'pdf'},
                                                        'Bonafide Certificate' => new Set<String>{'jpg', 'jpeg', 'png', 'pdf'},
                                                            'Bank Proof' => new Set<String>{'jpg', 'jpeg', 'png', 'pdf'}
                            };
                                
                                // Map of document types to default file extensions
                                private static final Map<String, String> DOC_TYPE_TO_DEFAULT_EXTENSION = new Map<String, String>{
                                    'Self Photo' => '.jpeg',
                                        'Signature' => '.png',
                                        'Aadhaar Card' => '.jpeg',
                                        'Class Ten Marks Card' => '.pdf',
                                        'Class Twelve Marks Card' => '.pdf',
                                        'College Fee Receipt' => '.pdf',
                                        'Bank Proof' => '.pdf'
                                        };
                                            
                                         
  
    global Database.QueryLocator start(Database.BatchableContext bc) {
        System.debug('DEBUG: Entering start method for batch job ID: ' + bc.getJobId());
        String query = 'SELECT Id, Azure_Passport_Photo_Url__c, Azure_Signature_Image_Url__c, ' +
            'Azure_Aadhar_Card_Url__c, Azure_Class_Ten_Marks_Card_Url__c, ' +
            'Azure_Class_Twelve_Marks_Card_Url__c, ' +
            '(SELECT Id, OwnerId FROM Applications__r WHERE Application_External_Status__c = \'Submitted\' LIMIT 1), ' +
            '(SELECT Id, Azure_Admission_Proof_Url__c FROM Admissions__r LIMIT 1) ' +
            'FROM Contact WHERE Id IN (SELECT Contact__c FROM Application__c ' +
            'WHERE Application_External_Status__c = \'Submitted\')';
        System.debug('DEBUG: Query for Contact records: ' + query);
        return Database.getQueryLocator(query);
    }
    
    
    
    global void execute(Database.BatchableContext bc, List<Contact> scope) {
        System.debug('DEBUG: Entering execute method for batch job ID: ' + bc.getJobId() + ', Scope size: ' + scope.size());
        
        // Map to store Contact Id to Application__c and Admission__c records
        Map<Id, Application__c> contactToApplicationMap = new Map<Id, Application__c>();
        Map<Id, Admission__c> contactToAdmissionMap = new Map<Id, Admission__c>();
        Set<Id> contactIds = new Set<Id>();
        Set<Id> applicationIds = new Set<Id>();
        
        // Collect Contact IDs and map Applications and Admissions
        for (Contact con : scope) {
            contactIds.add(con.Id);
            if (!con.Applications__r.isEmpty()) {
                contactToApplicationMap.put(con.Id, con.Applications__r[0]);
                applicationIds.add(con.Applications__r[0].Id);
            }
            if (!con.Admissions__r.isEmpty()) {
                contactToAdmissionMap.put(con.Id, con.Admissions__r[0]);
            }
        }
        System.debug('DEBUG: Collected Contact IDs: ' + contactIds.size() + ', Contacts: ' + contactIds);
        System.debug('DEBUG: Contact to Application map size: ' + contactToApplicationMap.size());
        System.debug('DEBUG: Contact to Admission map size: ' + contactToAdmissionMap.size());
        System.debug('DEBUG: Application IDs: ' + applicationIds);
        
        // Query Bank_Detail__c records for related Contacts
        Map<Id, Bank_Detail__c> contactToBankDetailsMap = new Map<Id, Bank_Detail__c>();
        for (Bank_Detail__c bank : [
            SELECT Contact__c, Azure_Bank_Proof_Url__c
            FROM Bank_Detail__c
            WHERE Contact__c IN :contactIds
            ORDER BY CreatedDate DESC
        ]) {
            if (!contactToBankDetailsMap.containsKey(bank.Contact__c)) {
                contactToBankDetailsMap.put(bank.Contact__c, bank);
            }
        }
        System.debug('DEBUG: Retrieved Bank_Detail__c records: ' + contactToBankDetailsMap.size());
        
        // Query existing ContentDocuments linked to Contacts or Applications
        Map<Id, Set<String>> contactToExistingDocs = new Map<Id, Set<String>>();
        Set<Id> contentDocumentIds = new Set<Id>();
        Map<Id, Id> contentDocToLinkedEntity = new Map<Id, Id>();
        for (ContentDocumentLink cdl : [
            SELECT ContentDocumentId, LinkedEntityId, ContentDocument.Title
            FROM ContentDocumentLink
            WHERE LinkedEntityId IN :contactIds OR LinkedEntityId IN :applicationIds
        ]) {
            contentDocumentIds.add(cdl.ContentDocumentId);
            contentDocToLinkedEntity.put(cdl.ContentDocumentId, cdl.LinkedEntityId);
            Id contactId = contactIds.contains(cdl.LinkedEntityId) ? cdl.LinkedEntityId :
            contactToApplicationMap.containsKey(cdl.LinkedEntityId) ?
                contactToApplicationMap.get(cdl.LinkedEntityId).Contact__c : null;
            if (contactId != null && cdl.ContentDocument.Title != null) {
                String normalizedTitle = cdl.ContentDocument.Title.trim().toLowerCase();
                if (!contactToExistingDocs.containsKey(contactId)) {
                    contactToExistingDocs.put(contactId, new Set<String>());
                }
                contactToExistingDocs.get(contactId).add(normalizedTitle);
                System.debug('DEBUG: Found ContentDocumentLink for Contact ID: ' + contactId +
                             ', LinkedEntityId: ' + cdl.LinkedEntityId +
                             ', ContentDocumentId: ' + cdl.ContentDocumentId +
                             ', Title: ' + cdl.ContentDocument.Title +
                             ', Normalized Title: ' + normalizedTitle);
            }
        }
        
        // Query ContentVersion for Applicant_Document_Type__c
        for (ContentVersion cv : [
            SELECT ContentDocumentId, Applicant_Document_Type__c
            FROM ContentVersion
            WHERE ContentDocumentId IN :contentDocumentIds
            AND Applicant_Document_Type__c != NULL
        ]) {
            Id linkedEntityId = contentDocToLinkedEntity.get(cv.ContentDocumentId);
            Id contactId = contactIds.contains(linkedEntityId) ? linkedEntityId :
            contactToApplicationMap.containsKey(linkedEntityId) ?
                contactToApplicationMap.get(linkedEntityId).Contact__c : null;
            if (contactId != null && cv.Applicant_Document_Type__c != null) {
                String normalizedDocType = cv.Applicant_Document_Type__c.trim().toLowerCase();
                if (!contactToExistingDocs.containsKey(contactId)) {
                    contactToExistingDocs.put(contactId, new Set<String>());
                }
                contactToExistingDocs.get(contactId).add(normalizedDocType);
                System.debug('DEBUG: Found ContentVersion for Contact ID: ' + contactId +
                             ', LinkedEntityId: ' + linkedEntityId +
                             ', ContentDocumentId: ' + cv.ContentDocumentId +
                             ', Applicant_Document_Type__c: ' + cv.Applicant_Document_Type__c +
                             ', Normalized Applicant_Document_Type__c: ' + normalizedDocType);
            }
        }
        System.debug('DEBUG: Existing documents per Contact: ' + contactToExistingDocs);
        
        // List to store new ContentVersion records
        List<ContentVersion> newContentVersions = new List<ContentVersion>();
        // Map to track ContentVersion to related Contact and Application Ids
        Map<ContentVersion, Set<Id>> contentVersionToLinkedEntities = new Map<ContentVersion, Set<Id>>();
        
        // Process each Contact
        for (Contact con : scope) {
            Id contactId = con.Id;
            Application__c app = contactToApplicationMap.get(contactId);
            Admission__c adm = contactToAdmissionMap.get(contactId);
            Bank_Detail__c bankDetails = contactToBankDetailsMap.get(contactId);
            System.debug('DEBUG: Processing Contact ID: ' + contactId +
                         ', Application exists: ' + (app != null) +
                         ', Admission exists: ' + (adm != null) +
                         ', Bank_Detail__c exists: ' + (bankDetails != null));
            
            if (app == null) {
                System.debug('DEBUG: Skipping Contact ID: ' + contactId + ' due to no related Application__c');
                continue;
            }
            
            // Get existing document types for the contact
            Set<String> existingDocs = contactToExistingDocs.get(contactId) != null ?
                contactToExistingDocs.get(contactId) :
            new Set<String>();
            System.debug('DEBUG: Existing documents for Contact ID ' + contactId + ': ' + existingDocs);
            
            // Handle Bonafide Certificate and College Fee Receipt together
            Boolean isAdmissionDocumentProcessed = false;
            String selectedDocType = null;
            String fileUrl = null;
            
            // Check for Bonafide Certificate and College Fee Receipt
            if (adm != null && !isAdmissionDocumentProcessed) {
                String fieldName = 'Azure_Admission_Proof_Url__c';
                fileUrl = (String) adm.get(fieldName);
                if (String.isNotBlank(fileUrl)) {
                    String lowerCaseUrl = fileUrl.toLowerCase();
                    // Prioritize based on URL content
                    if (lowerCaseUrl.contains('template') && !existingDocs.contains('bonafide certificate') && !existingDocs.contains('bonafide_certificate')) {
                        selectedDocType = 'Bonafide Certificate';
                    } else if (lowerCaseUrl.contains('admission') && !existingDocs.contains('college fee receipt') && !existingDocs.contains('college_fee_receipt')) {
                        selectedDocType = 'College Fee Receipt';
                    }
                    System.debug('DEBUG: URL for Admission__c.Azure_Admission_Proof_Url__c: ' + fileUrl +
                                 ', Contains "template": ' + lowerCaseUrl.contains('template') +
                                 ', Contains "admission": ' + lowerCaseUrl.contains('admission') +
                                 ', Selected document type: ' + selectedDocType);
                } else {
                    System.debug('DEBUG: No URL found for Admission__c.Azure_Admission_Proof_Url__c for Contact ID: ' + contactId);
                }
            }
            
            // Process the selected document type (Bonafide Certificate or College Fee Receipt)
            if (selectedDocType != null && String.isNotBlank(fileUrl)) {
                // Get file name and extension from URL
                Map<String, String> fileInfo = getFileNameAndExtension(fileUrl, selectedDocType);
                String fileName = fileInfo.get('fileName');
                String fileExtension = fileInfo.get('extension');
                String extWithoutDot = fileExtension.substring(1).toLowerCase();
                
                // Validate file extension
                if (!DOC_TYPE_TO_EXPECTED_EXTENSIONS.get(selectedDocType).contains(extWithoutDot)) {
                    System.debug(LoggingLevel.ERROR, 'ERROR: Invalid file extension ' + fileExtension +
                                 ' for document type ' + selectedDocType + ', expected: ' + DOC_TYPE_TO_EXPECTED_EXTENSIONS.get(selectedDocType));
                } else {
                    // Retrieve file from URL
                    Blob fileContent;
                    try {
                        fileContent = retrieveFileFromUrl(fileUrl);
                        if (fileContent == null || fileContent.size() == 0) {
                            System.debug(LoggingLevel.ERROR, 'ERROR: Retrieved file for ' + selectedDocType + ' from URL: ' + fileUrl + ' is empty or null');
                        } else {
                            System.debug('DEBUG: Successfully retrieved file for ' + selectedDocType + ' from URL: ' + fileUrl +
                                         ', Size: ' + fileContent.size() + ' bytes');
                            
                            // Create ContentVersion
                            ContentVersion cv = new ContentVersion();
                            String formattedDocType = selectedDocType.replace(' ', '_');
                            cv.Title = formattedDocType + fileExtension; // e.g., Bonafide_Certificate.pdf
                            cv.PathOnClient = formattedDocType + '_' + fileName; // e.g., Bonafide_Certificate_APS-0000001184_a01Bg00000Pi0hHIAR.pdf
                            System.debug('DEBUG: Setting Title for ' + selectedDocType + ' to: ' + cv.Title);
                            System.debug('DEBUG: Setting PathOnClient for ' + selectedDocType + ' to: ' + cv.PathOnClient);
                            cv.VersionData = fileContent;
                            cv.FirstPublishLocationId = contactId; // Initially link to Contact
                            cv.Applicant_Document_Type__c = selectedDocType;
                            cv.Contact__c = contactId;
                            cv.Applicant_Document_Status__c = 'Uploaded';
                            cv.Application__c = app.Id;
                            cv.OwnerId = app.OwnerId;
                            newContentVersions.add(cv);
                            
                            // Track entities to link (Contact and Application)
                            contentVersionToLinkedEntities.put(cv, new Set<Id>{contactId, app.Id});
                            System.debug('DEBUG: Created ContentVersion for ' + selectedDocType + ', Contact ID: ' + contactId +
                                         ', Application ID: ' + app.Id + ', Title: ' + cv.Title +
                                         ', PathOnClient: ' + cv.PathOnClient +
                                         ', Applicant_Document_Type__c: ' + selectedDocType);
                            
                            isAdmissionDocumentProcessed = true;
                        }
                    } catch (Exception e) {
                        System.debug(LoggingLevel.ERROR, 'ERROR: Failed to retrieve file for ' + selectedDocType + ' from URL: ' + fileUrl +
                                     ', Error: ' + e.getMessage());
                    }
                }
            }
            
            // Process remaining document types (excluding Bonafide Certificate and College Fee Receipt)
            for (String docType : DOC_TYPE_TO_SOURCE.keySet()) {
                if (docType == 'Bonafide Certificate' || docType == 'College Fee Receipt') {
                    continue; // Skip as these are handled above
                }
                
                String normalizedDocType = docType.trim().toLowerCase();
                if (existingDocs.contains(normalizedDocType)) {
                    System.debug('DEBUG: Document type: ' + docType + ' (normalized: ' + normalizedDocType +
                                 ') already exists for Contact ID: ' + contactId + ', skipping URL retrieval');
                    continue;
                }
                
                System.debug('DEBUG: Missing document type: ' + docType + ' for Contact ID: ' + contactId);
                
                // Get the source object and field for this document type
                String[] sourceParts = DOC_TYPE_TO_SOURCE.get(docType).split('\\.');
                String objectName = sourceParts[0];
                String fieldName = sourceParts[1];
                fileUrl = null;
                
                // Retrieve the URL based on the source object
                if (objectName == 'Contact') {
                    fileUrl = (String) con.get(fieldName);
                } else if (objectName == 'Admission__c' && adm != null) {
                    fileUrl = (String) adm.get(fieldName);
                } else if (objectName == 'Bank_Detail__c' && bankDetails != null) {
                    fileUrl = (String) bankDetails.get(fieldName);
                } else {
                    System.debug('DEBUG: No source found for document type: ' + docType + ' for Contact ID: ' + contactId);
                    continue;
                }
                System.debug('DEBUG: Document type: ' + docType + ', Source: ' + objectName + '.' + fieldName + ', URL: ' + fileUrl);
                
                if (String.isNotBlank(fileUrl)) {
                    // Get file name and extension from URL
                    Map<String, String> fileInfo = getFileNameAndExtension(fileUrl, docType);
                    String fileName = fileInfo.get('fileName');
                    String fileExtension = fileInfo.get('extension');
                    String extWithoutDot = fileExtension.substring(1).toLowerCase();
                    
                    // Validate file extension
                    if (!DOC_TYPE_TO_EXPECTED_EXTENSIONS.get(docType).contains(extWithoutDot)) {
                        System.debug(LoggingLevel.ERROR, 'ERROR: Invalid file extension ' + fileExtension +
                                     ' for document type ' + docType + ', expected: ' + DOC_TYPE_TO_EXPECTED_EXTENSIONS.get(docType));
                        continue;
                    }
                    
                    // Retrieve file from URL
                    Blob fileContent;
                    try {
                        fileContent = retrieveFileFromUrl(fileUrl);
                        if (fileContent == null || fileContent.size() == 0) {
                            System.debug(LoggingLevel.ERROR, 'ERROR: Retrieved file for ' + docType + ' from URL: ' + fileUrl + ' is empty or null');
                            continue;
                        }
                        System.debug('DEBUG: Successfully retrieved file for ' + docType + ' from URL: ' + fileUrl +
                                     ', Size: ' + fileContent.size() + ' bytes');
                    } catch (Exception e) {
                        System.debug(LoggingLevel.ERROR, 'ERROR: Failed to retrieve file for ' + docType + ' from URL: ' + fileUrl +
                                     ', Error: ' + e.getMessage());
                        continue;
                    }
                    
                    // Create ContentVersion
                    ContentVersion cv = new ContentVersion();
                    String formattedDocType = docType.replace(' ', '_');
                    cv.Title = formattedDocType + fileExtension; // e.g., Class_Twelve_Marks_Card.pdf
                    cv.PathOnClient = formattedDocType + '_' + fileName; // e.g., Class_Twelve_Marks_Card_APS-0000001184_a01Bg00000Pi0hHIAR_Tweleve.pdf
                    System.debug('DEBUG: Setting Title for ' + docType + ' to: ' + cv.Title);
                    System.debug('DEBUG: Setting PathOnClient for ' + docType + ' to: ' + cv.PathOnClient);
                    cv.VersionData = fileContent;
                    cv.FirstPublishLocationId = contactId; // Initially link to Contact
                    cv.Applicant_Document_Type__c = docType;
                    cv.Contact__c = contactId;
                    cv.Applicant_Document_Status__c = 'Uploaded';
                    cv.Application__c = app.Id;
                    cv.OwnerId = app.OwnerId;
                    newContentVersions.add(cv);
                    
                    // Track entities to link (Contact and Application)
                    contentVersionToLinkedEntities.put(cv, new Set<Id>{contactId, app.Id});
                    System.debug('DEBUG: Created ContentVersion for ' + docType + ', Contact ID: ' + contactId +
                                 ', Application ID: ' + app.Id + ', Title: ' + cv.Title +
                                 ', PathOnClient: ' + cv.PathOnClient +
                                 ', Applicant_Document_Type__c: ' + docType);
                } else {
                    System.debug('DEBUG: No URL found for document type: ' + docType + ' for Contact ID: ' + contactId);
                }
            }
        }
        
        // Insert new ContentVersion records
        if (!newContentVersions.isEmpty()) {
            System.debug('DEBUG: Preparing to insert ' + newContentVersions.size() + ' ContentVersion records');
            try {
                insert newContentVersions;
                System.debug('DEBUG: Successfully inserted ' + newContentVersions.size() + ' ContentVersion records');
                
                // Create ContentDocumentLinks for Applications
                List<ContentDocumentLink> cdLinks = new List<ContentDocumentLink>();
                for (ContentVersion cv : newContentVersions) {
                    // Get the ContentDocumentId after insert
                    Id contentDocumentId = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id LIMIT 1].ContentDocumentId;
                    System.debug('DEBUG: ContentVersion ID: ' + cv.Id + ', ContentDocument ID: ' + contentDocumentId);
                    
                    // Create ContentDocumentLink for each related entity (Contact and Application)
                    for (Id entityId : contentVersionToLinkedEntities.get(cv)) {
                        ContentDocumentLink cdl = new ContentDocumentLink();
                        cdl.ContentDocumentId = contentDocumentId;
                        cdl.LinkedEntityId = entityId;
                        cdl.ShareType = 'V'; // Viewer permission
                        cdl.Visibility = 'AllUsers';
                        cdLinks.add(cdl);
                    }
                }
                System.debug('DEBUG: Prepared ' + cdLinks.size() + ' ContentDocumentLink records');
                
                // Insert ContentDocumentLinks
                if (!cdLinks.isEmpty()) {
                    insert cdLinks;
                    System.debug('DEBUG: Successfully inserted ' + cdLinks.size() + ' ContentDocumentLink records');
                }
            } catch (Exception e) {
                System.debug(LoggingLevel.ERROR, 'ERROR: Failed to insert ContentVersion or ContentDocumentLink: ' + e.getMessage());
            }
        } else {
            System.debug('DEBUG: No new ContentVersion records to insert');
        }
        
        System.debug('DEBUG: Exiting execute method for batch job ID: ' + bc.getJobId());
    }
    
    global void finish(Database.BatchableContext bc) {
        System.debug('DEBUG: Entering finish method for batch job ID: ' + bc.getJobId());
        System.debug('DEBUG: Batch job completed.');
    }
    
    // Helper method to retrieve file from URL
    private Blob retrieveFileFromUrl(String fileUrl) {
        System.debug('DEBUG: Attempting to retrieve file from URL: ' + fileUrl);
        HttpRequest req = new HttpRequest();
        req.setEndpoint(fileUrl);
        req.setMethod('GET');
        req.setTimeout(120000); 
        Http http = new Http();
        HttpResponse res = http.send(req);
        
        if (res.getStatusCode() == 200) {
            Blob fileContent = res.getBodyAsBlob();
            System.debug('DEBUG: Successfully retrieved file from URL: ' + fileUrl +
                         ', Size: ' + (fileContent != null ? fileContent.size() : 0) + ' bytes');
            return fileContent;
        } else {
            throw new CalloutException('Failed to retrieve file from URL: ' + fileUrl + ', Status: ' + res.getStatus());
        }
    }
    
    // Helper method to get file name and extension from URL
    private Map<String, String> getFileNameAndExtension(String fileUrl, String docType) {
        Map<String, String> fileInfo = new Map<String, String>{'fileName' => '', 'extension' => null};
            if (String.isNotBlank(fileUrl)) {
                // Extract the file name before query parameters
                String fileName = fileUrl.substringAfterLast('/').split('\\?')[0];
                System.debug('DEBUG: Extracted file name from URL ' + fileUrl + ': ' + fileName);
                fileInfo.put('fileName', fileName);
                
                // Extract extension
                String[] parts = fileName.split('\\.');
                if (parts.size() > 1) {
                    String ext = parts[parts.size() - 1].toLowerCase();
                    System.debug('DEBUG: Extracted extension from file name ' + fileName + ': ' + ext);
                    if (SUPPORTED_EXTENSIONS.contains(ext)) {
                        fileInfo.put('extension', '.' + ext);
                    } else {
                        System.debug('DEBUG: Extension ' + ext + ' not in SUPPORTED_EXTENSIONS for docType ' + docType);
                    }
                } else {
                    System.debug('DEBUG: No valid extension found in file name ' + fileName + ' for docType ' + docType);
                }
            } else {
                System.debug('DEBUG: URL is blank for docType ' + docType);
            }
        
        // Fall back to default extension if no valid extension found
        if (fileInfo.get('extension') == null) {
            String defaultExt = DOC_TYPE_TO_DEFAULT_EXTENSION.get(docType);
            fileInfo.put('extension', defaultExt);
            fileInfo.put('fileName', docType.replace(' ', '_') + defaultExt); // Fallback file name
            System.debug('DEBUG: Using default extension for docType ' + docType + ': ' + defaultExt);
        }
        
        System.debug('DEBUG: Determined file info for URL ' + fileUrl + ' and docType ' + docType + ': ' + fileInfo);
        return fileInfo;
    }
}