/******************************************************************************************/
/* Description : This class is created for downloading contentVersion files in bulk of Contact records. 
 * 				 The class is a controller class for ContactsFileDownload LWC component.
 * Date        : 27-05-2025
 * Aurthor     : Alka Rani Tigga [alka.tigga@azimpermjifoundation.org]
/******************************************************************************************/
public without sharing class ContactsFileDownloadController {
    
    @AuraEnabled
    public static string getDocStatusList() 
    {
        List<PicklistValues> docStatus = new List<PicklistValues>();
    	Schema.DescribeFieldResult fieldResult = ContentVersion.Applicant_Document_Status__c.getDescribe();
        List<Schema.PicklistEntry> ple = fieldResult.getPicklistValues();
		for(Schema.PicklistEntry pickListVal : ple)
        {
            PicklistValues doc = new PicklistValues();
			doc.label = pickListVal.getLabel();
            doc.value = pickListVal.getValue();
            docStatus.add(doc); 
        }
        System.debug('docStatus==>'+docStatus);
        return JSON.serialize(docStatus);
	}
    
    @AuraEnabled
    public static string getDocTypeList() 
    {
        List<PicklistValues> docType = new List<PicklistValues>();
    	Schema.DescribeFieldResult fieldResult = ContentVersion.Applicant_Document_Type__c.getDescribe();
        List<Schema.PicklistEntry> ple = fieldResult.getPicklistValues();
		for(Schema.PicklistEntry pickListVal : ple)
        {
            PicklistValues doc = new PicklistValues();
			doc.label = pickListVal.getLabel();
            doc.value = pickListVal.getValue();
            docType.add(doc); 
        }
        System.debug('docType==>'+docType);
        return JSON.serialize(docType);
	}
    
    @AuraEnabled
    public static List<String> listOfContacts(Integer numberofFiles, String statusType, String docType) 
    {
        List<String> contactIDs = new List<String>();
        List<String> scholarshipEdition = new List<String>();
        List<Scholarship_Edition__c> schList = [SELECT Id, Name FROM Scholarship_Edition__c WHERE Is_Active_Edition__c = TRUE];
        for(Scholarship_Edition__c schEd : schList)
            scholarshipEdition.add(schEd.Name);
        List<Application__c> appList = [SELECT Id, Name, Contact__c FROM Application__c WHERE 
                                        Scholarship_Edition__c IN : scholarshipEdition 
                                  		AND Contact__c IN (SELECT Contact__c FROM ContentVersion USING SCOPE Team 
                                                     	   WHERE applicant_Document_status__c =: statusType 
                                                     	   AND Applicant_Document_Type__c =: docType)
                                  		LIMIT : numberofFiles];
        for(Application__c app : appList)
        {
            contactIDs.add(app.Contact__c); 
        }
        System.debug('contactIDs==>'+contactIDs);
        return contactIDs;
    }
    @AuraEnabled
    public static List<FileWrapper> downloadContactsFiles(List<String> contactIDs,String statusType, String docType) 
    {
        List<FileWrapper> files = new List<FileWrapper>();
        Map<String,String> mapOfContactAndApplication = new Map<String,String>();
        List<Application__c> appList = [SELECT id,name,Contact__c FROM Application__c WHERE Contact__c IN : contactIDs];
        String query = 'SELECT Id, Contact__c, Title, Applicant_Document_Type__c, Applicant_Document_Status__c, '; 
               query += 'FileType, FileExtension, ContentDocumentId, VersionData FROM ContentVersion USING SCOPE Team ';
        	   query += 'WHERE Contact__c IN : contactIDs AND applicant_Document_status__c =: statusType ';
               query += 'AND Applicant_Document_Type__c =: docType ';
        List<ContentVersion> contentVersionList = Database.query(query);
        for(Application__c app : appList)
        {
            mapOfContactAndApplication.put(app.Contact__c,app.Name);
        }
        for (ContentVersion ver : contentVersionList) 
        {
            if (ver != null) 
            {
                String base64Data = EncodingUtil.base64Encode(ver.VersionData);
                String fileName = '';
                if(mapOfContactAndApplication.containsKey(ver.Contact__c))
                    fileName = ver.Contact__c + '_' + mapOfContactAndApplication.get(ver.Contact__c) + '_' + ver.Title + '.' + ver.FileExtension;
                else
                	fileName = ver.Contact__c + '_' + ver.Title + '.' + ver.FileExtension;
                files.add(new FileWrapper(fileName, base64Data));
            }
        }
        return files;//new ContactFileWrapper(files);
    }
    
    public class FileWrapper {
        @AuraEnabled public String fileName { get; set; }
        @AuraEnabled public String fileContent { get; set; }
        
        public FileWrapper(String fileName, String fileContent) {
            this.fileName = fileName;
            this.fileContent = fileContent;
        }
    }
    
    public class ContactFileWrapper {
        //@AuraEnabled public String zipFileName { get; set; }
        @AuraEnabled public List<FileWrapper> files { get; set; }
        
        public ContactFileWrapper(List<FileWrapper> files) {
            //this.zipFileName = zipFileName;
            this.files = files;
        }
    }
    
    public class PicklistValues{
        public string label;
        public string value;
    }
}