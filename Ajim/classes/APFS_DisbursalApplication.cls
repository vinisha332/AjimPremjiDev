public without sharing class APFS_DisbursalApplication {
    /**
     * Fetches the first record of Disbursment Data.
     * @return Disbursment_Data__mdt - The fetched record containing debit account number and receiver account type.
     */
   @AuraEnabled(cacheable=true)
	public static Disbursment_Data__mdt fetchDisbursementMdt() {
    Disbursment_Data__mdt disbursementData;

    try {
        // Fetch only one record
        disbursementData = [SELECT Debit_Account_Number__c, Receiver_Account_Type__c FROM Disbursment_Data__mdt LIMIT 1];
    } catch (Exception e) { APFS_DebugLogUtility.logError('Class', 'APFS_DisbursalApplication', 'fetchDisbursementMdt', e.getMessage(), UserInfo.getUserId());
        throw new APFS_CustomException('Error fetching Disbursement Data: ' + e.getMessage());
    }

    return disbursementData;
	}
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
    public static List<ApplicationWrapper> fetchAmountPayable(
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
    
            for (Application__c app : applications) {
                applicationIds.add(app.Id);
                contactIds.add(app.Contact__c); // Collect contact IDs
            }
            
           List<Application_Offer_Relation__c> relations = [
            SELECT Id, Offer__c, Application__c, Offer__r.Name,Offer__r.Scholarship_Amount_Per_Installment__c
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
                    SELECT Id, Transaction_Successful__c, Offer__c 
                    FROM Disbursement__c 
                    WHERE Offer__c IN :offerIds
                    AND Application__c IN :applicationRelatedIds
                    AND Transaction_Successful__c = false
                ];
            
                // Map disbursements to their corresponding offers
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
                    applicationOffersMap.put(relation.Application__c,relation);
               
            }

            // Wrapping the Application and Bank Details in the ApplicationWrapper
            for (Application__c app : applications) {
                if (!applicationOffersMap.containsKey(app.Id)) {
                    system.debug('Skiped app '+app.Name);
                    continue; // Skip this application if no offers are found
                }
                
                ApplicationWrapper wrapper = new ApplicationWrapper();
                wrapper.application = app;

                // Attach bank details if available
                if (bankDetailsMap.containsKey(app.Contact__c)) {
                    Bank_Detail__c bankDetail = bankDetailsMap.get(app.Contact__c);
                    wrapper.bankDetail = new BankDetailWrapper(bankDetailsMap.get(app.Contact__c));
                    wrapper.bankDetail.isModified = (bankDetail.Histories != null && bankDetail.Histories.size() > 0);
                    // Initialize modified fields list
                    //List<String> modifiedFields = new List<String>();
                    
                    // Check the history records for individual fields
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
                    
                }else {
                    // If no bank details are found, set isModified to false
                   wrapper.bankDetail = new BankDetailWrapper();
                }

                 // Adding Offers to the wrapper
                if (applicationOffersMap.containsKey(app.Id)) {
                    Application_Offer_Relation__c relation = applicationOffersMap.get(app.Id);
                    OfferWrapper offerWrapper = new OfferWrapper();
                    offerWrapper.id = relation.Offer__c;
                    offerWrapper.name = relation.Offer__r.Name; // Ensure Offer__r is included in the query
            
                    // Add the OfferWrapper to the wrapper's offers list
                    wrapper.offers.add(offerWrapper);
                    // Add disbursements related to this offer
                        if (offerDisbursementsMap.containsKey(relation.Offer__c)) {
                            wrapper.disbursements.addAll(offerDisbursementsMap.get(relation.Offer__c));
                        }
                }
                wrapperList.add(wrapper);
            }

        } catch (Exception e) {
            APFS_DebugLogUtility.logError('Class', 'APFS_DisbursalApplication', 'fetchAmountPayableStatement', e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('Error fetching Application records: ' + e.getMessage());
        }
        
        return wrapperList;
    }
    
    @AuraEnabled
public static List<ApplicationWrapper> fetchAmountPayableStatement(
    Id scholarshipId, 
    String applicationInternalValue, 
    String state, 
    String district, 
    String referralValue, 
    Integer limitSize, 
    Id lastApplicationId, 
    String disbursementStatus
) {
    List<ApplicationWrapper> wrapperList = new List<ApplicationWrapper>();
    try {
        String query = 'SELECT Id, Name, Contact__r.Name, Application_Internal_Status__c, Is_Send_To_Disbursal__c, ' +
                       'Scholarship_Round__c, LastModifiedBy.Name, ' +
                       'Contact__r.Referred_By_APF_Or_Partners__c, Contact__r.MobilePhone, ' +
                       'Contact__r.Referral_Partner_Name__c, Contact__r.Class_Twelve_Exam_Centre_District__c ' + 
                       ' FROM Application__c ' +
                       ' WHERE Scholarship_Round__r.Scholarship_Edition__r.Scholarship__c = :scholarshipId ' +
                       ' AND Application_Internal_Status__c = :applicationInternalValue '+
                       ' AND Is_Send_To_Disbursal__c = false';

        if (String.isNotEmpty(state) && !state.equalsIgnoreCase('None')) { query += ' AND Contact__r.Class_Twelve_Exam_Centre_State__c = :state';
        }
        if (String.isNotEmpty(district) && !district.equalsIgnoreCase('None')) { query += ' AND Contact__r.Class_Twelve_Exam_Centre_District__c = :district';
        }
        if (String.isNotEmpty(referralValue) && !referralValue.equalsIgnoreCase('All')) {  query += ' AND Contact__r.Referred_By_APF_Or_Partners__c = :referralValue';
        }
        if (lastApplicationId != null) { query += ' AND Id > :lastApplicationId ';
        }
        query += ' ORDER BY Id ASC LIMIT :limitSize';
        
        List<Application__c> applications = Database.query(query);
        Set<Id> applicationIds = new Set<Id>();
        Set<Id> contactIds = new Set<Id>();
        for (Application__c app : applications) {
            applicationIds.add(app.Id);
            contactIds.add(app.Contact__c);
        }
        
        List<Application_Offer_Relation__c> relations = [
            SELECT Id, Offer__c, Application__c, Offer__r.Name, Offer__r.Scholarship_Amount_Per_Installment__c
            FROM Application_Offer_Relation__c 
            WHERE Application__c IN :applicationIds AND Is_Active_Offer__c = true
        ];
        
        Map<Id, List<Disbursement__c>> offerDisbursementsMap = new Map<Id, List<Disbursement__c>>();
        Set<Id> offerIds = new Set<Id>();
        for (Application_Offer_Relation__c relation : relations) {
            offerIds.add(relation.Offer__c);
        }
        
        if (!offerIds.isEmpty()) {
            List<Disbursement__c> disbursements = [
                SELECT Id, Transaction_Successful__c, Offer__c 
                FROM Disbursement__c 
                WHERE Offer__c IN :offerIds AND Transaction_Successful__c = false
            ];
            for (Disbursement__c disbursement : disbursements) { if (!offerDisbursementsMap.containsKey(disbursement.Offer__c)) {
                    offerDisbursementsMap.put(disbursement.Offer__c, new List<Disbursement__c>());
                }
                offerDisbursementsMap.get(disbursement.Offer__c).add(disbursement);
            }
        }
        
        Map<Id, Bank_Detail__c> bankDetailsMap = new Map<Id, Bank_Detail__c>();
        if (!contactIds.isEmpty()) {
            List<Bank_Detail__c> bankDetails = [
                SELECT Id, Name, Bank_Ifsc_Code__c, Bank_Account_Type__c, Other_Bank_Account_Type__c, 
                       Encrypted_Bank_Account_Number__c, Branch_Name__c, Contact__c 
                FROM Bank_Detail__c WHERE Contact__c IN :contactIds
            ];
            for (Bank_Detail__c bankDetail : bankDetails) {
                bankDetailsMap.put(bankDetail.Contact__c, bankDetail);
            }
        }
        
        Map<Id, Application_Offer_Relation__c> applicationOffersMap = new Map<Id, Application_Offer_Relation__c>();
        for (Application_Offer_Relation__c relation : relations) {
            applicationOffersMap.put(relation.Application__c, relation);
        }

        
        for (Application__c app : applications) {
            if (!applicationOffersMap.containsKey(app.Id)) {
                continue;
            }
            Application_Offer_Relation__c relation = applicationOffersMap.get(app.Id);
            Boolean hasDisbursement = offerDisbursementsMap.containsKey(relation.Offer__c);
            
            if (disbursementStatus.equalsIgnoreCase('True') && hasDisbursement) {
                continue; // Skip records that have disbursement
            }
            if (disbursementStatus.equalsIgnoreCase('False') && !hasDisbursement) {
                continue; // Skip records that don't have disbursement
            }
            
            ApplicationWrapper wrapper = new ApplicationWrapper();
            wrapper.application = app;
            if (bankDetailsMap.containsKey(app.Contact__c)) {
                wrapper.bankDetail = new BankDetailWrapper(bankDetailsMap.get(app.Contact__c));
                wrapper.bankDetail.isModified = (bankDetailsMap.get(app.Contact__c).Histories != null && bankDetailsMap.get(app.Contact__c).Histories.size() > 0);
            } else {
                wrapper.bankDetail.isModified = false;
            }
            OfferWrapper offerWrapper = new OfferWrapper();
            offerWrapper.id = relation.Offer__c;
            offerWrapper.name = relation.Offer__r.Name;
            offerWrapper.scholarshipAmountPerInstallment = relation.Offer__r.Scholarship_Amount_Per_Installment__c;
            wrapper.offers.add(offerWrapper);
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
        @AuraEnabled 
        public Decimal scholarshipAmountPerInstallment { get; set; }  
    
        // Default constructor
        public OfferWrapper() {}
    
        // Constructor accepting an Offer__c object
        public OfferWrapper(Offer__c offer) {
            this.id = offer.Id;
            this.name = offer.Name;
            this.scholarshipAmountPerInstallment=offer.Scholarship_Amount_Per_Installment__c;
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
    
	@AuraEnabled(cacheable=true)
    public static Disbursement__c getOfferApplicationAdmissionDetails(Id applicationId, Id offerId) {
        Disbursement__c disbursement;

        try{
        disbursement =[SELECT Id, Application__c, Offer__c, Activation_Date__c, Debit_Account_Number__c, Payment_Amount__c, Payment_Method_Name__c, Receiver_Account_Type__c, Transaction_Id__c, Transaction_Successful__c 
            FROM Disbursement__c   
            WHERE Application__c = :applicationId 
            AND Offer__c = :offerId ORDER BY CreatedDate DESC LIMIT 1];} 
        catch (Exception e){  APFS_DebugLogUtility.logError('Class', 'APFS_DisbursalApplication', 'getOfferApplicationAdmissionDetails', e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('Error fetching disbursement: ' + e.getMessage());
        }
            return disbursement;
        }
    /*
     ********************************************************************************************************
        @Method Name    : updateDownloadedApplicationFlag
        @description    : This method is responsible for initiating the batch process that updates the 
                          `Is_Send_To_Disbursal__c` flag for a given list of `Application__c` record IDs.
                          It accepts a list of application IDs, which are typically provided by an LWC 
                          component, and runs the `APFS_ApplicationDownloadedFlagController` batch class 
                          to handle bulk updates for these records asynchronously.
    
                          The method ensures that the input list of application IDs is not null or empty 
                          before executing the batch. If valid, it creates an instance of the batch class 
                          and executes it with a batch size of 1 (for finer control over processing if needed).
                          
                          This method is `@AuraEnabled`, making it accessible from Lightning components,
                          enabling seamless interaction between the LWC front-end and the 
                          Salesforce backend for batch processing.
                          
                          The return of the method is Success/Failed depending on whether the batch 
                          process is successfully initiated.
    
        @param          : applicationIds <List<Id>> - The list of `Application__c` record IDs that need 
                          their `Is_Send_To_Disbursal__c` field updated.
                          
        @return         : void - The method does not explicitly return a success or failure message, 
                          but the batch processing will continue asynchronously.
                          
        @author         : Mandeep
        @last modified  : 30-10-2024
     ************************************************************************************************************
    */

    @AuraEnabled
    public static void updateDownloadedApplicationFlag(List<Id> applicationIds) {
        if (applicationIds != null && !applicationIds.isEmpty()) {
            APFS_ApplicationDownloadedFlagController updateBatch = new APFS_ApplicationDownloadedFlagController(applicationIds);
            Database.executeBatch(updateBatch,1);
        }
    }
}