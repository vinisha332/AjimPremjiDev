public without sharing class APFS_Offer_AgreementVfController {

    public Id contactId { get; set; }
    public Id applicationId { get; set; }
    public Contact contactRecord { get; set; }
    public Application__c application { get; set; }
    public String firstName { get; set; }
    public String lastName { get; set; }
    public String fathersName { get; set; }
    public String mothersName { get; set; }
    public String Phone { get; set; }
    public String Email { get; set; }
    public String communicationAddress { get; set; }
    public String applicationName { get; set; }
    public Offer__c offers { get; set; }
    public Decimal noOfYear { get; set; }
    public String TodaysDate { get; set; }
    public String offerstartdate { get; set; }
    public String offerenddate { get; set; }
    public String offerdate { get; set; }
    public Integer offerStartYear { get; set; }
    public Decimal scholarshipamount { get; set; }
    public String scholarshipAmountInWords { get; set; }
    public Integer scholarshipAmountInt { get; set; }
    public String formattedAmount { get; set; }
    public String CreatedDate { get; set; }
    public String documentUploadDate { get; set; }


    public String contentDocumentId { get; set; }
    public String imageUrl { get; set; }

    // Constructor
    public APFS_Offer_AgreementVfController() {
        try {
            // Fetch the application and contact information
           applicationId = ApexPages.currentPage().getParameters().get('id');
          //applicationId='a04C3000000Y5LRIA0';
            application = [SELECT Id, Name, CreatedDate FROM Application__c WHERE Id = :applicationId LIMIT 1];
            // Get the associated contact information
            contactId = [SELECT Id, Name, (SELECT Id FROM Applications__r WHERE Id = :applicationId) 
                         FROM Contact 
                         WHERE Id IN (SELECT Contact__c FROM Application__c WHERE Id = :applicationId)
                        ].Id;
            /*
            String contentDocumentIdParam = ApexPages.currentPage().getParameters().get('contentDocumentId');
            contentDocumentId = contentDocumentIdParam;
			*/
            system.debug('contactId:'+contactId);

            if (contactId != null) {
                contactRecord = [SELECT Id, FirstName, LastName, Full_Address__c, Father_Full_Name__c, Mother_Full_Name__c, Email, MobilePhone
                                 FROM Contact WHERE Id = :contactId];
            }
			            system.debug('contactRecord:'+contactRecord);
            // Fetch offer related to the application
         	system.debug('applicationId:'+applicationId);
            String offerId = [SELECT Id, Offer__c, Application__c 
                              FROM Application_Offer_Relation__c 
                              WHERE Application__c = :applicationId 
                              ORDER BY CreatedDate DESC 
                              LIMIT 1].Offer__c;
            system.debug('offerId:'+offerId);

            offers = [SELECT Id, Offer_End_Date__c, Offer_Start_Date__c, CreatedDate, Scholarship_Amount_Per_Annum__c, 
                              Net_Course_Duration__c 
                      FROM Offer__c 
                      WHERE Id = :offerId 
                      ORDER BY CreatedDate DESC 
                      LIMIT 1];
           system.debug('offers:'+offers);

            // Populate the fields with necessary values
            noOfYear = offers.Net_Course_Duration__c;
            offerstartdate = (offers.Offer_Start_Date__c != null) ? getFormattedDate(offers.Offer_Start_Date__c) : '';
            offerenddate = (offers.Offer_End_Date__c != null) ? getFormattedDate(offers.Offer_End_Date__c) : '';
            offerStartYear = (offers.Offer_Start_Date__c != null) ? offers.Offer_Start_Date__c.year() : null;
            offerdate = (offers.CreatedDate != null) ? getFormattedDate(offers.CreatedDate.date()) : '';

            scholarshipamount = offers.Scholarship_Amount_Per_Annum__c;
            scholarshipAmountInt = Math.floor(scholarshipamount).intValue();
            formattedAmount = String.valueOf(scholarshipAmountInt).replaceAll('(?<=\\d)(?=(\\d{3})+$)', ',');
            scholarshipAmountInWords = convertToWords(scholarshipAmountInt);

            // Get linked document information
            List<ContentDocumentLink> contentLinks = [
                SELECT ContentDocumentId 
                FROM ContentDocumentLink 
                WHERE LinkedEntityId = :applicationId 
                LIMIT 1
            ];
            if (!contentLinks.isEmpty()) {
                contentDocumentId = contentLinks[0].ContentDocumentId;
            }

            // Set contact and application related values
            firstName = contactRecord.FirstName != null ? contactRecord.FirstName : '';
            lastName = contactRecord.LastName != null ? contactRecord.LastName : '';
            fathersName = contactRecord.Father_Full_Name__c != null ? contactRecord.Father_Full_Name__c : '';
            mothersName = contactRecord.Mother_Full_Name__c != null ? contactRecord.Mother_Full_Name__c : '';
            Email = contactRecord.Email != null ? contactRecord.Email : '';
            Phone = contactRecord.MobilePhone != null ? contactRecord.MobilePhone : '';
            communicationAddress = contactRecord.Full_Address__c != null ? contactRecord.Full_Address__c : '';
            applicationName = application.Name != null ? application.Name : '';
           	CreatedDate = (application.CreatedDate != null) ? getFormattedDate(application.CreatedDate.date()) : '';
            List<ContentDocumentLink> contentLinkForSign = [
                SELECT ContentDocumentId 
                FROM ContentDocumentLink 
                WHERE LinkedEntityId = :contactId 
            ];
            System.debug('contentLinkForSign:'+contentLinkForSign);
            Set<Id> contentDocumentIds = new Set<Id>();
            for (ContentDocumentLink link : contentLinkForSign) {
                contentDocumentIds.add(link.ContentDocumentId);
            }
            // Fetch latest ContentVersion for the given ContentDocumentId
            ContentVersion cv = [ 
                SELECT Id,CreatedDate, Title, FileExtension, ContentDocumentId
                FROM ContentVersion 
                WHERE Applicant_Document_Type__c='Signed Scholarship Agreement'
                AND ContentDocumentId IN :contentDocumentIds 
                LIMIT 1
            ];
            system.debug('cv:'+cv);
           documentUploadDate = (cv.CreatedDate != null) ? getFormattedDate(cv.CreatedDate.date()) : '';

            // Generate public URL for the file
            imageUrl = 	'/sfc/servlet.shepherd/version/download/' 
                        + cv.Id;
            system.debug('imageUrl:'+imageUrl);

        } catch (Exception e) {
            ApexPages.addMessage(new ApexPages.Message(ApexPages.Severity.ERROR, 'Error: ' + e.getMessage()));
        }
    }

    // Method to handle saving and continuing the agreement process
    public PageReference redirectURL() {
        PageReference pageRef = new PageReference('https://www.salesforce.com');
        pageRef.setRedirect(true);
        return pageRef;
    }

    private void savePDFToContent(String base64String) {
        Blob pdfBlob = EncodingUtil.base64Decode(base64String);
        ContentVersion contentVersion = new ContentVersion();
        contentVersion.Title = 'GeneratedPDF';
        contentVersion.PathOnClient = 'GeneratedPDF.pdf';
        contentVersion.VersionData = pdfBlob;
        insert contentVersion;
    }
    // Method to format dates as dd/mm/yyyy
    private static String getFormattedDate(Date parameterDate) {
        if (parameterDate == null) {
            return ''; // Return an empty string if date is null
        }
        Integer day = parameterDate.day();
        Integer month = parameterDate.month();
        Integer year = parameterDate.year();

        // Format day and month with leading zeros if necessary
        String formattedDay = (day < 10 ? '0' : '') + String.valueOf(day);
        String formattedMonth = (month < 10 ? '0' : '') + String.valueOf(month);

        // Return formatted date string
        return formattedDay + '/' + formattedMonth + '/' + String.valueOf(year);
    }

    // Method to convert numbers into words (e.g., 1234 -> "One Thousand Two Hundred Thirty Four")
    private static String convertToWords(Integer scholarshipAmount) {
        if (scholarshipAmount == 0) {
            return 'Zero';
        }

        String[] units = new String[]{
            '', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine',
            'Ten', 'Eleven', 'Twelve', 'Thirteen', 'Fourteen', 'Fifteen', 'Sixteen',
            'Seventeen', 'Eighteen', 'Nineteen'
        };

        String[] tens = new String[]{
            '', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy', 'Eighty', 'Ninety'
        };

        String words = '';

        // Handle thousands
        if (scholarshipAmount >= 1000) {
            words += convertToWords(scholarshipAmount / 1000) + ' Thousand ';
            scholarshipAmount = scholarshipAmount - (scholarshipAmount / 1000) * 1000; // Get the remainder
        }

        // Handle hundreds
        if (scholarshipAmount >= 100) {
            words += units[scholarshipAmount / 100] + ' Hundred ';
            scholarshipAmount = scholarshipAmount - (scholarshipAmount / 100) * 100; // Get the remainder
        }

        // Handle tens and units
        if (scholarshipAmount > 0) {
            if (scholarshipAmount < 20) {
                words += units[scholarshipAmount] + ' ';
            } else {
                words += tens[scholarshipAmount / 10] + ' ';
                Integer remainingUnits = scholarshipAmount - (scholarshipAmount / 10) * 10; // Get the remainder
                if (remainingUnits > 0) {
                    words += units[remainingUnits] + ' ';
                }
            }
        }

        return words.trim();
    }
}