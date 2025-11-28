public class ApplicationTriggerHandler {
    
    public static void updateLocationFields(List<Application__c> newApps, Map<Id, Application__c> oldMap, Boolean isInsert) {
        Set<Id> contactIdsToProcess = new Set<Id>();
        Set<String> postalCodePrefixes = new Set<String>();
        
        // Collect contactIds and postal code pApplicationTriggerHandlerrefixes where conditions are met
        for (Application__c app : newApps) {
            if (app.Contact__c == null) continue;
            
            if (isInsert && app.Application_External_Status__c == 'draft') {
                contactIdsToProcess.add(app.Contact__c);
            } else if (!isInsert) {
                Application__c oldApp = oldMap.get(app.Id);
                if (oldApp.Application_External_Status__c != 'submitted' && app.Application_External_Status__c == 'submitted') {contactIdsToProcess.add(app.Contact__c);
                }
            }
        }
        
        if (contactIdsToProcess.isEmpty() && postalCodePrefixes.isEmpty()) return;
        
        // Get Users for these Contacts (assuming one active portal user per contact)
        Map<Id, Id> contactToUserIdMap = new Map<Id, Id>();
        for (User u : [SELECT Id, ContactId FROM User WHERE ContactId IN :contactIdsToProcess AND IsActive = TRUE]) {
            contactToUserIdMap.put(u.ContactId, u.Id);
        }
        
        // Get latest LoginHistory for each User
        Map<Id, LoginHistory> userToLatestLoginMap = new Map<Id, LoginHistory>();
        if (!contactToUserIdMap.isEmpty()) {
            Set<Id> userIds = new Set<Id>(contactToUserIdMap.values());
            
            // Query all recent logins, ordered by LoginTime DESC
            List<LoginHistory> logins = [SELECT Id, UserId, LoginTime, LoginGeo.Latitude, LoginGeo.Longitude, LoginGeo.City, LoginGeo.PostalCode, SourceIp, LoginGeo.SubDivision
                                         FROM LoginHistory 
                                         WHERE UserId IN :userIds 
                                         ORDER BY LoginTime DESC];
            
            // Pick the latest (first in the list) for each user
            for (LoginHistory lh : logins) { if (!userToLatestLoginMap.containsKey(lh.UserId)) {userToLatestLoginMap.put(lh.UserId, lh);
                }
            }
        }
        
        // Update the application fields
        for (Application__c app : newApps) {
            if (contactIdsToProcess.contains(app.Contact__c)) {
                Id userId = contactToUserIdMap.get(app.Contact__c);
                if (userId != null) {
                    LoginHistory latestLogin = userToLatestLoginMap.get(userId);
                    if (latestLogin != null) {app.Latitude__c = latestLogin.LoginGeo.Latitude;app.Longitude__c = latestLogin.LoginGeo.Longitude; app.City__c = latestLogin.LoginGeo.City; app.Postal_Code__c = latestLogin.LoginGeo.PostalCode; app.State__c = latestLogin.LoginGeo.SubDivision;
                        
                        // Set IP address fields based on operation
                        if (isInsert && app.Application_External_Status__c == 'draft') {
                            app.Draft_IP_Address__c = latestLogin.SourceIp;
                        } else if (!isInsert && app.Application_External_Status__c == 'submitted') {
                            app.IP_Address__c = latestLogin.SourceIp;
                        }
                    }
                }
            }
        }
    }
    
public static void beforeUpdate(List<Application__c> newList, Map<Id, Application__c> oldMap) {
    Datetime now = System.now();

    //Get current user profile
    String profileName = [SELECT Profile.Name FROM User WHERE Id = :UserInfo.getUserId()].Profile.Name;

    //Map profile to fields dynamically
    String statusField, startTimeField, currentStartField, totalProcessingField, totalElapsedField, closedTimeField;

    if (profileName == 'SST L1 Profile') {
        // --- L1 fields
        statusField = 'Status__c';
        startTimeField = 'First_Start_Working_Time__c';
        currentStartField = 'Current_Start_Working_Time__c';
        totalProcessingField = 'Total_Processing_Time_Minutes__c';
        totalElapsedField = 'Total_Elapsed_Time_Minutes__c';
        closedTimeField = 'Closed_Time__c';
    } else if (profileName == 'SST L2 Profile') {
        // --- L2 fields
        statusField = 'L2_Processing_Stage__c';
        startTimeField = 'L2_Start_Working_Time__c';
        currentStartField = 'L2_Current_Start_Working_Time__c';
        totalProcessingField = 'L2_Total_Processing_Time__c';
        totalElapsedField = 'L2_Total_Elapsed_Time__c';
        closedTimeField = 'L2_Closed_Time__c';
    } else if (profileName == 'SST L3 Profile') {
        // --- L3 fields
        statusField = 'L3_Processing_Stage__c';
        startTimeField = 'L3_Start_Working_Time__c';
        currentStartField = 'L3_Current_Start_Working_Time__c';
        totalProcessingField = 'L3_Total_Processing_Time__c';
        totalElapsedField = 'L3_Total_Elapsed_Time__c';
        closedTimeField = 'L3_Closed_Time__c';
    }

    for (Application__c newApp : newList) {
        Application__c oldApp = oldMap.get(newApp.Id);
        
        // Skip if statusField is blank
        if (String.isBlank(statusField)) {
            continue;
        }
        
        // Sync Application_Internal_Status__c with profile status field
   
        // --- CONDITIONAL CLOSURE LOGIC (Profile-based) ---
        if (newApp.Application_Internal_Status__c != oldApp.Application_Internal_Status__c) {

            // For L1 Profile
            if (profileName == 'SST L1 Profile') {
                if ((newApp.Application_Internal_Status__c == 'L1 Verification Cleared' || newApp.Application_Internal_Status__c == 'L1 Escalated' ||
                     newApp.Application_Internal_Status__c == 'Not Selected') &&
                    newApp.get(statusField) != 'Closed') {
                    newApp.put(statusField, 'Closed');
                } else if (newApp.Application_Internal_Status__c == 'On Hold' &&
                           newApp.get(statusField) != 'On Hold') {
                    newApp.put(statusField, 'On Hold');
                }
            }

            // For L2 Profile
            else if (profileName == 'SST L2 Profile') {
                if ((newApp.Application_Internal_Status__c == 'L2 Verification Cleared' || newApp.Application_Internal_Status__c == 'L2 Escalated' ||
                     newApp.Application_Internal_Status__c == 'Not Selected') &&
                    newApp.get(statusField) != 'Closed') {
                    newApp.put(statusField, 'Closed');
                } else if (newApp.Application_Internal_Status__c == 'On Hold' &&
                           newApp.get(statusField) != 'On Hold') {
                    newApp.put(statusField, 'On Hold');
                }
            }

            // For L3 Profile
            else if (profileName == 'SST L3 Profile') {
                if ((newApp.Application_Internal_Status__c == 'L3 Verification Cleared' ||
                     newApp.Application_Internal_Status__c == 'Not Selected') &&
                    newApp.get(statusField) != 'Closed') {
                    newApp.put(statusField, 'Closed');
                } else if (newApp.Application_Internal_Status__c == 'On Hold' &&
                           newApp.get(statusField) != 'On Hold') {
                    newApp.put(statusField, 'On Hold');
                }
            }
        }


          // If no statusField found, skip to avoid NullPointer
        if (String.isBlank(statusField)) {
            continue;
        }


        // Skip if status didn't change
         String newStatus = (String)newApp.get(statusField);
        String oldStatus = (String)oldApp.get(statusField);
            if (newStatus == oldStatus) continue;

        // --- CASE A: Start Working ---
        if (newStatus == 'Start Working') {
            //First start time (L1/L2/L3)
            if (oldApp.get(startTimeField) == null) {
                newApp.put(startTimeField, now);
            }
            // Current session start (L1/L2/L3)
            newApp.put(currentStartField, now);
        }

        // --- CASE B: On Hold ---
        else if (newStatus == 'On Hold') {
            Datetime oldStart = (Datetime)oldApp.get(currentStartField);
            if (oldStart != null) {
                // Duration in minutes (L1/L2/L3)
                Decimal durationMinutes = ((now.getTime() - oldStart.getTime()) / (1000 * 60.0)).setScale(2);
                Decimal totalProcessing = (Decimal)oldApp.get(totalProcessingField);
                if (totalProcessing == null) totalProcessing = 0;
                newApp.put(totalProcessingField, totalProcessing + durationMinutes);
            }
            // Clear current session (L1/L2/L3)
            newApp.put(currentStartField, null);
        }

        // --- CASE C: Closed ---
        else if (newStatus == 'Closed') {
            Datetime oldStart = (Datetime)oldApp.get(currentStartField);
            if (oldStart != null) {
                Decimal durationMinutes = ((now.getTime() - oldStart.getTime()) / (1000 * 60.0)).setScale(2);
                Decimal totalProcessing = (Decimal)oldApp.get(totalProcessingField);
                if (totalProcessing == null) totalProcessing = 0;
                newApp.put(totalProcessingField, totalProcessing + durationMinutes);
            }

            // Set closed time (L1/L2/L3)
            newApp.put(closedTimeField, now);

            // Total elapsed time (Closed - First Start)
            Datetime firstStart = (Datetime)oldApp.get(startTimeField);
            if (firstStart != null) {
                Decimal elapsedMinutes = ((now.getTime() - firstStart.getTime()) / (1000 * 60.0)).setScale(2);
                newApp.put(totalElapsedField, elapsedMinutes);
            }

            // Clear current session (L1/L2/L3)
            newApp.put(currentStartField, null);
        }
    }
    }


}