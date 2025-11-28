/**
 * @description       : This batch class processes the Application__c records
 *                      passed from the Apex class (triggered by the LWC). First, it checks the Parent_Renewal_Application__c.
 *                      If the record has a Parent_Renewal_Application__c, it will retrieve all the active offers linked to it
 *                      and deactivate them. Additionally, it will retrieve all active Offer__c records based on the current 
 *                      Application__c being processed. 
 *                      Once the deactivation process is complete, it will create the junction object (Application_Offer_Relation__c)
 *                      between Application__c and Offer__c for each processed application, activating only the newly inserted
 *                      offers.
 * @author            : mandeep.malla@cloudodyssey.co
 * @last modified on  : 30-10-2024
 * @last modified by  : 
 * @test class        : 
 * 
 */
global class APFS_OfferCreationBatchController implements Database.Batchable<SObject> {
    private List<Application__c> applicationsToProcess;

    // Constructor
    public APFS_OfferCreationBatchController(List<Application__c> offerApprovedApplications) {
        System.debug('APFS_OfferCreationBatchController - Initializing batch with ' + offerApprovedApplications.size() + ' Application__c records.');
        this.applicationsToProcess = offerApprovedApplications;
    }

    // Start method - returning the list of Application__c to process
    global Iterable<Application__c> start(Database.BatchableContext bc) {
        System.debug('Start method - applicationsToProcess: ' + applicationsToProcess);
        return [SELECT Id, Parent_Renewal_Application__c 
                FROM Application__c 
                WHERE Id IN :applicationsToProcess];
    }
    /**
         * @description       : The `execute` method processes each batch of `Application__c` records retrieved from the `start` method.
         *                      It performs multiple operations:
         *                      - Deactivates offers related to the `Parent_Renewal_Application__c`.
         *                      - Deactivates offers linked to the current `Application__c`.
         *                      - Creates new `Offer__c` records based on scholarship details and admissions.
         *                      - Establishes a junction object `Application_Offer_Relation__c` between the newly created offers and
         *                        applications, linking them in the system.
         *                      - Ensures only newly created offers are active and the previously linked offers are deactivated.
         * @param bc          : The batch context.
         * @param scope       : The list of `Application__c` records to process in the current batch.
         * @return            : None.
         * 
    **/
    global void execute(Database.BatchableContext bc, List<Application__c> scope) {
        System.debug('Execute method - scope size: ' + scope.size());
        List<Offer__c> offersToUpdateForParentApp = new List<Offer__c>();
        List<Offer__c> offersToUpdateForCurrentApp = new List<Offer__c>();
        List<Offer__c> offersToCreate = new List<Offer__c>();
        Set<Id> applicationIds = new Set<Id>();
        Set<Id> applicationIdsForOfferCreation = new Set<Id>();
        Set<Id> parentRenewalAppIds = new Set<Id>();
    
        for (Application__c application : scope) {
            applicationIdsForOfferCreation.add(application.Id);
            System.debug('Processing application: ' + application);
            if (application.Parent_Renewal_Application__c != null) {
                parentRenewalAppIds.add(application.Parent_Renewal_Application__c);
                System.debug('Added to parentRenewalAppIds: ' + application.Parent_Renewal_Application__c);
            }
           applicationIds.add(application.Id);

        }

        // Query Offers from the junction object related to Parent_Renewal_Application__c
        if (!parentRenewalAppIds.isEmpty()) {
            System.debug('Fetching Application_Offer_Relation__c records for Parent_Renewal_Application__c: ' + parentRenewalAppIds);
            List<Application_Offer_Relation__c> parentRelatedOfferRelations = [SELECT Id, Application__c, Offer__c,Offer__r.Is_Active__c
                                                                               FROM Application_Offer_Relation__c 
                                                                               WHERE Application__c IN :parentRenewalAppIds];
           for (Application_Offer_Relation__c relation : parentRelatedOfferRelations) {
                if(relation.Offer__r.Is_Active__c==true){ 
                	Offer__c relatedOffer = [SELECT Id, Is_Active__c FROM Offer__c WHERE Id = :relation.Offer__c];
                    relatedOffer.Is_Active__c = false;
                    offersToUpdateForParentApp.add(relatedOffer);
                    system.debug('offersToUpdate for parentRelatedOfferRelations'+offersToUpdateForParentApp);
               }
           	}
         }

        // Query Offers related to the current Application__c from Junction Object
        if (!applicationIds.isEmpty()) {
            System.debug('Fetching Application_Offer_Relation__c records for applicationIds: ' + applicationIds);
            List<Application_Offer_Relation__c> applicationRelatedOfferRelations = [SELECT Id, Application__c, Offer__c,Offer__r.Is_Active__c 
                                                                                    FROM Application_Offer_Relation__c 
                                                                                    WHERE Application__c IN :applicationIds];
    		//1 Application_Offer_Relation__c--- false
            for (Application_Offer_Relation__c relation : applicationRelatedOfferRelations) {
                if(relation.Offer__r.Is_Active__c==true){ 
                	Offer__c relatedOffer = [SELECT Id, Is_Active__c FROM Offer__c where Id = :relation.Offer__c];
                    relatedOffer.Is_Active__c = false;
                    offersToUpdateForCurrentApp.add(relatedOffer);
                	}
            	}
        	}
    
            // Fetch scholarship and admission details    //Get Number Of Installments Per Year,Total Amount Per Installment


            Map<Id, Application__c> scholarshipEditionMap = new Map<Id, Application__c>(
                [SELECT Id, Scholarship_Round__r.Scholarship_Edition__r.Offer_Start_Month__c,
                 		Scholarship_Round__r.Scholarship_Edition__r.Number_Of_Installments_Per_Year__c,
                 		Scholarship_Round__r.Scholarship_Edition__r.Total_Amount_Per_Installment__c,
                        Scholarship_Round__r.Scholarship_Edition__r.Year__c
                 FROM Application__c WHERE Id IN :applicationIdsForOfferCreation]
            );       

            Map<Id, Application__c> applicationsMap = new Map<Id, Application__c>(
                [SELECT Id, Name, (SELECT Id, Course_Duration_In_Years__c, 
                        Course_Year_Of_Studying__c, Application__c 
                 FROM Admissions__r WHERE Is_Active__c = true ORDER BY CreatedDate DESC LIMIT 1) 
                 FROM Application__c WHERE Id IN :applicationIdsForOfferCreation]
            );

            Map<Id, Admission__c> admissionsMapByAppId = new Map<Id, Admission__c>();
            for (Application__c app : applicationsMap.values()) {
                if (!app.Admissions__r.isEmpty()) {
                    admissionsMapByAppId.put(app.Id, app.Admissions__r[0]);
                    System.debug('Added Admission__c for Application__c: ' + app.Id);
                }
            }

            // Create a list to hold the appId for each new offer
            List<Id> applicationIdsForOffers = new List<Id>();
    
            for (Id appId : applicationIdsForOfferCreation) {
                Offer__c newOffer = new Offer__c();
                newOffer.Is_Active__c = true;
                Application__c scholarshipApp = scholarshipEditionMap.get(appId);
                if (scholarshipApp != null) {
                    String monthName = scholarshipApp.Scholarship_Round__r.Scholarship_Edition__r.Offer_Start_Month__c;
                    String yearString = scholarshipApp.Scholarship_Round__r.Scholarship_Edition__r.Year__c;
                    newOffer.Offer_Start_Date__c = calculateOfferStartDate(monthName, yearString);
                    newOffer.Number_Of_Installments_Per_Year__c = scholarshipApp.Scholarship_Round__r.Scholarship_Edition__r.Number_Of_Installments_Per_Year__c;
                    newOffer.Scholarship_Amount_Per_Installment__c = scholarshipApp.Scholarship_Round__r.Scholarship_Edition__r.Total_Amount_Per_Installment__c;
                }

                Admission__c admission = admissionsMapByAppId.get(appId);
                if (admission != null) {
                    Decimal courseDuration = Decimal.valueOf(admission.Course_Duration_In_Years__c);
                    Decimal courseYear = Decimal.valueOf(admission.Course_Year_Of_Studying__c);
                    newOffer.Net_Course_Duration__c = (courseDuration - courseYear) + 1;
    
                    if (newOffer.Offer_Start_Date__c != null) {
                        newOffer.Offer_End_Date__c = calculateOfferEndDate(newOffer.Offer_Start_Date__c, newOffer.Net_Course_Duration__c);
                    }
                }
    
                offersToCreate.add(newOffer);
                applicationIdsForOffers.add(appId); // Store the corresponding appId
                System.debug('Created new Offer__c for Application__c: ' + appId);
            }
    
            // Insert newly created offers
            System.debug('Inserting offers: ' + offersToCreate);
            Database.SaveResult[] results = Database.insert(offersToCreate, false);
    
            // Create junction object only for successfully created offers
            List<Application_Offer_Relation__c> junctionRecords = new List<Application_Offer_Relation__c>();
            for (Integer i = 0; i < results.size(); i++) {
                if (results[i].isSuccess()) {
                    Id offerId = results[i].getId();
                    Id appId = applicationIdsForOffers[i]; // Use the stored appId
    
                    junctionRecords.add(new Application_Offer_Relation__c(
                        Application__c = appId,
                        Offer__c = offerId
                    ));
                    System.debug('Created junction record for Application__c: ' + appId + ' and Offer__c: ' + offerId);
                } else {
                    System.debug('Error inserting Offer__c: ' + results[i].getErrors());
                }
            }
    
            // Insert junction records
            if (!junctionRecords.isEmpty()) {
                System.debug('Inserting junction records: ' + junctionRecords);
                insert junctionRecords;
            }
    
        // Update the offers in bulk
      	if (!offersToUpdateForParentApp.isEmpty()) {
            System.debug('Updating offers: ' + offersToUpdateForParentApp);
            update offersToUpdateForParentApp;
        }
        if (!offersToUpdateForCurrentApp.isEmpty()) {
            System.debug('Updating offers: ' + offersToUpdateForCurrentApp);
            update offersToUpdateForCurrentApp;
        }
    }
    /**
     * @description       : The finish method is called once all batch executions are completed.
     * 
     * @param bc          : Represents the batch context, passed automatically by the system.
     */
    // Finish method - executed after the batch is complete
    global void finish(Database.BatchableContext bc) {
        System.debug('APFS_OfferCreationBatchController.finish - Batch processing finished.');
    }
    
    /**
     * @description : Calculate the offer start date based on month name and year.
     * @param monthName : Name of the month for the offer start date.
     * @param yearString : Year for the offer start date.
     * @return : Calculated offer start date as Date.
     */
    private static Date calculateOfferStartDate(String monthName, String yearString) {
        Integer monthNumber;
        switch on monthName {
            when 'January' { monthNumber = 1; }
            when 'February' { monthNumber = 2; }
            when 'March' { monthNumber = 3; }
            when 'April' { monthNumber = 4; }
            when 'May' { monthNumber = 5; }
            when 'June' { monthNumber = 6; }
            when 'July' { monthNumber = 7; }
            when 'August' { monthNumber = 8; }
            when 'September' { monthNumber = 9; }
            when 'October' { monthNumber = 10; }
            when 'November' { monthNumber = 11; }
            when 'December' { monthNumber = 12; }
            when else { monthNumber = null; }
        }

        Integer year = Integer.valueOf(yearString);
        return (monthNumber != null) ? Date.newInstance(year, monthNumber, 1) : null;
    }

    /**
     * @description : Calculate the offer end date based on the start date and course duration.
     * @param startDate : Offer start date.
     * @param duration : Course duration in years.
     * @return : Calculated offer end date as Date.
     */
    private static Date calculateOfferEndDate(Date startDate, Decimal duration) {
            if (duration == null) return null;
            // Get the year and month from the start date
            Integer startYear = startDate.year();
            Integer startMonth = startDate.month();
            // Calculate the end year and month
            Integer wholeYears = (Integer)duration; // Whole years
            Integer fractionalMonths = (Integer)Math.floor((duration - wholeYears) * 12); // Fractional month
            Integer endYear = startYear + wholeYears; // Calculate the end year
            Integer endMonth = startMonth + fractionalMonths; // Calculate the end month
            // Adjust if the month exceeds 12
            if (endMonth > 12) {
                endMonth -= 12;
                endYear++;
            }
            if (endMonth == 1) { // If it's January, adjust to December of the previous year
                endYear--;
                endMonth = 12;
            } else {
                endMonth--; // Move to the previous month
            }
    
            // Calculate the last day of the month for the end date
            Integer lastDayOfMonth = Date.daysInMonth(endYear, endMonth);
            return Date.newInstance(endYear, endMonth, lastDayOfMonth);
      }
}