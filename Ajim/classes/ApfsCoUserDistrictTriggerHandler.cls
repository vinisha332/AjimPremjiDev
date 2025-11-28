public class ApfsCoUserDistrictTriggerHandler {
    
    /**
     * Enforces district uniqueness across users sharing the same Profile and handles 
     * application reassignment for the removed district.
     */
    public static void enforceDistrictUniqueness(List<User> newUsers, Map<Id, User> oldMap) {
        
        // Map to store User Ids and the specific Districts (lowercase) that were removed from them
        Map<Id, Set<String>> userToRemovedDistricts = new Map<Id, Set<String>>();
        
        Id l1ProfileId;
        try {
            l1ProfileId = [
                SELECT Id 
                FROM Profile 
                WHERE Name = 'SST L1 Profile'
                LIMIT 1
            ].Id;
        } catch (Exception e) {
            // If the profile doesn't exist, we simply skip L1-specific logic
            l1ProfileId = null;
        }
        List<Id> l1UsersWhoChangedProfile = new List<Id>();

        // --- Step 1: Find users who got NEW districts ---
        List<User> changedUsers = new List<User>();
        Map<Id, Set<String>> userToAddedDistricts = new Map<Id, Set<String>>();
        Map<Id, Id> userIdToProfileId = new Map<Id, Id>();

        for (User u : newUsers) {
            User old = oldMap.get(u.Id);
            if (old == null) continue;
            
               if (l1ProfileId != null && old.ProfileId == l1ProfileId && u.ProfileId != l1ProfileId) {
                l1UsersWhoChangedProfile.add(u.Id);
            }

            if (u.Assigned_District__c != old.Assigned_District__c && u.ProfileId != null) {
                // IMPORTANT: Normalize case to lowercase for consistent processing
                String newDistrictField = String.isNotBlank(u.Assigned_District__c) ? u.Assigned_District__c.toLowerCase() : '';
                String oldDistrictField = String.isNotBlank(old.Assigned_District__c) ? old.Assigned_District__c.toLowerCase() : '';

                Set<String> oldDistricts = parseDistricts(oldDistrictField);
                Set<String> newDistricts = parseDistricts(newDistrictField);
                
                Set<String> added = new Set<String>(newDistricts);
                added.removeAll(oldDistricts);
                
                if (!added.isEmpty()) {
                    changedUsers.add(u);
                    userToAddedDistricts.put(u.Id, added);
                    userIdToProfileId.put(u.Id, u.ProfileId);
                }
            }
        }
        
          if (!l1UsersWhoChangedProfile.isEmpty()) {
            clearL1Assignments(l1UsersWhoChangedProfile);
        }

        if (changedUsers.isEmpty()) return;

        // --- Step 2: Group by Profile ---
        Map<Id, Set<Id>> profileToUserIds = new Map<Id, Set<Id>>();
        Map<Id, Set<String>> profileToNewDistricts = new Map<Id, Set<String>>();

        for (User u : changedUsers) {
            Id profileId = userIdToProfileId.get(u.Id);
            if (!profileToUserIds.containsKey(profileId)) {
                profileToUserIds.put(profileId, new Set<Id>());
                profileToNewDistricts.put(profileId, new Set<String>());
            }
            profileToUserIds.get(profileId).add(u.Id);
            profileToNewDistricts.get(profileId).addAll(userToAddedDistricts.get(u.Id));
        }

        // --- Step 3: Fetch ALL users per profile ---
        List<User> allProfileUsers = [
            SELECT Id, ProfileId, Assigned_District__c
            FROM User
            WHERE ProfileId IN :profileToUserIds.keySet()
        ];

        // --- Step 4: Process each user to remove the conflicting districts and track removals ---
        List<User> usersToUpdate = new List<User>();

        for (User u : allProfileUsers) {
            Id profileId = u.ProfileId;
            
            if (!profileToNewDistricts.containsKey(profileId)) continue;
            if (profileToUserIds.get(profileId).contains(u.Id)) continue; // Protected user (the one who just got the district)

            String currentDistrictField = String.isNotBlank(u.Assigned_District__c) ? u.Assigned_District__c.toLowerCase() : '';
            Set<String> currentDistricts = parseDistricts(currentDistrictField);
            
            if (currentDistricts.isEmpty()) continue;

            Set<String> districtsToRemove = new Set<String>();
            for (String protectedDistrict : profileToNewDistricts.get(profileId)) {
                if (currentDistricts.contains(protectedDistrict)) { 
                    districtsToRemove.add(protectedDistrict);
                }
            }

            if (districtsToRemove.isEmpty()) continue;

            // TRACKING: Record which user loses which district
            userToRemovedDistricts.put(u.Id, districtsToRemove);

            // Remove conflicting districts
            currentDistricts.removeAll(districtsToRemove);
            
            // Reconstruct the field value (in lowercase)
            List<String> remaining = new List<String>(currentDistricts);
            remaining.sort();
            String newValue = String.join(remaining, ';');

            if (newValue != currentDistrictField) { 
                usersToUpdate.add(new User(
                    Id = u.Id,
                    Assigned_District__c = newValue 
                ));
            }
        }

        // --- Step 5: Update users with error logging and trigger application reassignment ---
        if (!usersToUpdate.isEmpty()) {
            List<Database.SaveResult> results = Database.update(usersToUpdate, false);
            
            for (Integer i = 0; i < results.size(); i++) {
                if (results[i].isSuccess()) {
                    Id userId = usersToUpdate[i].Id;
                    
                    if (userToRemovedDistricts.containsKey(userId)) {
                        Set<String> removedDistricts = userToRemovedDistricts.get(userId);
                        
                        // Async call to handle Application__c DML and reassignment
                        reassignApplications(userId, new List<String>(removedDistricts));
                    }
                } else {
                    System.debug(LoggingLevel.ERROR, 
                        'District cleanup failed for User: ' + usersToUpdate[i].Id + 
                        ' | Error: ' + results[i].getErrors()
                    );
                }
            }
        }
    }

    // ---------------------------------------------------------------------
    // APPLICATION REASSIGNMENT LOGIC (MUST BE @FUTURE)
    // ---------------------------------------------------------------------

    /**
     * Reassigns Application__c records when a user loses assignment to a district.
     * This must be run as @future to prevent mixed DML and manage limits.
     * * @param removedUserId The ID of the user who lost the district assignment.
     * @param removedDistricts A list of districts (lowercase) that were removed.
     */
    @future
    private static void reassignApplications(Id removedUserId, List<String> removedDistricts) {
        if (removedDistricts.isEmpty()) return;

        // 1. Get the removed user's profile ID and Name
        User removedUser;
        for (User u : [SELECT Id, ProfileId, Profile.Name FROM User WHERE Id = :removedUserId LIMIT 1]) {
            removedUser = u;
        }

        if (removedUser == null) return;

        // 2. Find the NEW user(s) who now own these districts (by profile)
        Set<Id> profileIds = new Set<Id>{removedUser.ProfileId};

        Map<String, Id> districtToNewUserId = new Map<String, Id>();
        // Query users in the same profile who are active and hold the relevant districts
        for (User u : [SELECT Id, Assigned_District__c FROM User WHERE ProfileId IN :profileIds AND IsActive = true]) {
            String districtField = String.isNotBlank(u.Assigned_District__c) ? u.Assigned_District__c.toLowerCase() : '';
            
            for (String district : parseDistricts(districtField)) {
                // Only consider the districts we are trying to reassign
                if (removedDistricts.contains(district)) {
                    districtToNewUserId.put(district, u.Id);
                }
            }
        }

        // 3. Query all Application__c records that need reassignment
        // ... (Query logic remains the same) ...
        List<String> districtConditions = new List<String>();
        for (String district : removedDistricts) {
            districtConditions.add('Class_Twelve_Exam_Centre_District__c = \'' + String.escapeSingleQuotes(district) + '\'');
        }
        
        String whereClause = String.join(districtConditions, ' OR ');
        
        List<Application__c> appsToUpdate = Database.query(
            'SELECT Id, Class_Twelve_Exam_Centre_District__c, Assigned_To__c, L2_User__c, L3_User__c ' +
            'FROM Application__c ' +
            'WHERE Assigned_To__c = :removedUserId AND (' + whereClause + ')'
        );

        // 4. Reassign and update the records
        List<Application__c> appsToReassign = new List<Application__c>();

        // Get the Profile Name of the removed user for conditional assignment
        String removedUserProfileName = removedUser.Profile.Name;

        for (Application__c app : appsToUpdate) {
            String appDistrict = String.isNotBlank(app.Class_Twelve_Exam_Centre_District__c) ? app.Class_Twelve_Exam_Centre_District__c.toLowerCase() : '';
            Id newAssigneeId = districtToNewUserId.get(appDistrict);

            if (newAssigneeId != null) {
                app.Assigned_To__c = newAssigneeId; 
                
                // If the removed user was an L2 Profile, reassign the L2_User__c field
                if (removedUserProfileName == 'SST L2 Profile') {
                    app.L2_User__c = newAssigneeId;
                    // L3 field remains unchanged for L2 users
                } 
                // If the removed user was an L3 Profile, reassign the L3_User__c field
                else if (removedUserProfileName == 'SST L3 Profile') {
                    app.L3_User__c = newAssigneeId;
                    // L2 field remains unchanged for L3 users
                } 

                appsToReassign.add(app);
            }
        }

        // 5. Perform the update
        if (!appsToReassign.isEmpty()) {
            Database.update(appsToReassign, false);
        }
    }
    
    // ---------------------------------------------------------------------
    // NEW: CLEAR ASSIGNMENTS WHEN USER LEAVES SST L1 PROFILE
    // ---------------------------------------------------------------------
    /**
     * When a user moves away from SST L1 Profile to any other profile,
     * all Application__c records assigned to that user should have Assigned_To__c = null.
     */
    @future
    private static void clearL1Assignments(List<Id> userIds) {
        if (userIds == null || userIds.isEmpty()) return;

        List<Application__c> apps = [
            SELECT Id, Assigned_To__c
            FROM Application__c
            WHERE Assigned_To__c IN :userIds
        ];

        if (apps.isEmpty()) return;

        for (Application__c app : apps) {
            app.Assigned_To__c = null;
        }

        Database.update(apps, false);
    }

    // ---------------------------------------------------------------------
    // HELPER METHOD
    // ---------------------------------------------------------------------

    /**
     * Helper: Safely parse a semi-colon delimited string (like "A;B;C") into a Set of strings.
     * The input string is expected to be already case-normalized (e.g., lowercase) by the caller.
     */
    public static Set<String> parseDistricts(String field) {
        Set<String> result = new Set<String>();
        if (String.isBlank(field)) return result;
        
        for (String s : field.split(';', -1)) {
            String clean = s.trim();
            if (String.isNotBlank(clean)) {
                result.add(clean);
            }
        }
        return result;
    }
}