public without sharing class ApfsCoAssignmentController {
    
    @AuraEnabled(cacheable=true)
    public static List<User_Hierarchy_Management__c> getUserHierarchyRecords() {
        try {
            // Get the ID and profile name of the currently logged-in user
            Id currentUserId = UserInfo.getUserId();
            String profileName = [SELECT Name FROM Profile WHERE Id = :UserInfo.getProfileId() LIMIT 1].Name;
            
            // Initialize variables
            String hierarchyLevel;
            String query = 'SELECT Id, Name, User__c, User__r.Name, Supervisor__c, Supervisor__r.Name, User__r.Selected_State__c, Hierarchy_Level__c, Active__c';
            
            // Adjust hierarchy level and query fields based on profile name
            if (profileName == 'Ops Lead') { hierarchyLevel = 'L4';
            } else if (profileName == 'SST L4 Profile') {
                hierarchyLevel = 'L3';
                query += ', User__r.Assigned_District__c';
            } else if (profileName == 'SST L3 Profile') {
                hierarchyLevel = 'L2';
                query += ', User__r.Assigned_District__c';
            } else {
                // Handle unexpected profile names
                throw new AuraHandledException('Invalid profile for hierarchy access.');
            }
            
            // Complete the SOQL query
            query += ' FROM User_Hierarchy_Management__c WHERE Active__c = true AND Hierarchy_Level__c = :hierarchyLevel AND Supervisor__c = :currentUserId';
            
            // Execute dynamic query
            List<User_Hierarchy_Management__c> hierarchyRecords = Database.query(query);
            
            // Return the list of records
            return hierarchyRecords;
            
        } catch (Exception e) {
            // Handle exceptions and throw a custom AuraHandledException
            throw new AuraHandledException('Error retrieving hierarchy records: ' + e.getMessage());
        }
    }
    
    @AuraEnabled(cacheable=true)
    public static List<String> getAvailableDistrictsForStates(List<String> states) {
        try {
            // Query districts from Zone_district__c where State__c is in the provided states
            List<Zone_district__c> districtRecords = [
                SELECT Name 
                FROM Zone_district__c 
                WHERE State__c IN :states
                ORDER BY Name
            ];
            // Extract district names
            List<String> districts = new List<String>();
            for (Zone_district__c district : districtRecords) { districts.add(district.Name);
            }
            return districts; } catch (Exception e) { throw new AuraHandledException('Error fetching districts: ' + e.getMessage());
        }
    }
    
    @AuraEnabled
    public static String updateUserStates(List<Map<String, Object>> userUpdates) {
        try {
            List<User> usersToUpdate = new List<User>();
            List<String> errorMessages = new List<String>();
            
            // Validate input
            if (userUpdates == null || userUpdates.isEmpty()) { throw new AuraHandledException('No user updates provided.');
            }
            
            // Fetch User records to check IsActive status and UserType
            Set<Id> userIds = new Set<Id>();
            for (Map<String, Object> updateMap : userUpdates) {
                Id userId = (Id) updateMap.get('Id');
                if (userId != null) {
                    userIds.add(userId);
                }
            }
            
            Map<Id, User> userMap = new Map<Id, User>([
                SELECT Id, IsActive, UserType, Profile.Name, Selected_State__c
                FROM User
                WHERE Id IN :userIds
            ]);
            System.debug('Fetched User Records for Update: ' + JSON.serialize(userMap.values()));
            
            // Prepare users to update
            for (Map<String, Object> updateMap : userUpdates) {
                Id userId = (Id) updateMap.get('Id');
                String selectedStates = (String) updateMap.get('Selected_State__c');
                
                if (userId == null) { errorMessages.add('Invalid User Id in update map: ' + JSON.serialize(updateMap)); continue;
                }
                
                User userRecord = userMap.get(userId);
                if (userRecord == null) { errorMessages.add('User record not found for ID: ' + userId); continue;
                }
                
                if (!userRecord.IsActive) { errorMessages.add('Cannot update inactive User: ' + userId + ' (' + userRecord.Profile.Name + ', ' + userRecord.UserType + ')'); continue;
                }
                
                if (userRecord.UserType != 'Standard') { errorMessages.add('Cannot update non-standard User: ' + userId + ' (' + userRecord.UserType + ')'); continue;
                }
                
                User u = new User(
                    Id = userId,
                    Selected_State__c = selectedStates
                );
                usersToUpdate.add(u);
            }
            
            if (usersToUpdate.isEmpty()) { throw new AuraHandledException('No valid users to update: ' + String.join(errorMessages, ' | '));
            }
            
            // Perform update with partial success handling
            List<Database.SaveResult> results = Database.update(usersToUpdate, false);
            for (Integer i = 0; i < results.size(); i++) {
                if (!results[i].isSuccess()) { String userId = usersToUpdate[i].Id; String errors = '';
                    for (Database.Error err : results[i].getErrors()) { errors += err.getMessage() + '; ';
                    } errorMessages.add('Failed to update User ' + userId + ': ' + errors);
                }
            }
            
            if (!errorMessages.isEmpty()) {
                System.debug('Update Errors: ' + String.join(errorMessages, ' | ')); throw new AuraHandledException('Errors occurred during update: ' + String.join(errorMessages, ' | '));
            }
            
            System.debug('Users Updated Successfully: ' + JSON.serialize(usersToUpdate)); return 'User states updated successfully.';
            } catch (Exception e) {
            System.debug('Error updating user states: ' + e.getMessage() + '\n' + e.getStackTraceString()); throw new AuraHandledException('Error updating user states: ' + e.getMessage());
        }
    }
    
    @AuraEnabled
    public static String updateUserDistricts(List<Map<String, Object>> userUpdates) {
        try {
            List<User> usersToUpdate = new List<User>();
            List<String> errorMessages = new List<String>();
            
            // Validate input
            if (userUpdates == null || userUpdates.isEmpty()) { throw new AuraHandledException('No user updates provided.');
            }
            
            // Fetch User records to check IsActive status and UserType
            Set<Id> userIds = new Set<Id>();
            for (Map<String, Object> updateMap : userUpdates) {
                Id userId = (Id) updateMap.get('Id');
                if (userId != null) {
                    userIds.add(userId);
                }
            }
            
            Map<Id, User> userMap = new Map<Id, User>([
                SELECT Id, IsActive, UserType, Profile.Name, Assigned_District__c
                FROM User
                WHERE Id IN :userIds
            ]);
            System.debug('Fetched User Records for Update: ' + JSON.serialize(userMap.values()));
            
            // Prepare users to update
            for (Map<String, Object> updateMap : userUpdates) {
                Id userId = (Id) updateMap.get('Id');
                String assignedDistricts = (String) updateMap.get('Assigned_District__c');
                
                if (userId == null) { errorMessages.add('Invalid User Id in update map: ' + JSON.serialize(updateMap)); continue;
                }
                
                User userRecord = userMap.get(userId);
                if (userRecord == null) { errorMessages.add('User record not found for ID: ' + userId); continue;
                }
                
                if (!userRecord.IsActive) { errorMessages.add('Cannot update inactive User: ' + userId + ' (' + userRecord.Profile.Name + ', ' + userRecord.UserType + ')'); continue;
                }
                
                if (userRecord.UserType != 'Standard') { errorMessages.add('Cannot update non-standard User: ' + userId + ' (' + userRecord.UserType + ')'); continue;
                }
                
                User u = new User(
                    Id = userId,
                    Assigned_District__c = assignedDistricts
                );
                usersToUpdate.add(u);
            }
            
            if (usersToUpdate.isEmpty()) { throw new AuraHandledException('No valid users to update: ' + String.join(errorMessages, ' | '));
            }
            
            // Perform update with partial success handling
            List<Database.SaveResult> results = Database.update(usersToUpdate, false);
            for (Integer i = 0; i < results.size(); i++) {
                if (!results[i].isSuccess()) { String userId = usersToUpdate[i].Id; String errors = ''; for (Database.Error err : results[i].getErrors()) { errors += err.getMessage() + '; '; } errorMessages.add('Failed to update User ' + userId + ': ' + errors);
                }
            }
            
            if (!errorMessages.isEmpty()) {
                System.debug('Update Errors: ' + String.join(errorMessages, ' | ')); throw new AuraHandledException('Errors occurred during update: ' + String.join(errorMessages, ' | '));
            }
            
            System.debug('Users Updated Successfully: ' + JSON.serialize(usersToUpdate));
            return 'User districts updated successfully.';
             } catch (Exception e) {
            System.debug('Error updating user districts: ' + e.getMessage() + '\n' + e.getStackTraceString()); throw new AuraHandledException('Error updating user districts: ' + e.getMessage());
        }
    }
    
@AuraEnabled(cacheable=true)
public static List<Map<String, Object>> fetchDistrictSubmittedCounts(String scholarshipRoundId) {
    try {
        // 1️⃣  Get current user's assigned districts
        Id currentUserId = UserInfo.getUserId();
        User currentUser = [
            SELECT Assigned_District__c
            FROM User
            WHERE Id = :currentUserId
            LIMIT 1
        ];
        if (String.isBlank(currentUser.Assigned_District__c)) { throw new AuraHandledException('No districts assigned to the current user.');
        }

        // Normalize current user’s districts
        Set<String> myDistricts = new Set<String>();
        for (String d : currentUser.Assigned_District__c.split(';')) {
            if (String.isNotBlank(d)) myDistricts.add(d.trim().toUpperCase());
        }
        if (myDistricts.isEmpty()) { throw new AuraHandledException('No valid districts found for the current user.');
        }

        // 2️⃣  Find all active L2 users (cannot filter on long text in SOQL)
        List<User> allL2Users = [
            SELECT Id, Name, Assigned_District__c
            FROM User
            WHERE IsActive = true
              AND Profile.Name = 'SST L2 Profile'
        ];

        // Prepare maps
        Map<Id, Set<String>> userToDistricts = new Map<Id, Set<String>>();
        Map<Id, String> userNames = new Map<Id, String>();

        // 3️⃣  For each L2 user, extract valid districts and find overlap with current user’s
        for (User u : allL2Users) {
            if (String.isBlank(u.Assigned_District__c)) continue; // remove users with no text value

            Set<String> overlap = new Set<String>();
            for (String d : u.Assigned_District__c.split(';')) {
                if (String.isNotBlank(d)) {
                    String trimmed = d.trim().toUpperCase();
                    if (myDistricts.contains(trimmed)) overlap.add(trimmed);
                }
            }

            // keep only users who share at least one district
            if (!overlap.isEmpty()) {
                userToDistricts.put(u.Id, overlap);
                userNames.put(u.Id, u.Name);
            }
        }

        // If no matching L2 users found
        if (userToDistricts.isEmpty()) { throw new AuraHandledException('No SST L2 users found for your assigned districts.');
        }

        // 4️⃣  Fetch all Applications for these districts (single query)
        List<String> allDistrictList = new List<String>(myDistricts);
        List<Application__c> apps = [
            SELECT Id,
                   Class_Twelve_Exam_Centre_District__c,
                   Assigned_To__c,
                   Application_Internal_Status__c,
                   (SELECT Id FROM Bank_Document_Checks__r WHERE Extracted_Bank_Status__c != 'TRANSACTION APPROVED')
            FROM Application__c
            WHERE Scholarship_Round__c = :scholarshipRoundId
              AND Contact__r.Class_Twelve_Exam_Centre_District__c IN :allDistrictList
              AND Application_External_Status__c ='Submitted'
        ];

        // 5️⃣  Build district-level counters
        Map<String, Integer> totalMap       = new Map<String, Integer>();
        Map<String, Integer> assignedMap    = new Map<String, Integer>();
        Map<String, Integer> unassignedMap  = new Map<String, Integer>();
        Map<String, Integer> invalidBankMap = new Map<String, Integer>();
        Map<String, Integer> unworkedMap    = new Map<String, Integer>();

        for (Application__c app : apps) {
            String district = app.Class_Twelve_Exam_Centre_District__c;
            if (String.isBlank(district)) continue;
            String normDistrict = district.trim().toUpperCase();

            totalMap.put(normDistrict, (totalMap.get(normDistrict) == null ? 1 : totalMap.get(normDistrict) + 1));

            if (app.Assigned_To__c != null) {
                assignedMap.put(normDistrict, (assignedMap.get(normDistrict) == null ? 1 : assignedMap.get(normDistrict) + 1));
            } else if (app.Application_Internal_Status__c != 'Not Selected') {
                unassignedMap.put(normDistrict, (unassignedMap.get(normDistrict) == null ? 1 : unassignedMap.get(normDistrict) + 1));
            }

            if (app.Application_Internal_Status__c == 'To be Reviewed' && app.Assigned_To__c != null) { unworkedMap.put(normDistrict, (unworkedMap.get(normDistrict) == null ? 1 : unworkedMap.get(normDistrict) + 1));
            }

            Integer invalidCount = (app.Bank_Document_Checks__r == null) ? 0 : app.Bank_Document_Checks__r.size();
            if (invalidCount > 0) {
                invalidBankMap.put(normDistrict, (invalidBankMap.get(normDistrict) == null ? invalidCount : invalidBankMap.get(normDistrict) + invalidCount));
            }
        }

        // 6️⃣  Zone_District lookup for meta info
        Map<String, Zone_District__c> zoneDistrictMap = new Map<String, Zone_District__c>();
        for (Zone_District__c zd : [
            SELECT Id, Name, Is_Prioritized_District__c,State__c
            FROM Zone_District__c
            WHERE Name IN :myDistricts
        ]) {
            zoneDistrictMap.put(zd.Name.trim().toUpperCase(), zd);
        }

        // 7️⃣  Build grouped response
        List<Map<String, Object>> groupedResponse = new List<Map<String, Object>>();
        for (Id l2Id : userToDistricts.keySet()) {
            Map<String, Object> userBlock = new Map<String, Object>();
            userBlock.put('userId', l2Id);
            userBlock.put('userName', userNames.get(l2Id));

            List<Map<String, Object>> districts = new List<Map<String, Object>>();
            for (String d : userToDistricts.get(l2Id)) {
                Zone_District__c zdRec = zoneDistrictMap.get(d);
                Map<String, Object> row = new Map<String, Object>();
                row.put('districtName', d);
                row.put('StateName', zdRec != null ? zdRec.state__c : null);
                row.put('districtId', zdRec != null ? zdRec.Id : null);
                row.put('totalCount', totalMap.get(d) == null ? 0 : totalMap.get(d));
                row.put('assignedCount', assignedMap.get(d) == null ? 0 : assignedMap.get(d));
                row.put('unassignedCount', unassignedMap.get(d) == null ? 0 : unassignedMap.get(d));
                row.put('invalidBankCount', invalidBankMap.get(d) == null ? 0 : invalidBankMap.get(d));
                row.put('unworkedApplicationsCount', unworkedMap.get(d) == null ? 0 : unworkedMap.get(d));
                row.put('isPrioritized', zdRec != null ? zdRec.Is_Prioritized_District__c : false);
                districts.add(row);
            }
            userBlock.put('districts', districts);
            groupedResponse.add(userBlock);
        }

        return groupedResponse;
 } catch (Exception e) {
        System.debug('Error fetching grouped district counts: ' + e.getMessage() + '\n' + e.getStackTraceString()); throw new AuraHandledException('Error fetching grouped district counts: ' + e.getMessage());
    }
}

    
    @AuraEnabled
    public static String assignApplications(String scholarshipRoundId, List<String> selectedDistricts) {
    try {
        // Get current user ID
        Id currentUserId = UserInfo.getUserId();

        // Get buffer percentage from custom label
        Integer BufferPercentage = Integer.valueOf(System.Label.Buffer_Traget_for_Assignment);
        System.debug('BufferPercentage: ' + BufferPercentage);

        // Query L2 users (subordinates of current user, assuming current is L3)
        List<User_Hierarchy_Management__c> l2Records = [
            SELECT User__c, User__r.Assigned_District__c
            FROM User_Hierarchy_Management__c
            WHERE Supervisor__c = :currentUserId AND Active__c = true
        ];

        // Map L2 ID to their assigned districts (uppercase for comparison)
        Map<Id, List<String>> l2ToDistricts = new Map<Id, List<String>>();
        for (User_Hierarchy_Management__c l2 : l2Records) {
            if (String.isNotBlank(l2.User__r.Assigned_District__c)) {
                List<String> districtList = new List<String>();
                for (String d : l2.User__r.Assigned_District__c.split(';')) {
                    districtList.add(d.trim().toUpperCase());
                }
                l2ToDistricts.put(l2.User__c, districtList);
            }
        }
        System.debug('L2 → Districts (UPPERCASE): ' + l2ToDistricts);

        // Find relevant L2 IDs that match at least one selected district
        Set<Id> relevantL2Ids = new Set<Id>();
        for (String district : selectedDistricts) {
            String districtUpper = district.trim().toUpperCase();
            for (Id l2Id : l2ToDistricts.keySet()) {
                if (l2ToDistricts.get(l2Id).contains(districtUpper)) {
                    relevantL2Ids.add(l2Id);
                }
            }
        }

        System.debug('Relevant L2 IDs: ' + relevantL2Ids);
        if (relevantL2Ids.isEmpty()) { throw new AuraHandledException('No relevant subordinates found for the selected districts.');
        }

        // Query L1 users under relevant L2
        List<User_Hierarchy_Management__c> l1Records = [
            SELECT User__c, User__r.Name, User__r.Current_Target__c,
                   User__r.Weekly_Target_For_Assignment__c, Supervisor__c, Previous_Supervisor__c
            FROM User_Hierarchy_Management__c
            WHERE Supervisor__c IN :relevantL2Ids AND Active__c = true
            ORDER BY User__r.Name ASC
        ];
        
        System.debug(l1Records);	

        // ==============================
        // BUILD L2 → L1 AND L1 → TARGET MAPS
        // ==============================
        Map<Id, List<Id>> l2ToL1List = new Map<Id, List<Id>>();
        Map<Id, Integer> l1ToTarget = new Map<Id, Integer>();
        
        for (User_Hierarchy_Management__c l1 : l1Records) {
            Id l2Id = l1.Supervisor__c;
            if (!l2ToL1List.containsKey(l2Id)) {
                l2ToL1List.put(l2Id, new List<Id>());
            }
            l2ToL1List.get(l2Id).add(l1.User__c);
            
            Decimal weeklyTarget = (l1.User__r.Weekly_Target_For_Assignment__c != null)
                ? l1.User__r.Weekly_Target_For_Assignment__c
                : 0;
            System.debug('weeklyTarget-->'+ weeklyTarget);
            Decimal bufferValue = (BufferPercentage > 0)
                ? (weeklyTarget * BufferPercentage) / 100
                : weeklyTarget;
            Integer roundedValue = (bufferValue.setScale(0, RoundingMode.HALF_UP).intValue() + weeklyTarget.intValue());


            System.debug('roundedValue-->'+ roundedValue);
            l1ToTarget.put(l1.User__c, roundedValue);  
        }
        
        System.debug('L1 to Target Map: ' + l1ToTarget);
        
        // ==============================
        // UNASSIGNMENT LOGIC
        // ==============================
        
        // Step 1: Collect all districts under this L3
        Set<String> l3Districts = new Set<String>();
        for (User_Hierarchy_Management__c l2Rec : l2Records) {
            if (String.isNotBlank(l2Rec.User__r.Assigned_District__c)) {
                for (String d : l2Rec.User__r.Assigned_District__c.split(';')) {
                    l3Districts.add(d.trim().toUpperCase());
                }
            }
        }
        
        // Step 2: Fetch all L1-assigned applications in those districts
        List<Application__c> appsToCheck = [
            SELECT Id, Assigned_To__c, Application_Internal_Status__c,
            Class_Twelve_Exam_Centre_District__c
            FROM Application__c
            WHERE Assigned_To__r.Profile.Name = 'SST L1 Profile'
            AND Class_Twelve_Exam_Centre_District__c IN :selectedDistricts
            AND Application_Internal_Status__c IN ('Submitted', 'To be Reviewed', 'On hold')
            AND Assigned_To__c != NULL
        ];
        System.debug('appsToCheck' + appsToCheck);
        System.debug('selectedDistricts' + selectedDistricts);
        // Step 3: Gather assigned L1 IDs
        Set<Id> assignedL1Set = new Set<Id>();
        for (Application__c app : appsToCheck) {
            assignedL1Set.add(app.Assigned_To__c);
        }
        
        // Step 4: Compare with hierarchy-based L1s
        Set<Id> hierarchyL1Set = l1ToTarget.keySet();
        Set<Id> matchingL1s = new Set<Id>();
        Set<Id> nonMatchingL1s = new Set<Id>();
        
        for (Id l1Id : assignedL1Set) {
            if (hierarchyL1Set.contains(l1Id)) {
                matchingL1s.add(l1Id);
            } else {
                nonMatchingL1s.add(l1Id);
            }
        }
        
        System.debug('Matching L1s: ' + matchingL1s);
        System.debug('Non-matching L1s (Hierarchy Changed): ' + nonMatchingL1s);
        
        Set<Id> supervisorChangedL1s = new Set<Id>();
        List<User_Hierarchy_Management__c> recordsToReset = new List<User_Hierarchy_Management__c>();
        
        for (User_Hierarchy_Management__c rec : l1Records) {
            // Detect supervisor change only once
            if (/*matchingL1s.contains(rec.User__c) &&*/
                rec.Supervisor__c != rec.Previous_Supervisor__c &&
                rec.Previous_Supervisor__c != null) {
                    
                    supervisorChangedL1s.add(rec.User__c);
                    
                    // Reset Previous_Supervisor__c to the new one after handling
                    User_Hierarchy_Management__c resetRec = new User_Hierarchy_Management__c(
                        Id = rec.Id,
                        Previous_Supervisor__c = rec.Supervisor__c
                    );
                    recordsToReset.add(resetRec);
                }
        }
        
        System.debug('Supervisor Changed L1s: ' + supervisorChangedL1s);
        
        // Step 5: Prepare unassign list
        List<Application__c> unassignList = new List<Application__c>();
        
        for (Application__c app : appsToCheck) {
            
            // ⚠️ Case 0: L1’s district is NOT in selectedDistricts → Unassign all under him
            if (matchingL1s.contains(app.Assigned_To__c) && app != null && 
                app.Class_Twelve_Exam_Centre_District__c != null &&
                !selectedDistricts.contains(app.Class_Twelve_Exam_Centre_District__c)) {
                    app.Assigned_To__c = null;
                    unassignList.add(app);
                    continue; // move to next app after unassigning
                }

             // Case 1: Matching but supervisor changed
             if (supervisorChangedL1s.contains(app.Assigned_To__c)) {
                app.Assigned_To__c = null;
                unassignList.add(app);
            }
            // Case 2: Non-matching L1s (no longer in hierarchy)
            else if (nonMatchingL1s.contains(app.Assigned_To__c) &&
                (app.Application_Internal_Status__c == 'On hold'  || app.Application_Internal_Status__c == 'To Be Reviewed' ||
                      app.Application_Internal_Status__c == 'Submitted')) {
                    
                    app.Assigned_To__c = null;
                    unassignList.add(app);
                }
            // Case 3: Matching L1s with status 'To Be Reviewed' or 'Submitted'
            else if (matchingL1s.contains(app.Assigned_To__c) &&
                     (app.Application_Internal_Status__c == 'To Be Reviewed' ||
                      app.Application_Internal_Status__c == 'Submitted')) {
                          
                          app.Assigned_To__c = null;
                          unassignList.add(app);
                      }
        }
        System.debug('unassignList'+ unassignList);
        System.debug('Unassign List Size: ' + unassignList.size());
        System.debug('Unassign Application Ids: ' + new Map<Id, Application__c>(unassignList).keySet());

        // Update applications
        if (!unassignList.isEmpty()) {
            update unassignList;
            System.debug('Unassigned ' + unassignList.size() + ' applications (hierarchy/supervisor change).');
        } else {
            System.debug('No applications required unassignment.');
        }
        
        // Reset Previous_Supervisor__c after handling supervisor change
        if (!recordsToReset.isEmpty()) {
            update recordsToReset;
            System.debug('Reset Previous_Supervisor__c for ' + recordsToReset.size() + ' L1 records.');
        }

        // ==============================
        //  ASSIGNMENT PROCESS
        // ==============================

        List<Application__c> applicationsToUpdate = new List<Application__c>();

        for (String district : selectedDistricts) {
            List<Application__c> apps = [
                SELECT Id, Assigned_To__c, L1_User__c
                FROM Application__c
                WHERE Class_Twelve_Exam_Centre_District__c = :district
                AND Scholarship_Round__c = :scholarshipRoundId
                AND Assigned_To__c = NULL
                AND (Application_Internal_Status__c = 'Submitted'
                     OR Application_Internal_Status__c = 'To be Reviewed'
                     OR Application_Internal_Status__c = 'On hold')
                ORDER BY CreatedDate ASC
            ];

            if (apps.isEmpty()) continue;

            // Find L2s responsible for this district
            List<Id> l2ForDistrict = new List<Id>();
            for (Id l2Id : relevantL2Ids) {
                if (l2ToDistricts.get(l2Id).contains(district.toUpperCase())) {
                    l2ForDistrict.add(l2Id);
                }
            }

            // Gather all L1s under these L2s
            List<Id> allL1ForDistrict = new List<Id>();
            for (Id l2Id : l2ForDistrict) {
                if (l2ToL1List.containsKey(l2Id)) {
                    allL1ForDistrict.addAll(l2ToL1List.get(l2Id));
                }
            }

            if (allL1ForDistrict.isEmpty()) continue;


        // Step 4: Get existing assigned count per L1
        Map<Id, Integer> existingAssignments = new Map<Id, Integer>();
        for (AggregateResult ar : [
            SELECT Assigned_To__c assignedId, COUNT(Id) cnt
            FROM Application__c
            WHERE Scholarship_Round__c = :scholarshipRoundId
            AND Assigned_To__c IN :allL1ForDistrict
            GROUP BY Assigned_To__c
        ]) { existingAssignments.put((Id) ar.get('assignedId'), (Integer) ar.get('cnt'));
        }

        // Step 5: Initialize L1 assigned count starting from existing assignments
        Map<Id, Integer> l1AssignedCount = new Map<Id, Integer>();
        for (Id l1Id : allL1ForDistrict) {
           /* Integer alreadyAssigned = existingAssignments.containsKey(l1Id) ? existingAssignments.get(l1Id) : 0;*/
            Integer alreadyAssigned = 0;
            l1AssignedCount.put(l1Id, alreadyAssigned);
        }

            // Round-robin assignment
            Integer appIndex = 0;
            while (appIndex < apps.size()) {
                Boolean assignedThisRound = false;
                for (Id l1Id : allL1ForDistrict) {
                    Integer target = l1ToTarget.get(l1Id);
                    Integer assigned = l1AssignedCount.get(l1Id);
                    if (assigned < target) {
                        Application__c app = apps[appIndex];
                        app.Assigned_To__c = l1Id;
                        app.L1_User__c = l1Id;
                        app.Application_Internal_Status__c = 'To Be Reviewed';
                        applicationsToUpdate.add(app);
                        l1AssignedCount.put(l1Id, assigned + 1);
                        appIndex++;
                        assignedThisRound = true;
                        if (appIndex >= apps.size()) break;
                    }
                }
                if (!assignedThisRound) break;
            }
        }

        // Final update
        if (!applicationsToUpdate.isEmpty()) {
            List<Database.SaveResult> saveResults = Database.update(applicationsToUpdate, false);
            Integer successCount = 0;
            for (Database.SaveResult sr : saveResults) { if (sr.isSuccess()) successCount++;
            } return 'Assigned ' + successCount + ' applications successfully.';
        } else {
            return 'No applications assigned.';
        } } catch (Exception e) {
        System.debug('Error assigning applications: ' + e.getMessage() + '\n' + e.getStackTraceString()); throw new AuraHandledException('Error assigning applications: ' + e.getMessage());
    }
}

 @AuraEnabled
    public static void updateDistrictPriority(List<Map<String, Object>> updates) {
        try {
            // ✅ Null / empty check
            if (updates == null || updates.isEmpty()) {
                throw new AuraHandledException('No updates received from client.');
            }

            System.debug('🔹 RAW UPDATES: ' + JSON.serialize(updates));

            List<zone_district__c> recordsToUpdate = new List<zone_district__c>();

            for (Map<String, Object> item : updates) {
                String districtId = (String)item.get('districtId');
                Boolean isPrioritized = (Boolean)item.get('isPrioritized');

                if (String.isNotBlank(districtId)) {
                    recordsToUpdate.add(new zone_district__c(
                        Id = districtId,
                        Is_Prioritized_District__c = isPrioritized
                    ));
                }
            }

            System.debug('🔹 RECORDS TO UPDATE: ' + recordsToUpdate);

            if (recordsToUpdate.isEmpty()) { throw new AuraHandledException('No valid district IDs found to update.');
            }

            update recordsToUpdate;
            System.debug('✅ Successfully updated ' + recordsToUpdate.size() + ' records.');
        } catch (Exception e) {
            System.debug('❌ Exception: ' + e.getMessage());
            throw new AuraHandledException('Failed to update priority: ' + e.getMessage());
        }
    }
}