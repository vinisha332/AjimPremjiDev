/*
    *********************************************************
    * Apex Class Name    : APFS_DisbursalPaymentDetails
    * Created Date       : Oct 17, 2024
    * @description       : This is class is used for retriving all the specific data related to Application(Bank Detail,Disbursal Details, Offer Details....
    * @author            : Mandeep 
    Modification Log:
    Ver   Date         Author              Modification
    1.0   17-10-2024   Mandeep             Initial Version
    *********************************************************
    */
    public without sharing class APFS_DisbursalPaymentDetails {
        
	 /**
     * Fetches a list of applications along with their offers and bank details based on the specified criteria.
     * @param scholarshipId - The ID of the scholarship to filter applications.
     * @param applicationInternalValue - The internal status of the application.
     * @param state - The state for filtering applications.
     * @param district - The district for filtering applications.
     * @param referralValue - The referral partner for filtering applications.
     * @param limitSize - The maximum number of records to return.
     * @param lastApplicationId - The ID for pagination to fetch records after this ID.
     * @return List<ApplicationWrapper> - A list of wrapped application data.
     */
    @AuraEnabled
    public static List<ApplicationWrapper> fetchApplicationWithVerification(
        Id scholarshipId, 
        String applicationInternalValue, 
        String state, 
        String district, 
        String referralValue, 
        Integer limitSize, Id lastApplicationId
    ) {

        List<ApplicationWrapper> wrapperList = new List<ApplicationWrapper>();
        
        try {
            // Step 1: Fetch Applications
            String query = 'SELECT Id, Name, Contact__c, Contact__r.Name, Application_Internal_Status__c ' +
                                  'FROM Application__c ' +
                                  'WHERE Scholarship_Round__r.Scholarship_Edition__r.Scholarship__c = :scholarshipId ' +
                                  'AND Application_Internal_Status__c = :applicationInternalValue ';
            // Add filters for Contact fields if provided
            if (String.isNotEmpty(state) && !state.equalsIgnoreCase('None')) {
                query += ' AND Contact__r.Class_Twelve_Exam_Centre_State__c = :state';
            }
            
            if (String.isNotEmpty(district) && !district.equalsIgnoreCase('None')) {
                query += ' AND Contact__r.Class_Twelve_Exam_Centre_District__c = :district';
            }
            
            if (String.isNotEmpty(referralValue) && !referralValue.equalsIgnoreCase('All')) {
                query += ' AND Contact__r.Referred_By_APF_Or_Partners__c = :referralValue';
            }
            if (lastApplicationId != null) {
                query += ' AND Id > :lastApplicationId ';
            }
            query += ' ORDER BY Id ASC LIMIT :limitSize';

            System.debug('Constructed SOQL Query: ' + query);

            List<Application__c> applications = Database.query(query);
            
             // Step 2: Fetch related Offers through Application_Offer_Relation
            Set<Id> applicationIds = new Set<Id>();
            Set<Id> contactIds = new Set<Id>(); // To collect unique contact IDs
    		system.debug('applications'+applications);
            for (Application__c app : applications) {
                applicationIds.add(app.Id);
                contactIds.add(app.Contact__c); // Collect contact IDs
            }
            
           List<Application_Offer_Relation__c> relations = [
            SELECT Id, Offer__c, Application__c, Offer__r.Name
            FROM Application_Offer_Relation__c 
            WHERE Application__c IN :applicationIds AND Is_Active_Offer__c = true
             ];
            // Step 3: Create a map to hold offers and disbursements
            Map<Id, List<Disbursement__c>> offerDisbursementsMap = new Map<Id, List<Disbursement__c>>();
            Set<Id> offerIds = new Set<Id>();
            Set<Id> applicationRelatedIds = new Set<Id>();
            
            // Collect offer IDs from the relations
            for (Application_Offer_Relation__c relation : relations) {
                offerIds.add(relation.Offer__c);
                applicationRelatedIds.add(relation.application__c);
            }
            
            // Fetch Disbursement records based on Offer IDs
            if (!offerIds.isEmpty()) {
                List<Disbursement__c> disbursements = [
                    SELECT Id, Transaction_Successful__c,Payment_Amount__c, Offer__c,Offer__r.Offer_Balance_Amount__c
                    FROM Disbursement__c 
                    WHERE Offer__c IN :offerIds
                    AND Application__c IN :applicationRelatedIds
                    AND Transaction_Successful__c=true
                ];
            
                // Map disbursements to their corresponding offers
                system.debug('disbursements:'+disbursements);
                for (Disbursement__c disbursement : disbursements) {
                    if (!offerDisbursementsMap.containsKey(disbursement.Offer__c)) {
                        offerDisbursementsMap.put(disbursement.Offer__c, new List<Disbursement__c>());
                    }
                    offerDisbursementsMap.get(disbursement.Offer__c).add(disbursement);
                }
            }
            // Step 4: Fetch Bank Details and Histories
            Map<Id, Bank_Detail__c> bankDetailsMap = new Map<Id, Bank_Detail__c>();
            if (!contactIds.isEmpty()) {
                List<Bank_Detail__c> bankDetails = [
                    SELECT Id, Name, Bank_Ifsc_Code__c, Bank_Account_Type__c, Other_Bank_Account_Type__c, 
                           Encrypted_Bank_Account_Number__c, Branch_Name__c, Contact__c , (SELECT Id, Field FROM Histories WHERE Field != 'created')
                    FROM Bank_Detail__c WHERE Contact__c IN :contactIds
                ];

                for (Bank_Detail__c bankDetail : bankDetails) {
                    bankDetailsMap.put(bankDetail.Contact__c, bankDetail);
                }
            }
            // Step 5: Build the ApplicationWrapper
            Map<Id, Application_Offer_Relation__c> applicationOffersMap = new Map<Id, Application_Offer_Relation__c>();

            for (Application_Offer_Relation__c relation : relations) {
                    applicationOffersMap.put(relation.Application__c, relation);
               
            }

            // Wrapping the Application and Bank Details in the ApplicationWrapper
            for (Application__c app : applications) {
                Application_Offer_Relation__c relation = applicationOffersMap.get(app.Id);
                
                if (relation == null || !offerDisbursementsMap.containsKey(relation.Offer__c)) {
                    continue; // Skip this application if no disbursements are found
                }
                
                ApplicationWrapper wrapper = new ApplicationWrapper();
                wrapper.application = app;

                // Attach bank details if available
                if (bankDetailsMap.containsKey(app.Contact__c)) {
                    Bank_Detail__c bankDetail = bankDetailsMap.get(app.Contact__c);
                    wrapper.bankDetail = new BankDetailWrapper(bankDetailsMap.get(app.Contact__c));
                    wrapper.bankDetail.isModified = (bankDetail.Histories != null && bankDetail.Histories.size() > 0);
                    
                   if (bankDetail.Histories != null && !bankDetail.Histories.isEmpty()) {
                        for (Bank_Detail__History history : bankDetail.Histories) {
                            if (history.Field == 'Branch_Name__c') {
                                wrapper.bankDetail.isBranchNameModified = true;
                            } else if (history.Field == 'Encrypted_Bank_Account_Number__c') {
                                wrapper.bankDetail.isAccountNumberModified = true;
                            } else if (history.Field == 'Bank_Ifsc_Code__c') {
                                wrapper.bankDetail.isIfscCodeModified = true;
                            } else if (history.Field == 'Name') {
                                wrapper.bankDetail.isBankNameModified = true;
                            }
                        }
                    }
                    
                } else {
                    wrapper.bankDetail = new BankDetailWrapper();
                }

                // Adding Offers and Disbursements to the wrapper
                OfferWrapper offerWrapper = new OfferWrapper();
                offerWrapper.id = relation.Offer__c;
                offerWrapper.name = relation.Offer__r.Name; // Ensure Offer__r is included in the query
                wrapper.offers.add(offerWrapper);

                // Add disbursements related to this offer
                wrapper.disbursements.addAll(offerDisbursementsMap.get(relation.Offer__c));

                wrapperList.add(wrapper);
            }

        } catch (Exception e) {
            APFS_DebugLogUtility.logError('Class', 'APFS_DisbursalApplication', 'fetchAmountPayableStatement', e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('Error fetching Application records: ' + e.getMessage());
        }
        
        return wrapperList;
    }
        
    // Wrapper Class for Application
    public class ApplicationWrapper {
        @AuraEnabled
        public Application__c application { get; set; }

        @AuraEnabled
        public List<OfferWrapper> offers { get; set; }

        @AuraEnabled
        public BankDetailWrapper bankDetail { get; set; }
        
        @AuraEnabled
    	public Date currentDate { get; set; }
        
        @AuraEnabled
        public List<Disbursement__c> disbursements { get; set; }

        // Constructor
        public ApplicationWrapper() {
            offers = new List<OfferWrapper>();
            disbursements = new List<Disbursement__c>();
            bankDetail = new BankDetailWrapper();
            currentDate = Date.today();
        }
    }

    // Wrapper Class for Offer
      public class OfferWrapper {
        @AuraEnabled 
        public Id id { get; set; }
        
        @AuraEnabled 
        public String name { get; set; }
    
        // Default constructor
        public OfferWrapper() {}
    
        // Constructor accepting an Offer__c object
        public OfferWrapper(Offer__c offer) {
            this.id = offer.Id;
            this.name = offer.Name;
        }
      }

    // Wrapper Class for Bank Detail
    public class BankDetailWrapper {
        @AuraEnabled public Id id { get; set; }
        @AuraEnabled public String name { get; set; }
        @AuraEnabled public String ifscCode { get; set; }
        @AuraEnabled public String accountType { get; set; }
        @AuraEnabled public String otherAccountType { get; set; }
        @AuraEnabled public String encryptedAccountNumber { get; set; }
        @AuraEnabled public String branchName { get; set; }
        @AuraEnabled public Boolean isModified  { get; set; } // Kiruba Sankar M / 15-10-2024
       // @AuraEnabled public List<String> modifiedFields { get; set; }
        
        @AuraEnabled public Boolean isBranchNameModified { get; set; }
        @AuraEnabled public Boolean isAccountNumberModified { get; set; }
        @AuraEnabled public Boolean isIfscCodeModified { get; set; }
        @AuraEnabled public Boolean isBankNameModified { get; set; }

        // Constructor
        public BankDetailWrapper(Bank_Detail__c bankDetail) {
            id = bankDetail.Id;
            name = bankDetail.Name;
            ifscCode = bankDetail.Bank_Ifsc_Code__c;
            accountType = bankDetail.Bank_Account_Type__c;
            otherAccountType = bankDetail.Other_Bank_Account_Type__c;
            encryptedAccountNumber = bankDetail.Encrypted_Bank_Account_Number__c;
            branchName = bankDetail.Branch_Name__c;
           // modifiedFields = new List<String>();
            isModified = false;
            isBranchNameModified = false;
            isAccountNumberModified = false;
            isIfscCodeModified = false;
            isBankNameModified = false;
        }

        // Empty constructor for initial wrapper instantiation
        public BankDetailWrapper() {
        }
    }
        /*
        *********************************************************
        @Method Name    : getApplicationRelatedAllData
        @author         : Mandeep
        @description    : method to is used to retreive all the data releted to Appln
        @param          :
        @return         : 
        ********************************************************
        */
        
         @AuraEnabled
        public static List<Disbursement__c> getApplicationRelatedAllData(String applicationId) {
            List<Disbursement__c> disbursalRecords = new List<Disbursement__c>();
            try {
                // SOQL query to retrieve the required data
                disbursalRecords = [SELECT Id, Application__c,Offer__c, Offer__r.Name,Offer__r.Offer_Balance_Amount__c, Payment_Method_Name__c, Payment_Amount__c, Activation_Date__c, Debit_Account_Number__c, Receiver_Account_Type__c, Application__r.Name, Transaction_Id__c,Transaction_Posting_Date__c,Transaction_Description__c,Transaction_Successful__c
                               		FROM Disbursement__c
                               		WHERE Application__c =:applicationId 
                               		ORDER BY CreatedDate DESC LIMIT 1];
            
                } catch (QueryException e) {
                    // Handle any issues with the SOQL query
                    APFS_DebugLogUtility.logError('Class', 'APFS_DisbursalPaymentDetails', 'getApplicationRelatedAllData', e.getMessage(), UserInfo.getUserId());
                    throw new APFS_CustomException('Query error: ' + e.getMessage());
                }
            system.debug('disbursalRecords'+disbursalRecords);
            return disbursalRecords;
        }
    /*
        *********************************************************
        @Method Name    : getBankDetailsHistory
        @author         : Mandeep
        @description    : method to is used to retreive the data releted to bank details which got modified/updated
        @param          : application Id from LWC compnent
        @return         : Bank Details with Old and new Value which got changed
        ********************************************************
    */
    @AuraEnabled(cacheable=true)
    public static List<Bank_Detail__c> getBankDetailsHistory(Id applicationId) {
        // Initialize an empty list to hold bank details
        List<Bank_Detail__c> bankDetails = new List<Bank_Detail__c>();

        try {
            // Check for null or empty applicationId
            if (applicationId == null) {
                throw new APFS_CustomException('Application ID cannot be null.');
            }

            // Query to get the ContactId associated with the provided ApplicationId
            Id contactId = [
                SELECT Id, Name,
                    (SELECT Id FROM Applications__r WHERE Id = :applicationId)
                FROM Contact
                WHERE Id IN (SELECT Contact__c FROM Application__c WHERE Id = :applicationId)
            ].Id;

            // Query to retrieve Bank_Detail__c records associated with the ContactId
            bankDetails = [
                SELECT Id,
                    (SELECT Id, Field, NewValue, OldValue, CreatedById, CreatedDate,CreatedBy.Name
                     FROM Histories WHERE Field != 'created')
                FROM Bank_Detail__c 
                WHERE Contact__c = :contactId
            ];
            return bankDetails;
        } catch (Exception e) {
            // Handle exceptions by logging the error and rethrowing it
            System.debug('Error retrieving bank details: ' + e.getMessage());
            APFS_DebugLogUtility.logError('Class', 'APFS_DisbursalPaymentDetails', 'getBankDetailsHistory', e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('An error occurred while retrieving bank details: ' + e.getMessage());
            
        }
    }
}