/**
 * @description       : This class includes methods for fetching application records based on specific criteria
 *                      and updating the status of multiple application records. The methods are designed 
 *                      to support dynamic queries and batch updates, ensuring efficient and flexible record management.
 * @author            : 
 * @last modified on  : 
 * @last modified by  : 
**/
public class APFS_RenewalApplications {
	/**
     * Fetches a list of Application__c records that meet specified criteria, including scholarship ID, 
     * internal application status, state, district, referral value, and pagination control.
     * 
     * This method constructs a dynamic SOQL query based on the input parameters and retrieves application records 
     * that are marked as renewal applications with a non-null parent renewal reference.
     * 
     * @param scholarshipId          The ID of the Scholarship__c record to filter applications by.
     * @param applicationInternalValue The internal status value used to filter applications.
     * @param state                  (Optional) The state value to filter by, based on the Contact's class 12 exam center.
     * @param district               (Optional) The district value to filter by, based on the Contact's class 12 exam center.
     * @param referralValue          (Optional) The referral value to filter by, based on whether the Contact was referred by APF or Partners.
     * @param limitSize              The maximum number of records to retrieve.
     * @param lastApplicationId      (Optional) The ID of the last fetched application to enable pagination by retrieving records with IDs greater than this value.
     * @return                       A list of Application__c records that match the specified criteria.
     * @throws APFS_CustomException  If an error occurs during record retrieval, with details of the exception.
     * 
     * This method dynamically constructs a SOQL query with conditions based on the provided parameters, and retrieves
     * the records sorted by ID in ascending order, limiting the result set to `limitSize` records. 
    */
    @AuraEnabled
    public static List<Application__c> fetchOfferApprovedRecords(Id scholarshipId,String applicationInternalValue,String state, String district,String referralValue, Integer limitSize, Id lastApplicationId) {
        List<Application__c> applications = new List<Application__c>();
 		try {
        String query = 'SELECT Id, Name, ' +
                   'Application_Internal_Status__c, Parent_Renewal_Application__c, Is_Renewal_Application__c, Contact__r.Name, Contact__r.Referred_By_APF_Or_Partners__c, ' +
                   'Contact__r.MobilePhone, Contact__r.Referral_Partner_Name__c, Assigned_To__c,Scholarship_Round__r.Scholarship_Edition__r.Total_Amount_Per_Installment__c,  ' +
                   'LastModifiedById, LastModifiedBy.Name ' + // Fetch Last Modified User
                   'FROM Application__c ' +
                   'WHERE Scholarship_Round__r.Scholarship_Edition__r.Scholarship__c = :scholarshipId ' +
                   'AND Application_Internal_Status__c = :applicationInternalValue ' +
                   'AND Parent_Renewal_Application__c != NULL ' + 
                   'AND Is_Renewal_Application__c = TRUE ' +
            	   'AND Id IN (SELECT Application__c FROM Admission__c WHERE Is_Active__c = true AND Is_Material_Change__c = TRUE)';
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
        applications = Database.query(query);
        }catch (Exception e) {
             APFS_DebugLogUtility.logError('Class','APFS_PrioritizeApplications','fetchOfferApprovedRecords',e.getMessage(),UserInfo.getUserId());
             throw new APFS_CustomException('Error fetching Application records: ' + e.getMessage());
        }
        
        return applications;
    }
       /**
         * @description This method retrieves a list of Application__c records based on various filtering criteria 
         *              provided as input parameters. It dynamically constructs a SOQL query to fetch application 
         *              records associated with a specific scholarship, application status, and other optional filters.
         *              
         * @param scholarshipId           - The ID of the Scholarship__c record to filter applications by.
         * @param applicationInternalValue - The internal status value used to filter applications.
         * @param state                    - (Optional) The state to filter applications by, based on the applicant's Class Twelve Exam Centre.
         * @param district                 - (Optional) The district to filter applications by, based on the applicant's Class Twelve Exam Centre.
         * @param referralValue            - (Optional) A referral value to filter applications based on the referred partner.
         * @param limitSize                - The maximum number of records to return.
         * @param lastApplicationId        - (Optional) The ID of the last application retrieved, to support pagination.
         * @param isMaterialChange         - A string indicating if only applications with material changes in related Admissions__c records 
         *                                   should be included. Accepted values are 'Yes' (true) and 'No' (false).
         * @return List<Application__c> - A list of Application__c records that match the specified criteria.
         * 
         * @throws APFS_CustomException - Custom exception thrown if an error occurs during query execution.
         * 
         * The constructed query includes:
         *   - Applications that belong to a specific Scholarship__c.
         *   - Applications matching the specified internal status.
         *   - Applications with a non-null Parent_Renewal_Application__c (i.e., renewal applications).
         *   - Applications that have related Admission__c records marked as active and, if specified, with or without material change.
         *   - Optional filters for state, district, and referral based on the provided values.
         *   - Optional pagination support by fetching records greater than the last application ID and limiting results by limitSize.
         *   
         * Any errors encountered during query execution are logged via APFS_DebugLogUtility and re-thrown as a custom exception.
       */
		@AuraEnabled
        public static List<Application__c> fetchDisbursalApprovalRecords(
            Id scholarshipId, 
            String applicationInternalValue, 
            String state, 
            String district, 
            String referralValue, 
            Integer limitSize, 
            Id lastApplicationId,
            String isMaterialChange
        ) {
            List<Application__c> applications = new List<Application__c>();
            try {
                // Check for null or empty parameters
                if (scholarshipId == null || String.isEmpty(applicationInternalValue) || limitSize == null) {
                    throw new APFS_CustomException('Required parameters missing: scholarshipId, applicationInternalValue, or limitSize.');
                }
        
                // Convert the isMaterialChange string to a Boolean safely
                Boolean isMaterialChangeBool = (isMaterialChange != null && isMaterialChange.equalsIgnoreCase('Yes'));
                System.debug('isMaterialChangeBool'+isMaterialChangeBool);
        
                String query = 'SELECT Id, Name, ' +
                               'Application_Internal_Status__c, Parent_Renewal_Application__c, Is_Renewal_Application__c, ' +
                               'Contact__r.Name, Contact__r.Referred_By_APF_Or_Partners__c, Contact__r.MobilePhone, ' +
                               'Contact__r.Referral_Partner_Name__c, Assigned_To__c, ' +
                               'Scholarship_Round__r.Scholarship_Edition__r.Total_Amount_Per_Installment__c, ' +
                               'LastModifiedById, LastModifiedBy.Name ' +
                               'FROM Application__c ' +
                               'WHERE Scholarship_Round__r.Scholarship_Edition__r.Scholarship__c = :scholarshipId ' +
                               'AND Application_Internal_Status__c = :applicationInternalValue ' +
                               'AND Parent_Renewal_Application__c != NULL ' + 
                               'AND Is_Renewal_Application__c = TRUE ' +
                               'AND Id IN (SELECT Application__c FROM Admission__c WHERE Is_Active__c = true AND Is_Material_Change__c = :isMaterialChangeBool)';
        
                // Add optional filters only if the values are non-null and non-empty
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
                    query += ' AND Id > :lastApplicationId';
                }
        
                query += ' ORDER BY Id ASC LIMIT :limitSize';
                
                // Execute the query and handle cases where no results are found
                applications = Database.query(query);
                if (applications == null) {
                    applications = new List<Application__c>(); // Initialize to avoid returning null
                }
        
            } catch (Exception e) {
                APFS_DebugLogUtility.logError('Class', 'APFS_PrioritizeApplications', 'fetchDisbursalApprovalRecords', e.getMessage(), UserInfo.getUserId());
                throw new APFS_CustomException('Error fetching Application records: ' + e.getMessage());
            }
        
            return applications;
        }

    /**
         * Fetches a list of Application__c records with their latest active offer details, filtering by scholarship ID, 
         * application internal status, state, district, referral value, and pagination control.
         * 
         * This method constructs a dynamic SOQL query to retrieve application records that have an associated active offer 
         * in the Application_Offer_Relation__c junction object. Only the latest offer is retrieved for each application.
         * 
         * @param scholarshipId          The ID of the Scholarship__c record to filter applications by.
         * @param applicationInternalValue The internal status value used to filter applications.
         * @param state                  (Optional) The state value to filter by, based on the Contact's class 12 exam center.
         * @param district               (Optional) The district value to filter by, based on the Contact's class 12 exam center.
         * @param referralValue          (Optional) The referral value to filter by, based on whether the Contact was referred by APF or Partners.
         * @param limitSize              The maximum number of records to retrieve.
         * @param lastApplicationId      (Optional) The ID of the last fetched application to enable pagination by retrieving records with IDs greater than this value.
         * @return                       A list of Application__c records with their latest active offer details that match the specified criteria.
         * @throws APFS_CustomException  If an error occurs during record retrieval, with details of the exception.
         * 
         * This method builds a SOQL query dynamically based on the provided parameters, joins with the Application_Offer_Relation__c 
         * junction object, and retrieves the latest active offer for each application. Records are sorted by ID in ascending order 
         * and limited by `limitSize`.
         */
    
        @AuraEnabled
        public static List<Application__c> fetchApplicationWithLatestOffer(
            Id scholarshipId, 
            String applicationInternalValue, 
            String state, 
            String district, 
            String referralValue, 
            Integer limitSize, 
            Id lastApplicationId
        ) {
        
            List<Application__c> applications = new List<Application__c>();
            
            try {
                // Step 1: Fetch Applications with Junction Object Application_Offer_Relation__c
                String query = 'SELECT Id, Name, Contact__r.Name, Application_Internal_Status__c, ' +
                               'Scholarship_Round__c, LastModifiedBy.Name, ' +
                               'Contact__r.Referred_By_APF_Or_Partners__c, Contact__r.MobilePhone, ' +
                               'Contact__r.Referral_Partner_Name__c, Contact__r.Class_Twelve_Exam_Centre_District__c, ' +
                               '(SELECT Id, Offer__r.Name, Offer__r.Offer_Start_Date__c, Offer__r.Offer_End_Date__c, ' +
                               ' Offer__r.Scholarship_Amount_Per_Annum__c, Offer__r.Net_Course_Duration__c, ' +
                               ' Offer__r.Total_Scholarship_Amount__c ' +
                               ' FROM Application_Offer_Relations__r ' +
                               ' WHERE Offer__r.Is_Active__c = true ' +
                               ' ORDER BY Offer__r.CreatedDate DESC LIMIT 1) ' +  // Fetch the latest active offer
                               ' FROM Application__c ' +
                               ' WHERE Id IN (SELECT Application__c FROM Application_Offer_Relation__c) ' +  // Join on junction object
                               ' AND Scholarship_Round__r.Scholarship_Edition__r.Scholarship__c = :scholarshipId ' +
							   'AND Application_Internal_Status__c = :applicationInternalValue ' +
                               'AND Parent_Renewal_Application__c != NULL ' + 
                               'AND Is_Renewal_Application__c = TRUE';                
                // Step 2: Add optional filters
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
        
                // Step 3: Execute the constructed query
                System.debug('Constructed SOQL Query: ' + query);
                applications = Database.query(query);
        
            } catch (Exception e) {
                // Log and handle the exception
                APFS_DebugLogUtility.logError('Class', 'APFS_OfferApplications', 'fetchApplicationWithLatestOffer', e.getMessage(), UserInfo.getUserId());
                throw new APFS_CustomException('Error fetching Application records: ' + e.getMessage());
            }
        
            return applications;
        }
    /**
         * Fetches a list of Application__c records with basic verification details of active offers, filtered by scholarship ID, 
         * application internal status, state, district, referral value, and pagination control.
         * 
         * This method constructs a dynamic SOQL query to retrieve application records that have an associated active offer 
         * in the Application_Offer_Relation__c junction object, focusing on essential offer details.
         * 
         * @param scholarshipId          The ID of the Scholarship__c record to filter applications by.
         * @param applicationInternalValue The internal status value used to filter applications.
         * @param state                  (Optional) The state value to filter by, based on the Contact's class 12 exam center.
         * @param district               (Optional) The district value to filter by, based on the Contact's class 12 exam center.
         * @param referralValue          (Optional) The referral value to filter by, based on whether the Contact was referred by APF or Partners.
         * @param limitSize              The maximum number of records to retrieve.
         * @param lastApplicationId      (Optional) The ID of the last fetched application to enable pagination by retrieving records with IDs greater than this value.
         * @return                       A list of Application__c records with essential verification details of active offers that match the specified criteria.
         * @throws APFS_CustomException  If an error occurs during record retrieval, with details of the exception.
         * 
         * This method dynamically constructs a SOQL query with conditions based on the provided parameters, joins with the 
         * Application_Offer_Relation__c junction object, and retrieves essential offer details for verification purposes. 
         * Records are sorted by ID in ascending order and limited by `limitSize`.
         */
        @AuraEnabled
    public static List<Application__c> fetchApplicationWithVerification(
        Id scholarshipId, 
        String applicationInternalValue, 
        String state, 
        String district, 
        String referralValue, 
        Integer limitSize, 
        Id lastApplicationId
    ) {
        List<Application__c> applications = new List<Application__c>();
    
        try {
            // Construct the SOQL query with the Application_Offer_Relation__r
            String query = 'SELECT Id, Name, Contact__r.Name, Application_Internal_Status__c, ' +
                           'Scholarship_Round__c, LastModifiedBy.Name, ' +
                           'Contact__r.Referred_By_APF_Or_Partners__c, Contact__r.MobilePhone, ' +
                           'Contact__r.Referral_Partner_Name__c, Contact__r.Class_Twelve_Exam_Centre_District__c, ' +
                           '(SELECT Id, Offer__r.Name ' +  // Fetch offer details through the junction object
                           ' FROM Application_Offer_Relations__r ' +
                           ' WHERE Offer__r.Is_Active__c = true ' +
                           ' ORDER BY Offer__r.CreatedDate DESC LIMIT 1) ' +
                           ' FROM Application__c ' +
                           ' WHERE Id IN (SELECT Application__c FROM Application_Offer_Relation__c) ' +  // Filter using junction object
                           ' AND Scholarship_Round__r.Scholarship_Edition__r.Scholarship__c = :scholarshipId ' +
            			   'AND Application_Internal_Status__c = :applicationInternalValue ' +
                           'AND Parent_Renewal_Application__c != NULL ' + 
                           'AND Is_Renewal_Application__c = TRUE';
    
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
    
            // Add ordering and limit
            query += ' ORDER BY Id ASC LIMIT :limitSize';
    
            System.debug('Constructed SOQL Query: ' + query);
            
            // Execute the query and assign results to applications list
            applications = Database.query(query);
            
        } catch (Exception e) {
            // Log and throw a custom exception in case of error
            APFS_DebugLogUtility.logError('Class', 'APFS_OfferApplications', 'fetchApplicationWithVerification', e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('Error fetching Application records: ' + e.getMessage());
        }
    
        return applications;
    }
        /**
     * @description Fetches active scholarship details including editions and rounds.
     * @return List<Map<String, Object>> A list of active scholarships with their details.
     * @throws APFS_CustomException If an error occurs during query execution.
     */
    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getActiveScholarshipDetails(String scholarshipName, String editionName, String roundName) {
        List<Map<String, Object>> scholarshipDetails = new List<Map<String, Object>>();
    
         try {
             
                 List<Scholarship__c> scholarships = [
            SELECT Id, Name, Scholarship_Name__c, Is_Active__c,
                (SELECT Id, Name, Is_Active_Edition__c,
                    (SELECT Id, Name, Is_Active_Round__c FROM Scholarship_Rounds__r WHERE Name = :roundName)
                FROM Scholarship_Editions__r WHERE Name = :editionName)
            FROM Scholarship__c 
            WHERE Scholarship_Name__c = :scholarshipName AND Is_Active__c = true
        ]; 
        // Query to fetch active scholarships with their active editions and rounds
      /* List<Scholarship__c> scholarships = [
            SELECT Id, Name, Scholarship_Name__c, Is_Active__c,
                (SELECT Id, Name, Is_Active_Edition__c,
                    (SELECT Id, Name, Is_Active_Round__c FROM Scholarship_Rounds__r WHERE Is_Active_Round__c = true)
                FROM Scholarship_Editions__r WHERE Is_Active_Edition__c = true)
            FROM Scholarship__c 
            WHERE Scholarship_Name__c = :scholarshipName AND Is_Active__c = true
        ]; */

        for (Scholarship__c scholarship : scholarships) {
            for (Scholarship_Edition__c edition : scholarship.Scholarship_Editions__r) {
                for (Scholarship_Round__c round : edition.Scholarship_Rounds__r) {
                    Map<String, Object> details = new Map<String, Object>();
                    details.put('scholarshipId', scholarship.Id);  // Add scholarship ID
                    details.put('scholarshipName', scholarship.Scholarship_Name__c);
                    details.put('scholarshipIsActive', scholarship.Is_Active__c);
                    details.put('editionId', edition.Id);  // Add edition ID
                    details.put('editionName', edition.Name);
                    details.put('editionIsActive', edition.Is_Active_Edition__c);
                    details.put('roundId', round.Id);  // Add round ID
                    details.put('roundName', round.Name);
                    details.put('roundIsActive', round.Is_Active_Round__c);
                    scholarshipDetails.add(details);
                }
            }
        }
        } catch (Exception e) {
            APFS_DebugLogUtility.logError('Class', 'APFS_PrioritizeApplications', 'getActiveScholarshipDetails', e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('Error fetching scholarship details: ' + e.getMessage());
        }
        
        return scholarshipDetails;
    }
    
         @AuraEnabled
    public static List<Application__c> fetchVerificationRecords(Id scholarshipId,String applicationInternalValue,String state, String district,String referralValue, Integer limitSize, Id lastApplicationId) {
			System.debug('scholarshipId'+scholarshipId);
         List<Application__c> applications = new List<Application__c>();
 		try {
        String query = 'SELECT Id, Name, ' +
                   'Application_Internal_Status__c, Contact__r.Name, Contact__r.Referred_By_APF_Or_Partners__c, ' +
                   'Contact__r.MobilePhone, Contact__r.Referral_Partner_Name__c, Assigned_To__c,Scholarship_Round__r.Scholarship_Edition__r.Total_Amount_Per_Installment__c, ' +
                   'LastModifiedById, LastModifiedBy.Name ' + // Fetch Last Modified User
                   'FROM Application__c ' +
                   'WHERE Scholarship_Round__r.Scholarship_Edition__r.Scholarship__c = :scholarshipId ' +
                   'AND Application_Internal_Status__c = :applicationInternalValue  AND Parent_Renewal_Application__c != Null AND Is_Renewal_Application__c = TRUE';    
        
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
        // Add LIMIT clause
         query += ' ORDER BY Id ASC LIMIT :limitSize';
		 applications = Database.query(query);
        } catch (Exception e) {
             APFS_DebugLogUtility.logError('Class','APFS_PrioritizeApplications','fetchVerificationRecords',e.getMessage(),UserInfo.getUserId());
            throw new APFS_CustomException('Error fetching Application records: ' + e.getMessage());
        }
        
        return applications;
    }
    
  /**
     * @description Updates the status of multiple Application__c records with the provided internal status.
     * @param recordIds A list of Application__c record IDs to be updated.
     * @param internalStatus The new status value to be applied to the records.
     * @param rejectedReason The reason for rejection (if applicable) only for Not Selected.
     * @param comment The comment to be added for the update only for Not Selected and the rejected reason is others.
     * @throws APFS_CustomException If no records are provided, no status value is given, or if an error occurs during the update process.
     */
    @AuraEnabled
    public static void updateApplicationStatus(List<Id> recordIds, String internalStatus, String rejectedReason, String comment) {
        
        // Validate input parameters
        if (recordIds == null || recordIds.isEmpty()) {
            throw new APFS_CustomException('No records to update.');
        }
        if (String.isEmpty(internalStatus)) {
            throw new APFS_CustomException('No Status value provided.');
        }
		System.debug('recordIds: ' + recordIds);
        System.debug('internalStatus: ' + internalStatus);
        System.debug('rejectedReason: ' + rejectedReason);
        System.debug('comment: ' + comment);
        // Query the records that need to be updated
        List<Application__c> applicationsToUpdate = [SELECT Id,Application_Internal_Status__c,Application_External_Status__c  FROM Application__c WHERE Id IN :recordIds];
        if (applicationsToUpdate.isEmpty()) {
            throw new APFS_CustomException('No records found for the provided IDs.');
        }
        
        for (Application__c app : applicationsToUpdate) {
             app.Application_Internal_Status__c = internalStatus;
             if ('Not Selected'.equalsIgnoreCase(internalStatus)) {
                app.Application_External_Status__c = internalStatus; 
             }
        }
        Database.SaveResult[] results = Database.update(applicationsToUpdate, false);
        
        List<Application__c> successfullyUpdatedApplications = new List<Application__c>();
        for (Integer i = 0; i < results.size(); i++) {
            Database.SaveResult result = results[i];
            Application__c app = applicationsToUpdate[i];
            
            // Check if the update was successful
            if (result.isSuccess()) {
                // Check if the status is 'Not Selected'
                if ('Not Selected'.equalsIgnoreCase(internalStatus)) {
                    successfullyUpdatedApplications.add(app);
                }
            } else {
                // Handle any errors, but do not prevent comment creation for valid updates
                String errorMessage = 'Error updating record with ID ' + result.getId() + ': ' + result.getErrors()[0].getMessage();
                APFS_DebugLogUtility.logError('Class','APFS_PrioritizeApplications','updateApplicationStatus-successfullyUpdatedApplications','errorMessage',UserInfo.getUserId());
                throw new APFS_CustomException(errorMessage);
            }
    	}
        List<Application_Status_Comment__c> applicationStatusCommentToInsert = new List<Application_Status_Comment__c>();
         // Create comment records for successfully updated applications to 'Not Selected'
        for (Application__c app : successfullyUpdatedApplications) {
            Application_Status_Comment__c statusCommentRecord = new Application_Status_Comment__c(); 
            statusCommentRecord.Application__c = app.Id; 
            statusCommentRecord.Application_Internal_Status__c = internalStatus;
            statusCommentRecord.Comment__c = comment; // Comment provided from LWC
            statusCommentRecord.Comment_Date__c = DateTime.now();
            statusCommentRecord.Rejected_Reason__c = rejectedReason;
            applicationStatusCommentToInsert.add(statusCommentRecord);
        }
        if (!applicationStatusCommentToInsert.isEmpty()) {
        Database.SaveResult[] commentResults = Database.insert(applicationStatusCommentToInsert, false);
        for (Database.SaveResult commentResult : commentResults) {
            if (!commentResult.isSuccess()) {
                String errorMessage = 'Error inserting comment for record ID ' + commentResult.getId() + ': ' + commentResult.getErrors()[0].getMessage();
                APFS_DebugLogUtility.logError('Class','APFS_PrioritizeApplications','updateApplicationStatus-applicationStatusCommentToInsert','errorMessage',UserInfo.getUserId());
                throw new APFS_CustomException(errorMessage);
            }
        }
    }
    }
    /**
     * @description Fetches a list of Application__c records based on the provided state and district parameters.
     *              The method constructs a dynamic SOQL query to filter records based on the state and district 
     *              values. It only retrieves records where the Application_Internal_Status__c is 'Submitted'.
     * @param state The state value used for filtering the records (optional).
     * @param district The district value used for filtering the records (optional).
     * @return List<Application__c> A list of Application__c records that match the specified criteria.
     * @throws APFS_CustomException If an error occurs during query construction or execution.
     */
    @AuraEnabled
    public static List<Application__c> fetchPrioritizeRecords(Id scholarshipId,String applicationInternalValue,String state, String district,String referralValue, Integer limitSize, Id lastApplicationId) {

        List<Application__c> applications = new List<Application__c>();
 		try {
 		String query = 'SELECT Id, Name, ' +
                   'Application_Internal_Status__c, Contact__r.Name, Contact__r.Referred_By_APF_Or_Partners__c, ' +
                   'Contact__r.MobilePhone, Contact__r.Referral_Partner_Name__c, Assigned_To__c, ' +
                   'LastModifiedById, LastModifiedBy.Name ' + // Fetch Last Modified User
                   'FROM Application__c ' +
                   'WHERE Scholarship_Round__r.Scholarship_Edition__r.Scholarship__c = :scholarshipId ' +
                   'AND Application_Internal_Status__c = :applicationInternalValue AND Parent_Renewal_Application__c != Null AND Is_Renewal_Application__c = TRUE';
        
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
        // Add LIMIT clause
		  query += ' ORDER BY Id ASC LIMIT :limitSize';
          applications = Database.query(query);
        }catch (Exception e) {
             APFS_DebugLogUtility.logError('Class','APFS_PrioritizeApplications','fetchPrioritizeRecords',e.getMessage(),UserInfo.getUserId());
             throw new APFS_CustomException('Error fetching Application records: ' + e.getMessage());
        }
        
        return applications;
    }
    
}