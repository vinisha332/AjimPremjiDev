public with sharing class Apfs_AzureFileUploader {
    
    @AuraEnabled
    public static String uploadToAzure(String fileName, String base64File, Id applicationId, Id contactId, String docType) {
        if (docType == null || string.isBlank(docType)) {
            return 'Something Went Wrong. Please try again...';
        } else {
            try {
                // 🔹 Lookup Application Name
                String appName = '';
                try {
                    Application__c app = [SELECT Name FROM Application__c WHERE Id = :applicationId LIMIT 1];
                    appName = app.Name; } catch (Exception e) { return 'Error: Unable to fetch Application Name for Id: ' + applicationId; }
                
                
                //Map docType → folder name
                Map<String, String> folderMap = new Map<String, String>{
                    'Aadhaar Card'        => 'aadhar',
                        'College Fee Receipt'=> 'admission-proof',
                        'Bonafide Certificate'=> 'admission-proof',
                        'Bank Proof'      => 'bank-documents',
                        'Self Photo'    => 'profile-photo',
                        'Class Ten Marks Card' => 'tenth',
                        'Class Twelve Marks Card' => 'twelth',
                        'Signature'     => 'signature'
                        };
                            
                            String folderName = folderMap.containsKey(docType) ? folderMap.get(docType) : 'others';
                
                //Build Azure-safe filename
                String azureFileName = appName + '_' + applicationId + '_' + fileName;
                
                if (docType == 'Bank Proof') {
                    try {
                        Bank_Detail__c bank = [
                            SELECT Id, Azure_Bank_Proof_Url__c, Encrypted_Bank_Account_Number__c, Bank_Ifsc_Code__c 
                            FROM Bank_Detail__c 
                            WHERE Contact__c = :contactId 
                            LIMIT 1
                        ];
                        
                        if (bank != null) {
                            azureFileName = appName + '_' + applicationId + '_' 
                                + bank.Encrypted_Bank_Account_Number__c + '_' 
                                + bank.Bank_Ifsc_Code__c + '_' 
                                + fileName;
                        }
                    } catch (Exception e) {
                        return 'Error: Unable to fetch Bank Details for Contact Id: ' + contactId;
                    }
                }
                
                // Retrieve Azure credentials from Custom Metadata
                Azure_Storage_Credentials__mdt creds = [
                    SELECT containerUrl__c, sasToken__c 
                    FROM Azure_Storage_Credentials__mdt 
                    WHERE DeveloperName = 'Storage_credentials' 
                    LIMIT 1
                ];
                
                // Use retrieved values
                String containerUrl = creds.containerUrl__c;
                String sasToken = creds.sasToken__c;
                
                // 🔹 Construct full URL with folder
                String fullUrl = containerUrl + '/' + folderName + '/' + EncodingUtil.urlEncode(azureFileName, 'UTF-8') + '?' + sasToken;
                
                
                
                // 🔹 Decode base64
                if (base64File.contains(',')) { base64File = base64File.split(',')[1];
                                              }
                Blob fileBody = EncodingUtil.base64Decode(base64File);
                
                // 🔹 Upload to Azure
                HttpRequest req = new HttpRequest();
                req.setEndpoint(fullUrl);
                req.setMethod('PUT');
                req.setHeader('x-ms-blob-type', 'BlockBlob');
                req.setHeader('Content-Type', 'application/octet-stream');
                req.setBodyAsBlob(fileBody);
                
                Http http = new Http();
                HttpResponse res = http.send(req);
                
                if (res.getStatusCode() == 201) {
                    
                    String publicUrl = containerUrl + '/' + folderName + '/' + azureFileName + '?' + sasToken;
                    Contact con = [SELECT Id, Azure_Aadhar_Card_Url__c, Azure_Passport_Photo_Url__c, Azure_Signature_Image_Url__c, Azure_Class_Ten_Marks_Card_Url__c, Azure_Class_Twelve_Marks_Card_Url__c FROM Contact WHERE Id = :contactId LIMIT 1];
                    
                    if (docType == 'Self Photo') {
                        con.Azure_Passport_Photo_Url__c = publicUrl;
                    } else if (docType == 'Aadhaar Card') {
                        con.Azure_Aadhar_Card_Url__c = publicUrl;
                    } else if (docType == 'Class Ten Marks Card') {
                        con.Azure_Class_Ten_Marks_Card_Url__c = publicUrl;
                    } else if (docType == 'Class Twelve Marks Card') {
                        con.Azure_Class_Twelve_Marks_Card_Url__c = publicUrl;
                    } else if (docType == 'Signature') {
                        con.Azure_Signature_Image_Url__c = publicUrl;
                    } else if (docType == 'Bank Proof') {
                        Bank_Detail__c Bank=[Select Id,Azure_Bank_Proof_Url__c from Bank_Detail__c WHERE Contact__c = :contactId LIMIT 1];
                        Bank.Azure_Bank_Proof_Url__c = publicUrl;
                        update bank;
                    } else if (docType == 'Bonafide Certificate' || docType == 'College Admission Proof' || docType == 'College Fee Receipt' ) {
                        Admission__c Admission =[Select Id,Azure_Admission_Proof_Url__c from Admission__c WHERE Application__c = :applicationId LIMIT 1];
                        Admission.Azure_Admission_Proof_Url__c = publicUrl;
                        update Admission;
                    }else {
                        return 'Error: Unknown document type: ' + docType;
                        
                    } 
                    
                    update con; 
                    
                    return 'Success: File uploaded and URL saved to Contact. URL: ' + publicUrl;
                } else {
                    APFS_DebugLogUtility.logError('Class', 'Apfs_AzureFileUploader - '+applicationId, 'uploadToAzure - ' + doctype, res.getBody(), UserInfo.getUserId());
                    return 'Error: ' + res.getStatus() + ' - ' + res.getBody();
                }
                
            } catch (Exception e) {
                return 'Exception: ' + e.getMessage();
            }
        }
    }
    
}