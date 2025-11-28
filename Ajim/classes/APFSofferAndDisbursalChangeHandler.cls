public class APFSofferAndDisbursalChangeHandler {
    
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
    
    @AuraEnabled(cacheable=true)
public static Map<String, List<String>> getStatesAndDistricts(List<String> districtNames) {
    Map<String, List<String>> stateToDistricts = new Map<String, List<String>>();
    
    for (Zone_district__c rec : [
        SELECT State__c, Name 
        FROM Zone_district__c 
        WHERE Name IN :districtNames AND State__c != null
    ]) {
        if (!stateToDistricts.containsKey(rec.State__c)) {
            stateToDistricts.put(rec.State__c, new List<String>());
        }
        stateToDistricts.get(rec.State__c).add(rec.Name);
    }
    
    return stateToDistricts;
}
    
@AuraEnabled(cacheable=false)
public static List<Application__c> fetchOfferApprovedRecords(
    String editionYear,
    String roundNumber,           // Keep as String from LWC
    String applicationInternalValue,
    String state,
    String district,
    Integer limitSize,
    Id lastApplicationId
) {
    String query = 'SELECT Id, Name, Application_Internal_Status__c, ' +
        'Contact__r.Name, Contact__r.MobilePhone, ' +
        'Scholarship_Round__r.Scholarship_Edition__r.Total_Amount_Per_Installment__c ' +
        'FROM Application__c ' +
        'WHERE Scholarship_Round__r.Scholarship_Edition__r.Year__c = :editionYear ' +
        'AND Application_Internal_Status__c = :applicationInternalValue ' +
        'AND Parent_Renewal_Application__c = null ' +
        'AND Is_Renewal_Application__c = false ' +
        'AND Contact__r.Class_Twelve_Exam_Centre_State__c = :state';

    // FIX 1: Convert String → Integer for Number field
    if (String.isNotBlank(roundNumber)) {
        Integer roundNum = Integer.valueOf(roundNumber.trim());
        query += ' AND Scholarship_Round__r.Round_Number__c = :roundNum';
    }

    // FIX 2: Case-insensitive district match
    if (String.isNotBlank(district)) {
        List<String> districtList = new List<String>();
        for (String d : district.split(';', -1)) {
            String trimmed = d.trim();
            if (String.isNotBlank(trimmed)) {
                districtList.add(trimmed.toUpperCase());
            }
        }
        if (!districtList.isEmpty()) {
            query += ' AND Contact__r.Class_Twelve_Exam_Centre_District__c IN :districtList';
        }
    }

    if (lastApplicationId != null) {
        query += ' AND Id > :lastApplicationId';
    }

    query += ' ORDER BY Id ASC LIMIT :limitSize';
    
    return Database.query(query);
}
    
        @AuraEnabled
    public static void updateApplicationStatus(List<Id> recordIds, String internalStatus, String rejectedReason, String comment) {
        
        // Validate input parameters
        if (recordIds == null || recordIds.isEmpty()) { throw new APFS_CustomException('No records to update.');
        }
        if (String.isEmpty(internalStatus)) {throw new APFS_CustomException('No Status value provided.');
        }
		System.debug('recordIds: ' + recordIds);
        System.debug('internalStatus: ' + internalStatus);
        System.debug('rejectedReason: ' + rejectedReason);
        System.debug('comment: ' + comment);
        // Query the records that need to be updated
        List<Application__c> applicationsToUpdate = [SELECT Id,Application_Internal_Status__c,Application_External_Status__c  FROM Application__c WHERE Id IN :recordIds];
        if (applicationsToUpdate.isEmpty()) { throw new APFS_CustomException('No records found for the provided IDs.');
        }
        
        for (Application__c app : applicationsToUpdate) {
             app.Application_Internal_Status__c = internalStatus;
         /*    if ('Not Selected'.equalsIgnoreCase(internalStatus) || 'Offer Letter Approved'.equalsIgnoreCase(internalStatus)) {
                        app.Application_External_Status__c = internalStatus;
                    }*/
        }
        Database.SaveResult[] results = Database.update(applicationsToUpdate, false);
        
        List<Application__c> successfullyUpdatedApplications = new List<Application__c>();
        List<Application__c> successfullyUpdatedApplicationsForDisbursalOfferApproved = new List<Application__c>();
        for (Integer i = 0; i < results.size(); i++) {
            Database.SaveResult result = results[i];
            Application__c app = applicationsToUpdate[i];
            
            // Check if the update was successful
            if (result.isSuccess()) {
                // Check if the status is 'Not Selected'
                if ('Not Selected'.equalsIgnoreCase(internalStatus)) {
                    successfullyUpdatedApplications.add(app);
                }
               if (!'Not Selected'.equalsIgnoreCase(internalStatus)) { successfullyUpdatedApplicationsForDisbursalOfferApproved.add(app);
               }
            } else {
                // Handle any errors, but do not prevent comment creation for valid updates
                String errorMessage = 'Error updating record with ID ' + result.getId() + ': ' + result.getErrors()[0].getMessage();
                APFS_DebugLogUtility.logError('Class','APFS_PrioritizeApplications','updateApplicationStatus-successfullyUpdatedApplications','errorMessage',UserInfo.getUserId());
                throw new APFS_CustomException(errorMessage);
            }
    	}
        System.debug('successfullyUpdatedApplicationsForDisbursalOfferApproved-->'+ successfullyUpdatedApplications);
        List<Application_Status_Comment__c> applicationStatusCommentToInsert = new List<Application_Status_Comment__c>();
        List<Application_Status_Comment__c> applicationStatusCommentToInsertForDisbursal = new List<Application_Status_Comment__c>();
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
        System.debug('commentResults' + commentResults);
        for (Database.SaveResult commentResult : commentResults) {
            if (!commentResult.isSuccess()) {  String errorMessage = 'Error inserting comment for record ID ' + commentResult.getId() + ': ' + commentResult.getErrors()[0].getMessage();  APFS_DebugLogUtility.logError('Class','APFS_PrioritizeApplications','updateApplicationStatus-applicationStatusCommentToInsert','errorMessage',UserInfo.getUserId());  throw new APFS_CustomException(errorMessage);
            }
        }
    }
           // Create comment records for successfully updated applications to '!Not Selected'
        for (Application__c app : successfullyUpdatedApplicationsForDisbursalOfferApproved) {Application_Status_Comment__c statusCommentRecord = new Application_Status_Comment__c(); statusCommentRecord.Application__c = app.Id;  statusCommentRecord.Application_Internal_Status__c = internalStatus; applicationStatusCommentToInsertForDisbursal.add(statusCommentRecord);
        }
        if (!applicationStatusCommentToInsertForDisbursal.isEmpty()) { Database.SaveResult[] commentResults1 = Database.insert(applicationStatusCommentToInsertForDisbursal, false);
        System.debug('commentResults1' + commentResults1);
        for (Database.SaveResult commentResult : commentResults1) { if (!commentResult.isSuccess()) {
                String errorMessage = 'Error inserting comment for record ID ' + commentResult.getId() + ': ' + commentResult.getErrors()[0].getMessage();
                APFS_DebugLogUtility.logError('Class','APFS_PrioritizeApplications','updateApplicationStatus-applicationStatusCommentToInsert','errorMessage',UserInfo.getUserId());
                throw new APFS_CustomException(errorMessage);
            }
        }
    }



    }
 
     @AuraEnabled(cacheable=true)
    public static List<String> getAllStates() {
        Set<String> states = new Set<String>();

        for (Zone_District__c zd : [
            SELECT State__c
            FROM Zone_District__c
            WHERE State__c != null
        ]) {
            states.add(zd.State__c);
        }

        List<String> result = new List<String>(states);
        result.sort();
        return result;
    }

    @AuraEnabled(cacheable=true)
    public static List<String> getDistrictsByState(String state) {
        if (String.isBlank(state)) {
            return new List<String>();
        }

        Set<String> districtNames = new Set<String>();

        for (Zone_District__c zd : [
            SELECT Name
            FROM Zone_District__c
            WHERE State__c = :state
        ]) {
            districtNames.add(zd.Name);
        }

        List<String> result = new List<String>(districtNames);
        result.sort();
        return result;
    }
    
    @AuraEnabled(cacheable=true)
public static Map<Id, Application_Offer_Relation__c> getOffersForApplications(List<Id> applicationIds) {
    Map<Id, Application_Offer_Relation__c> appIdToOffer = new Map<Id, Application_Offer_Relation__c>();

    if (applicationIds == null || applicationIds.isEmpty()) {
        return appIdToOffer;
    }

    for (Application_Offer_Relation__c rel : [
        SELECT Id,
               Offer__c,
               Offer__r.Name,
               Offer__r.Total_Scholarship_Amount__c,
               Is_Active_Offer__c,
               Application__c
        FROM Application_Offer_Relation__c
        WHERE Application__c IN :applicationIds
        AND Is_Active_Offer__c = true
    ]) {
        // safe: exactly one active offer per Application__c
        appIdToOffer.put(rel.Application__c, rel);
    }

    return appIdToOffer;
}


}