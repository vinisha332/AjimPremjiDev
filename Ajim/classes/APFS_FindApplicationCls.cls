/**
* @file          :APFS_FindApplicationCls
  @description   :Apex class that supports the Find Application feature by providing 
                  edition-year/round mapping, application search suggestions (full ID or suffix), 
                  and exact application record retrieval with permission-based access handling.
*
* @author        : [Vinisha Rose Mary]
* @version       : 1.0
* @date          : 18/11/2025
*/
public with sharing class APFS_FindApplicationCls {

    public class EditionYearRoundResult {
        @AuraEnabled public String scholarshipId;
        @AuraEnabled public Map<String, List<String>> yearToRounds;
        
        public EditionYearRoundResult() {
            this.yearToRounds = new Map<String, List<String>>();
        }
    }
    @AuraEnabled(cacheable=true)
    public static EditionYearRoundResult getEditionYearAndRounds1(String scholarshipName) {

    EditionYearRoundResult result = new EditionYearRoundResult();

    try {
        Scholarship__c s = [
            SELECT Id,
                (
                    SELECT Id, Year__c,
                        (
                            SELECT Id, Round_Number__c
                            FROM Scholarship_Rounds__r
                            WHERE Is_Active_Round__c = TRUE
                            ORDER BY Round_Number__c
                        )
                    FROM Scholarship_Editions__r
                    ORDER BY Year__c DESC
                )
            FROM Scholarship__c
            WHERE Scholarship_Name__c = :scholarshipName
            AND Is_Active__c = TRUE
            LIMIT 1
        ];

        //  Set active Scholarship Id
        result.scholarshipId = s.Id;

        // Build Year → Rounds map
        if (s.Scholarship_Editions__r != null) {
            for (Scholarship_Edition__c ed : s.Scholarship_Editions__r) {
                String yearKey = ed.Year__c != null ? String.valueOf(ed.Year__c) : '';

                if (!result.yearToRounds.containsKey(yearKey)) {
                    result.yearToRounds.put(yearKey, new List<String>());
                }

                if (ed.Scholarship_Rounds__r != null) {
                    for (Scholarship_Round__c rnd : ed.Scholarship_Rounds__r) {
                        result.yearToRounds.get(yearKey).add(
                            rnd.Round_Number__c != null ? String.valueOf(rnd.Round_Number__c) : ''
                        );
                    }
                }
            }
        }

    } catch (Exception e) {
        APFS_DebugLogUtility.logError(
            'Class', 'APFS_FindApplicationCls', 'getEditionYearAndRounds', e.getMessage(), UserInfo.getUserId()
        );
        throw new APFS_CustomException('Error fetching edition/round data: ' + e.getMessage());
    }

    return result;
}



    
    /* -----------------------------------------------------------
       1. Edition Year → Active Rounds 
       ----------------------------------------------------------- */
    @AuraEnabled(cacheable=true)
    public static Map<String, List<String>> getEditionYearAndRounds(String scholarshipName) {
        Map<String, List<String>> yearToRounds = new Map<String, List<String>>();
        
        try {
            List<Scholarship__c> scholarships = [
                SELECT Id,
                (
                    SELECT Id, Year__c,
                    (
                        SELECT Id, Round_Number__c
                        FROM Scholarship_Rounds__r
                        WHERE Is_Active_Round__c = TRUE
                        ORDER BY Round_Number__c
                    )
                    FROM Scholarship_Editions__r
                    ORDER BY Year__c DESC
                )
                FROM Scholarship__c
                WHERE Scholarship_Name__c = :scholarshipName
                AND Is_Active__c = TRUE
            ];
            
            for (Scholarship__c s : scholarships) {
                if (s.Scholarship_Editions__r == null) continue;
                
                for (Scholarship_Edition__c ed : s.Scholarship_Editions__r) {
                    String yearKey = ed.Year__c != null ? String.valueOf(ed.Year__c) : '';
                    
                    if (!yearToRounds.containsKey(yearKey)) {
                        yearToRounds.put(yearKey, new List<String>());
                    }
                    
                    if (ed.Scholarship_Rounds__r != null) {
                        for (Scholarship_Round__c rnd : ed.Scholarship_Rounds__r) {
                            yearToRounds.get(yearKey).add(
                                rnd.Round_Number__c != null ? String.valueOf(rnd.Round_Number__c) : ''
                            );
                        }
                    }
                }
            }
            
        } catch (Exception e) {
            APFS_DebugLogUtility.logError(
                'Class', 'APFS_FindApplicationCls', 'getEditionYearAndRounds', e.getMessage(), UserInfo.getUserId()
            );
            throw new APFS_CustomException('Error fetching edition/round data: ' + e.getMessage());
        }
        
        return yearToRounds;
    }



    /* -----------------------------------------------------------
       2. Autocomplete: last 4+ digits (suffix search)
       ----------------------------------------------------------- */
@AuraEnabled(cacheable=true)
public static List<Application__c> fetchApplicationSuggestions(
    String digits,
    Id scholarshipId,
    String editionYear,
    String roundNumber,
    Integer limitSize
) {
    try {
        if (String.isBlank(digits)) return new List<Application__c>();

        digits = digits.trim();

        if (limitSize == null || limitSize <= 0) limitSize = 10;

        Decimal roundNumDecimal = null;
        if (!String.isBlank(roundNumber)) {
            roundNumDecimal = Decimal.valueOf(roundNumber);
        }

       //1. Exact full Application ID match: APS-##########
        if (Pattern.matches('^APS-\\d{10}$', digits)) {
            return [
                SELECT Id, Name
                FROM Application__c
                WHERE Name = :digits
                LIMIT 1
            ];
        }

       //2. 4+ digit suffix match
        if (!Pattern.matches('^\\d{4,}$', digits)) {
            return new List<Application__c>();
        }

        String likeValue = '%' + digits;

        String query =
            'SELECT Id, Name FROM Application__c WHERE Name LIKE :likeValue ';

        if (scholarshipId != null) {
            query += 'AND Scholarship_Round__r.Scholarship_Edition__r.Scholarship__c = :scholarshipId ';
        }

        if (!String.isBlank(editionYear)) {
            query += 'AND Scholarship_Round__r.Scholarship_Edition__r.Year__c = :editionYear ';
        }

        if (roundNumDecimal != null) {
            query += 'AND Scholarship_Round__r.Round_Number__c = :roundNumDecimal ';
        }

        query += 'ORDER BY Name LIMIT :limitSize';

        return Database.query(query);
    }
    catch (Exception e) {
        throw new APFS_CustomException('Error fetching suggestions: ' + e.getMessage());
    }
}




    /* -----------------------------------------------------------
       3  FIXED — fetchVerificationRecords (exact match only)
           MUST use dynamic SOQL
       ----------------------------------------------------------- */
    @AuraEnabled
    public static List<Application__c> fetchVerificationRecords(
        Id scholarshipId,
        String applicationSearchInput,
        String contactName,
        String aadhaarNo,
        Integer limitSize,
        Id lastApplicationId,
        String editionYear,
        String roundNumber
    ) {
        try {
            if (limitSize == null || limitSize <= 0) limitSize = 10;

            String appInput = (String.isBlank(applicationSearchInput))
                ? null
                : applicationSearchInput.trim().toUpperCase();

            Decimal roundNumDecimal = null;
            if (!String.isBlank(roundNumber)) {
                roundNumDecimal = Decimal.valueOf(roundNumber);
            }

               String q ='SELECT Id, Name, Application_Internal_Status__c, Status__c, ' +
                   'L2_Processing_Stage__c, L3_Processing_Stage__c, L4_Processing_Stage__c, ' +
                   'Contact__r.Name, Contact__r.Aadhaar_Number__c, Contact__r.MobilePhone, ' +
                   'Contact__r.Referral_Partner_Name__c ' +
                   'FROM Application__c WHERE Scholarship_Round__r.Scholarship_Edition__r.Scholarship__c = :scholarshipId ';

            if (!String.isBlank(editionYear)) {
                q += 'AND Scholarship_Round__r.Scholarship_Edition__r.Year__c = :editionYear ';
            }

            if (roundNumDecimal != null) {
                q += 'AND Scholarship_Round__r.Round_Number__c = :roundNumDecimal ';
            }

            // exact match only
            if (appInput != null) {
                q += 'AND Name = :appInput ';
            }

            q += 'LIMIT :limitSize';

            return Database.query(q);
        }
        catch (Exception e) {
            APFS_DebugLogUtility.logError(
                'Class','APFS_FindApplicationCls','fetchVerificationRecords',
                e.getMessage(), UserInfo.getUserId()
            );
            throw new APFS_CustomException('Error fetching Application records: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static List<Application__c> fetchVerificationRecordsChangeStatus(
        Id scholarshipId,
        String applicationSearchInput,
        String contactName,
        String aadhaarNo,
        Integer limitSize,
        Id lastApplicationId,
        String editionYear,
        String roundNumber,
        String radioValue   
    ) {
        try {
            if (limitSize == null || limitSize <= 0) limitSize = 10;
            
            String appInput = (String.isBlank(applicationSearchInput))
                ? null
                : applicationSearchInput.trim().toUpperCase();
            
            Decimal roundNumDecimal = null;
            if (!String.isBlank(roundNumber)) {
                roundNumDecimal = Decimal.valueOf(roundNumber);
            }
            
            // Determine allowed internal statuses based on radio button
            List<String> allowedStatuses = new List<String>();
            if (radioValue == 'Yes') {
                allowedStatuses.addAll(new List<String>{
                    'Offer Letter Approved',
                        'Ready For Disbursal'
                        });
            } else {
                allowedStatuses.addAll(new List<String>{
                    'Offer Letter Approved',
                        'Ready For Disbursal',
                        'Submitted'
                        });
            }
            
            // Determine logged-in user profile & assigned district
            User u = [
                SELECT Profile.Name, Assigned_District__c
                FROM User
                WHERE Id = :UserInfo.getUserId()
                LIMIT 1
            ];
            
            List<String> assignedDistrictList = new List<String>();
            
            // Normalize and split district list safely
            if (String.isNotBlank(u.Assigned_District__c)) {
                for (String d : u.Assigned_District__c.split(';')) {
                    String normalized = d.trim().toLowerCase();
                    if (!String.isBlank(normalized)) {
                        assignedDistrictList.add(normalized);
                    }
                }
            }
            System.debug('assignedDistrictList' + assignedDistrictList);
            // Apply district filter only for SST L4 AND when there are districts
            Boolean applyDistrictFilter = 
                u.Profile.Name == 'SST L4 Profile' &&
                !assignedDistrictList.isEmpty();

            
            String q =
                'SELECT Id, Name, Application_Internal_Status__c, Status__c, ' +
                'L2_Processing_Stage__c, L3_Processing_Stage__c,L4_Processing_Stage__c, ' +
                'Contact__r.Name, Contact__r.Aadhaar_Number__c, Contact__r.MobilePhone, ' +
                'Contact__r.Referral_Partner_Name__c, ' +
                'Class_Twelve_Exam_Centre_District__c ' +
                'FROM Application__c WHERE Scholarship_Round__r.Scholarship_Edition__r.Scholarship__c = :scholarshipId ';
            
            if (!String.isBlank(editionYear)) {
                q += 'AND Scholarship_Round__r.Scholarship_Edition__r.Year__c = :editionYear ';
            }
            
            if (roundNumDecimal != null) {
                q += 'AND Scholarship_Round__r.Round_Number__c = :roundNumDecimal ';
            }
            
            //  Apply internal status filter
            q += 'AND Application_Internal_Status__c IN :allowedStatuses ';
            
            //  Apply district restriction ONLY for SST L4
            if (applyDistrictFilter) {
                q += 'AND Class_Twelve_Exam_Centre_District__c IN :assignedDistrictList ';
            }
            
            //  exact match on name only if supplied
            if (appInput != null) {
                q += 'AND Name = :appInput ';
            }
            
            q += 'LIMIT :limitSize';
            
            return Database.query(q);
        }
        catch (Exception e) {
            APFS_DebugLogUtility.logError(
                'Class','APFS_FindApplicationCls','fetchVerificationRecords',
                e.getMessage(), UserInfo.getUserId()
            );
            throw new APFS_CustomException('Error fetching Application records: ' + e.getMessage());
        }
    }
    //Application Records for Find Application Edit
    @AuraEnabled
    public static List<Application__c> fetchVerificationRecordsEdit(
        Id scholarshipId,
        String applicationSearchInput,
        String contactName,
        String aadhaarNo,
        Integer limitSize,
        Id lastApplicationId,
        String editionYear,
        String roundNumber  
    ) {
        try {
            if (limitSize == null || limitSize <= 0) limitSize = 10;
            
            String appInput = (String.isBlank(applicationSearchInput))
                ? null
                : applicationSearchInput.trim().toUpperCase();
            
            Decimal roundNumDecimal = null;
            if (!String.isBlank(roundNumber)) {
                roundNumDecimal = Decimal.valueOf(roundNumber);
            }
            
            // Determine allowed internal statuses based on radio button
            
            List<String> allowedStatuses = new List<String>{
                'L3 Verification Cleared',
                    'Ready For Disbursal',
                    'Offer Letter Approved',
                    'Submitted',
                    'Not Selected'
                    };
            
            // Determine logged-in user profile & assigned district
            User u = [
                SELECT Profile.Name, Assigned_District__c
                FROM User
                WHERE Id = :UserInfo.getUserId()
                LIMIT 1
            ];
            
            List<String> assignedDistrictList = new List<String>();
            
            // Normalize and split district list safely
            if (String.isNotBlank(u.Assigned_District__c)) {
                for (String d : u.Assigned_District__c.split(';')) {
                    String normalized = d.trim().toLowerCase();
                    if (!String.isBlank(normalized)) {
                        assignedDistrictList.add(normalized);
                    }
                }
            }
            System.debug('assignedDistrictList' + assignedDistrictList);
            // Apply district filter only for SST L4 AND when there are districts
            Boolean applyDistrictFilter = 
                u.Profile.Name == 'SST L4 Profile' && !assignedDistrictList.isEmpty();

            
            String q =
                'SELECT Id, Name, Application_Internal_Status__c, Status__c, ' +
                'L2_Processing_Stage__c, L3_Processing_Stage__c,L4_Processing_Stage__c, ' +
                'Contact__r.Name, Contact__r.Aadhaar_Number__c, Contact__r.MobilePhone, ' +
                'Contact__r.Referral_Partner_Name__c, ' +
                'Class_Twelve_Exam_Centre_District__c ' +
                'FROM Application__c WHERE Scholarship_Round__r.Scholarship_Edition__r.Scholarship__c = :scholarshipId ';
            
            if (!String.isBlank(editionYear)) {
                q += 'AND Scholarship_Round__r.Scholarship_Edition__r.Year__c = :editionYear ';
            }
            
            if (roundNumDecimal != null) {
                q += 'AND Scholarship_Round__r.Round_Number__c = :roundNumDecimal ';
            }
            
            //  Apply internal status filter
            q += 'AND Application_Internal_Status__c IN :allowedStatuses ';
            
            //  Apply district restriction ONLY for SST L4
            if (applyDistrictFilter) { q += 'AND Class_Twelve_Exam_Centre_District__c IN :assignedDistrictList ';
            }
            
            //  exact match on name only if supplied
            if (appInput != null) { q += 'AND Name = :appInput ';
            }
            
            q += 'LIMIT :limitSize';
            
            return Database.query(q);
        }
        catch (Exception e) {
            APFS_DebugLogUtility.logError(
                'Class','APFS_FindApplicationCls','fetchVerificationRecords',
                e.getMessage(), UserInfo.getUserId()
            ); throw new APFS_CustomException('Error fetching Application records: ' + e.getMessage());
        }
    }

    
    /*@AuraEnabled
    public static List<Application__c> fetchFindApplicationChangeStatus(
        Id scholarshipId,
        String applicationInternalValue,
        String applicationSearchInput,
        String contactName,
        String aadhaarNo,
        Integer limitSize,
        Id lastApplicationId
    ) {
        List<Application__c> applications = new List<Application__c>();

        try {
            String query = 'SELECT Id, Name, ' +
                   'Application_Internal_Status__c, Contact__r.Name, Contact__r.Referred_By_APF_Or_Partners__c, Contact__r.Aadhaar_Number__c, ' +
                   'Contact__r.MobilePhone, Contact__r.Referral_Partner_Name__c, Assigned_To__c,Scholarship_Round__r.Scholarship_Edition__r.Total_Amount_Per_Installment__c, ' +
                   'LastModifiedById, LastModifiedBy.Name ' + // Fetch Last Modified User
                   'FROM Application__c ' +
                   'WHERE Scholarship_Round__r.Scholarship_Edition__r.Scholarship__c = :scholarshipId ';
            
            // Add condition for applicationInternalValue if not null
            if (!String.isEmpty(applicationInternalValue)) {
                query += ' AND Application_Internal_Status__c = :applicationInternalValue';
            }
            // Add conditions based on inputs
            if (!String.isEmpty(contactName)) {
                query += ' AND Contact__r.Name LIKE \'%' + String.escapeSingleQuotes(contactName) + '%\'';
            }

            if (!String.isEmpty(aadhaarNo)) {
                query += ' AND Contact__r.Aadhaar_Number__c LIKE \'%' + String.escapeSingleQuotes(aadhaarNo) + '%\'';
            }

            if (!String.isEmpty(applicationSearchInput)) {
                query += ' AND Name LIKE \'%' + String.escapeSingleQuotes(applicationSearchInput) + '%\'';
            }

            if (lastApplicationId != null) {
                query += ' AND Id > \'' + String.escapeSingleQuotes(lastApplicationId) + '\'';
            }
            query += ' ORDER BY Id ASC LIMIT ' + limitSize;
            applications = Database.query(query);

        } catch (Exception e) {
            APFS_DebugLogUtility.logError('Class','APFS_FindApplicationCls','fetchVerificationRecords',e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('Error fetching Application records: ' + e.getMessage());
        }
        return applications;
    }*/



    /* -----------------------------------------------------------
        4. Permission check
       ----------------------------------------------------------- */
    @AuraEnabled(cacheable=true)
    public static Boolean hasRenewalAccess() {
        try {
            List<PermissionSet> psList = [
                SELECT Id
                FROM PermissionSet
                WHERE Name = 'Renewal_Access_for_SST'
                LIMIT 1
            ];
            if (psList.isEmpty()) return false;

            List<PermissionSetAssignment> psaList = [
                SELECT Id
                FROM PermissionSetAssignment
                WHERE AssigneeId = :UserInfo.getUserId()
                AND PermissionSetId = :psList[0].Id
                LIMIT 1
            ];

            return !psaList.isEmpty();
        } catch (Exception e) { return false;
        }
    }

    @AuraEnabled(cacheable=true)
    public static String getLoggedInProfile() {
        return [
            SELECT Profile.Name 
            FROM User 
            WHERE Id = :UserInfo.getUserId()
            LIMIT 1
        ].Profile.Name;
    }
    @AuraEnabled
    public static void markAsStartWorking(Id applicationId) {
        
        Application__c app = [
            SELECT Id, L4_Processing_Stage__c
            FROM Application__c
            WHERE Id = :applicationId
            LIMIT 1
        ];
        
        if (app.L4_Processing_Stage__c != 'Start Working') {
            app.L4_Processing_Stage__c = 'Start Working';
            update app;
        }
    }
    @AuraEnabled
    public static void markAsStartWorkingtoNull(Id applicationId) {
        
        Application__c app = [
            SELECT Id, L4_Processing_Stage__c
            FROM Application__c
            WHERE Id = :applicationId
            LIMIT 1
        ];
        
        if (app.L4_Processing_Stage__c == 'Start Working') {
            app.L4_Processing_Stage__c = null;
            update app;
        }
    }

}