/**
 * @description       : Trigger handler to process Application status changes, send SMS notifications, and handle Offer creation.
 *                      Supports both single and bulk status changes.
 * 
 * @author            : owais.ahanger@cloudodyssey.co
 * @last modified on  : 21-07-2025
 * @last modified by  : girish.kumar@cloudodyssey.co
 */
public without sharing class APFS_SendApplicationStatusTriggerHandler {

    // Constants for maximum SMS messages per queueable job
    private static final Integer MAX_SMS_CALLS = 40;
    
    // List to accumulate SMS messages before queuing a bulk SMS job
    private static List<APFS_SMSHelper.SMSMessage> smsMessages = new List<APFS_SMSHelper.SMSMessage>();

    /**
     * @description : Processes Application status updates, sending SMS notifications and handling Offer creation.
     *                Handles single or bulk status changes.
     * @param newApplications : List of updated Application__c records (after update).
     * @param oldApplicationMap : Map of Application__c records before update.
     */
    public static void onAfterUpdate(List<Application__c> newApplications, Map<Id, Application__c> oldApplicationMap) {
        System.debug('APFS_SendApplicationStatusTriggerHandler.onAfterUpdate - Processing started.');

        try {
            List<Application__c> applicationsToProcess = new List<Application__c>();
            List<Application__c> submittedApplications = new List<Application__c>();
            List<Application__c> offerApprovedApplications = new List<Application__c>();
            List<Application__c> applicationDocNeedsResubmission = new List<Application__c>();
            List<Application__c> applicationUnderReview	= new List<Application__c>();
            List<Application__c> applicationOfferLetterIssued= new List<Application__c>();
            List<Application__c> applicationOfferDocNeedsResubmission = new List<Application__c>();
            List<Application__c> applicationOfferDocumentsUnderReview = new List<Application__c>();
            List<Application__c> applicationDisbursementComplete	= new List<Application__c>();
            List<Application__c> applicationNotSelected	= new List<Application__c>();
            List<Application__c> applicationTerminated	= new List<Application__c>();
            List<Application__c> applicationDisbursementFail = new List<Application__c>();
            
            //on 21/07/2025 changes for Renewal Internal status Inclusion
            List<Application__c> applicationSentForRenewal = new List<Application__c>();
            


            for (Application__c app : newApplications) {
                Application__c oldApp = oldApplicationMap.get(app.Id);
                 // Check if the application external status has changed
                if (app.Application_External_Status__c != oldApp.Application_External_Status__c) {
        
        		// Handle "Submitted" status separately
        		if (app.Application_External_Status__c == 'Submitted') {
            		submittedApplications.add(app);
            		System.debug('Application submitted: ' + app.Id);
                }else if(app.Application_External_Status__c == 'Application Document Needs Resubmission'){ applicationDocNeedsResubmission.add(app);
                }else if(app.Application_External_Status__c == 'Application Under Review'){ applicationUnderReview.add(app);
                }
                    else if(app.Application_External_Status__c == 'Offer Letter Issued'){ applicationOfferLetterIssued.add(app);
                }
                      else if(app.Application_External_Status__c == 'Offer Document Needs Resubmission'){ applicationOfferDocNeedsResubmission.add(app);
                }
                        else if(app.Application_External_Status__c == 'Disbursement Complete' && app.Application_Internal_Status__c == 'Disbursement Complete'){
                    applicationDisbursementComplete.add(app);
                }
                         else if(app.Application_External_Status__c == 'Not Selected'){
                    		applicationNotSelected.add(app);
                }
                         else if(app.Application_External_Status__c == 'Terminated'){applicationTerminated.add(app);
                }
                     else if(app.Application_External_Status__c == 'Offer Documents Under Review'){applicationOfferDocumentsUnderReview.add(app);
                } else if(app.Application_External_Status__c == 'Disbursement Fail'){ applicationDisbursementFail.add(app);
                }
        		// Handle all other status changes
        		else {
            		//applicationsToProcess.add(app);
            	System.debug('Status change for application: ' + app.Id + ', New Status: ' + app.Application_External_Status__c);
                }}
            
                
                 // Check if the application internal status has changed
                if (app.Application_Internal_Status__c != oldApp.Application_Internal_Status__c){
                    // Handle "Offer Letter Approved" status separately
                    if (app.Application_Internal_Status__c == 'Offer Letter Approved'){
                         offerApprovedApplications.add(app);
                    }
                   	else if (app.Application_Internal_Status__c == 'Renewal Notification Sent') {
            		applicationSentForRenewal.add(app);

                }
                }
                
       }

            // Process SMS for submitted applications
            if (!submittedApplications.isEmpty()) {
                processApplicationStatusSMS(submittedApplications,'Application_Submitted');
            }
            // Process SMS for application document resubmission
            if(!applicationDocNeedsResubmission.isEmpty()){ processApplicationStatusSMS(applicationDocNeedsResubmission,'Application_Doc_Needs_Resubmission');
            }    
            // Process SMS for application under review
			if(!applicationUnderReview.isEmpty()){ processApplicationStatusSMS(applicationUnderReview,'Application_Under_Review');
            }
            // Process SMS for offer documents under review
			if(!applicationOfferDocumentsUnderReview.isEmpty()){ processApplicationStatusSMS(applicationOfferDocumentsUnderReview,'Offer_Documents_Under_Review');
            }
            // Process SMS for application offer letter issued
			if(!applicationOfferLetterIssued.isEmpty()){ processApplicationStatusSMS(applicationOfferLetterIssued,'Offer_Letter_Issued');
            }
            // Process SMS for application offer document needs resubmission
			if(!applicationOfferDocNeedsResubmission.isEmpty()){ processApplicationStatusSMS(applicationOfferDocNeedsResubmission,'Offer_Doc_Needs_Resubmission');
            }
            // Process SMS for application disbursement complete
			if(!applicationDisbursementComplete.isEmpty()){
                processApplicationStatusSMS(applicationDisbursementComplete,'Disbursement_Complete');
            }
            // Process SMS for application not selected
			if(!applicationNotSelected.isEmpty()){
                processApplicationStatusSMS(applicationNotSelected,'Not_Selected');
            }
            // Process SMS for application Terminated
			if(!applicationTerminated.isEmpty()){ processApplicationStatusSMS(applicationTerminated,'Terminated');
            }
            
            // Process SMS for application Disbursement Fail
			if(!applicationDisbursementFail.isEmpty()){ processApplicationStatusSMS(applicationDisbursementFail,'Disbursement_Fail');
            }

            // Process SMS for other status changes
            if (!applicationsToProcess.isEmpty()) { processApplicationStatusSMS(applicationsToProcess,'Change_Application_Status');
            }
            //process SMS for Renewal Trigger using Internal Status
             if (!applicationSentForRenewal.isEmpty()) { processApplicationStatusSMS(applicationSentForRenewal,'Renewal_Notification');
            }
            
            // Create Offer records for offer letter approved applications
            if (!offerApprovedApplications.isEmpty()) {
                createOfferRecords(offerApprovedApplications);
            }

            // Enqueue the bulk SMS job if there are accumulated SMS messages
            enqueueBulkSmsJobs();
            
        } catch (Exception e) {
            APFS_DebugLogUtility.logError('Class', 'APFS_SendApplicationStatusTriggerHandler', 'onAfterUpdate', e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('Error processing application status update: ' + e.getMessage());
        }

        System.debug('APFS_SendApplicationStatusTriggerHandler.onAfterUpdate - Processing complete.');
    }

    /**
     * @description : Sends SMS for applications with overall status change.
     * @param submittedApplications : List of applications whose status got changed.
     */
    private static void processApplicationStatusSMS(List<Application__c> submittedApplications,String messageType) {
        System.debug('Processing applications for SMS sending: ' + submittedApplications.size());

        try {
            // Query Contact details for SMS sending
            submittedApplications = [
                SELECT Id, Contact__c, Contact__r.FirstName, Contact__r.LastName, Contact__r.MobilePhone, Name,Contact__r.Preferred_Communication_Language__c
                FROM Application__c
                WHERE Id IN :submittedApplications
            ];

            for (Application__c app : submittedApplications) {
                if (isValidContact(app)) {
                    Map<String, String> vars = new Map<String, String>();
                    String templateName = messageType;
                    if(messageType=='Application_Doc_Needs_Resubmission' || messageType=='Renewal_Notification' || messageType=='Disbursement_Complete' || messageType=='Offer_Letter_Issued' || messageType=='Disbursement_Fail' || messageType=='Offer_Doc_Needs_Resubmission' || messageType=='Not_Selected'){
                       vars.put('var', app.Name);
                        }
                        else {
                          vars.put('var', 'Hello');
                          vars.put('var1', app.Contact__r.LastName);
                          vars.put('var2', app.Name);
                 }
                    if(messageType == 'Application_Submitted'){
                        String language='english';
                         if (app.Contact__r.Preferred_Communication_Language__c != null) {
                         language = app.Contact__r.Preferred_Communication_Language__c.trim().toLowerCase();
                         }
                        if (language == 'english') {
                            templateName = messageType + '_English';
                        } else if (language == 'kannada') {
                            templateName = messageType + '_Kannada';
                        } else if (language == 'hindi') {
                            templateName = messageType + '_Hindi';
                        }                        
                    }
                    
                 

                    smsMessages.add(new APFS_SMSHelper.SMSMessage(app.Contact__r.MobilePhone, templateName, vars));
                    System.debug('Added SMS for submitted application: ' + app.Id);

                    // Enqueue SMS job if the message limit is reached
                    if (smsMessages.size() >= MAX_SMS_CALLS) { enqueueBulkSmsJobs();
                    }
                } else {
                    System.debug('Invalid contact data for application: ' + app.Id);
                }
            }
        } catch (Exception e) {
            APFS_DebugLogUtility.logError('Class', 'APFS_SendApplicationStatusTriggerHandler', 'processApplicationStatusSMS', e.getMessage(), UserInfo.getUserId());
            throw new APFS_CustomException('Error processing applications Status change SMS: ' + e.getMessage());
        }
    }

   

    /**
     * @description : Validates if the contact data for an application is complete and valid.
     * @param app : The application record being processed.
     * @return : Boolean indicating if the contact data is valid.
     */
    private static Boolean isValidContact(Application__c app) {
        System.debug('Validating contact data for application: ' + app.Id);
        return app.Contact__c != null && app.Contact__r != null && 
               app.Contact__r.LastName != null && app.Contact__r.MobilePhone != null;
    }

    /**
     * @description : Enqueues a bulk SMS job if there are SMS messages accumulated.
     */
    private static void enqueueBulkSmsJobs() {
        if (!smsMessages.isEmpty()) {
            System.debug('Enqueuing bulk SMS job for ' + smsMessages.size() + ' messages');
            try {
              APFS_Msg91UtilityController.sendBulkSms(new List<APFS_SMSHelper.SMSMessage>(smsMessages));
                smsMessages.clear(); // Clear after enqueuing
                System.debug('Cleared SMS messages after enqueuing job.');
            } catch (Exception e) {
                APFS_DebugLogUtility.logError('Class', 'APFS_SendApplicationStatusTriggerHandler', 'enqueueBulkSmsJobs', e.getMessage(), UserInfo.getUserId());
                throw new APFS_CustomException('Error enqueuing bulk SMS job: ' + e.getMessage());
            }
        }
    }

    /**
     * @description : Creates Offer records for applications with "Offer Letter Approved" status.
     * @param offerApprovedApplications : List of applications where Offer letters are approved.
     */
    private static void createOfferRecords(List<Application__c> offerApprovedApplications) {
        System.debug('Creating offer records for applications: ' + offerApprovedApplications.size());

        if (offerApprovedApplications.isEmpty()) {
            System.debug('No applications to process for Offer creation.');
            return;
        }
		System.debug('APFS_OfferCreationBatchController.handleAfterInsertUpdate - Starting Batch processing');
        APFS_OfferCreationBatchController batchJob = new APFS_OfferCreationBatchController(offerApprovedApplications);
        Database.executeBatch(batchJob, 150);
        System.debug('APFS_OfferCreationBatchController.handleAfterInsertUpdate - Batch execution started');
        
    }
}