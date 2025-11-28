public without sharing class APFSCoEntityBController {
    
        /**
     * @description Fetches active scholarship details including editions and rounds.
     * @return List<Map<String, Object>> A list of active scholarships with their details.
     * @throws APFS_CustomException If an error occurs during query execution.
     */
    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getActiveScholarshipDetails(String scholarshipName) {
        List<Map<String, Object>> scholarshipDetails = new List<Map<String, Object>>();
    
         try {
             
        // Query to fetch active scholarships with their active editions and rounds
        List<Scholarship__c> scholarships = [
            SELECT Id, Name, Scholarship_Name__c, Is_Active__c,
                (SELECT Id, Name, Is_Active_Edition__c,Year__c,
                    (SELECT Id, Name, Is_Active_Round__c,Round_Number__c FROM Scholarship_Rounds__r WHERE Is_Active_Round__c = true)
                FROM Scholarship_Editions__r WHERE Is_Active_Edition__c = true)
            FROM Scholarship__c 
            WHERE Scholarship_Name__c = :scholarshipName AND Is_Active__c = true
        ]; 

        for (Scholarship__c scholarship : scholarships) {
            for (Scholarship_Edition__c edition : scholarship.Scholarship_Editions__r) {
                for (Scholarship_Round__c round : edition.Scholarship_Rounds__r) {
                    Map<String, Object> details = new Map<String, Object>();
                    details.put('scholarshipId', scholarship.Id);  // Add scholarship ID
                    details.put('scholarshipName', scholarship.Scholarship_Name__c);
                    details.put('scholarshipIsActive', scholarship.Is_Active__c);
                    details.put('editionId', edition.Id);  // Add edition ID
                    details.put('editionName', edition.Name);
                    details.put('editionYear', edition.Year__c);
                    details.put('editionIsActive', edition.Is_Active_Edition__c);
                    details.put('roundId', round.Id);  // Add round ID
                    details.put('roundName', round.Name);
                    details.put('roundNumber',round.Round_Number__c);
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
    
    
    @AuraEnabled(cacheable=true)
    public static List<String> getStates() {
        List<String> states = new List<String>();
        for (AggregateResult ar : [
            SELECT State__c s
            FROM Zone_District__c
            WHERE State__c != null
            GROUP BY State__c
            ORDER BY State__c
        ]) {
            states.add((String) ar.get('s'));
        }
        return states;
    }

    // District names for a given State
    @AuraEnabled(cacheable=true)
    public static List<String> getDistrictsByState(String stateName) {
        if (String.isBlank(stateName)) return new List<String>();
        List<String> districts = new List<String>();
        for (Zone_District__c zd : [
            SELECT Name
            FROM Zone_District__c
            WHERE State__c = :stateName
            ORDER BY Name
        ]) {
            districts.add(zd.Name);
        }
        return districts;
    }
    
    @AuraEnabled(cacheable=true)
    public static List<User> getActiveL4Users() {
        return [
            SELECT Id, Name
            FROM User
            WHERE IsActive = true
              AND Profile.Name = 'SST L4 Profile'
            ORDER BY Name
            LIMIT 2000
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<User> getActiveSubordinates(Id supervisorId) {
        if (supervisorId == null) {
            return new List<User>();
        }

        // Get unique subordinate User Ids from the hierarchy object
        Set<Id> subIds = new Set<Id>();
        for (User_Hierarchy_Management__c rel : [
            SELECT user__c, user__r.IsActive
            FROM User_Hierarchy_Management__c
            WHERE Supervisor__c = :supervisorId
              AND Active__c = true
              AND user__r.IsActive = true
            LIMIT 5000
        ]) {
            if (rel.user__c != null) {
                subIds.add(rel.user__c);
            }
        }

        if (subIds.isEmpty()) {
            return new List<User>();
        }

        // Return active Users only
        return [
            SELECT Id, Name
            FROM User
            WHERE Id IN :subIds
              AND IsActive = true
            ORDER BY Name
        ];
    }
    
@AuraEnabled
public static void saveDistrictAssignments(List<Map<String, String>> assignments, Id scholarshipRoundId) {
    if (assignments == null || assignments.isEmpty()) {
        return;
    }
    
    if (scholarshipRoundId == null) { throw new AuraHandledException('Scholarship Round ID is required.');
    }

    // Step 1: Collect all NEW district assignments (L2, L3, L4 users)
    Map<Id, Set<String>> userToNewDistricts = new Map<Id, Set<String>>();

    for (Map<String, String> assign : assignments) {
        String district = assign.get('districtName');
        if (String.isBlank(district)) { continue; // Skip if no district
        }
        district = district.trim();

        // Helper lambda-style (inner method not allowed, so inline)
        List<String> userIdFields = new List<String>{'l4UserId', 'l3UserId', 'l2UserId'};
        for (String field : userIdFields) {
            String userIdStr = assign.get(field);
            if (String.isNotBlank(userIdStr)) {
                Id userId = null;
                try {
                    userId = Id.valueOf(userIdStr.trim()); } catch (Exception e) {
                    // Invalid ID format — skip silently or log?
                    continue;
                }

                if (!userToNewDistricts.containsKey(userId)) {
                    userToNewDistricts.put(userId, new Set<String>());
                }
                userToNewDistricts.get(userId).add(district);
            }
        }
    }

    if (userToNewDistricts.isEmpty()) { return;
    }

    // Step 2: Query existing users with their current Assigned_District__c
    List<User> usersToUpdate = [
        SELECT Id, Assigned_District__c 
        FROM User 
        WHERE Id IN :userToNewDistricts.keySet()
    ];

    List<User> usersToSave = new List<User>();

    for (User u : usersToUpdate) {
        // Get new districts for this user
        Set<String> newDistricts = userToNewDistricts.get(u.Id);
        if (newDistricts == null || newDistricts.isEmpty()) { continue;
        }

        // Parse existing districts (handle both "A; B; C" and "A;B;C")
        Set<String> existingDistricts = new Set<String>();
        if (String.isNotBlank(u.Assigned_District__c)) {
            // Split by semicolon (with or without space)
            List<String> parts = u.Assigned_District__c.split(';', -1);
            for (String part : parts) {
                String cleaned = part.trim();
                if (String.isNotBlank(cleaned)) {
                    existingDistricts.add(cleaned);
                }
            }
        }

        // Merge: Keep old + add new
        Set<String> allDistricts = new Set<String>(existingDistricts);
        allDistricts.addAll(newDistricts);

        // Convert to sorted list and join with consistent format: "A; B; C"
        List<String> sortedDistricts = new List<String>(allDistricts);
        sortedDistricts.sort();

        String newValue = String.join(sortedDistricts, ';');

        // Only update if changed
        if (newValue != u.Assigned_District__c) {
            u.Assigned_District__c = newValue;
            usersToSave.add(u);
        }
    }

    // Step 3: Save with full error context
    if (!usersToSave.isEmpty()) {
        List<Database.SaveResult> results = Database.update(usersToSave, false); // Allow partial success
        
        List<String> errors = new List<String>();
        for (Integer i = 0; i < results.size(); i++) {
            if (!results[i].isSuccess()) {
                String errMsg = 'User ID: ' + usersToSave[i].Id + ' - ';
                for (Database.Error err : results[i].getErrors()) {
                    errMsg += err.getStatusCode() + ': ' + err.getMessage() + '; ';
                }
 				errors.add(errMsg);
            }
        }

        if (!errors.isEmpty()) { String fullError = 'Failed to update some users:\n' + String.join(errors, '\n'); throw new AuraHandledException(fullError);
        }
    }
}
@AuraEnabled(cacheable=false)
public static List<Map<String, Object>> getExistingAssignments(Id scholarshipRoundId, String state) {
    List<Map<String, Object>> result = new List<Map<String, Object>>();

    // 1) Get districts (build normalized lookup)
    // NEW: norm -> canonical name
    Map<String, String> normToCanon = new Map<String, String>();
    for (Zone_District__c zd : [
        SELECT Name
        FROM Zone_District__c
        WHERE State__c = :state
    ]) {
        if (zd.Name == null) continue;
        String canon = zd.Name.trim();
        String norm  = canon.toLowerCase();
        normToCanon.put(norm, canon);
    }
    if (normToCanon.isEmpty()) return result;

    // We'll use canonical names as keys for rendering & sorting
    Set<String> canonicalDistricts = new Set<String>(normToCanon.values());

    // 2) Get ALL L4 users
    List<User> l4Users = [
        SELECT Id, Name, Assigned_District__c, Profile.Name
        FROM User
        WHERE Profile.Name = 'SST L4 Profile' AND IsActive = true
    ];
    Set<Id> l4Ids = new Map<Id, User>(l4Users).keySet();

    // 3) Get ALL L3 users (direct reports to L4)
    List<User_Hierarchy_Management__c> l3Records = [
        SELECT user__c, user__r.Name, user__r.Assigned_District__c
        FROM User_Hierarchy_Management__c
        WHERE Supervisor__c IN :l4Ids
          AND Active__c = true
          AND user__r.IsActive = true
    ];
    Set<Id> l3UserIds = new Set<Id>();
    for (User_Hierarchy_Management__c rel : l3Records) l3UserIds.add(rel.user__c);

    // 4) Get ALL L2 users (reports to L3)
    List<User_Hierarchy_Management__c> l2Records = [
        SELECT user__c, user__r.Name, user__r.Assigned_District__c, Supervisor__c
        FROM User_Hierarchy_Management__c
        WHERE Supervisor__c IN :l3UserIds
          AND Active__c = true
          AND user__r.IsActive = true
    ];
    Map<Id, Id>   l3ToL2Map = new Map<Id, Id>();
    Map<Id, User> l2UserMap = new Map<Id, User>();
    for (User_Hierarchy_Management__c rel : l2Records) {
        l3ToL2Map.put(rel.Supervisor__c, rel.user__c);
        l2UserMap.put(rel.user__c, rel.user__r);
    }

    // 5) Master user map
    Map<Id, User> allUsersMap = new Map<Id, User>();
    allUsersMap.putAll(l4Users);
    for (User_Hierarchy_Management__c rel : l3Records) allUsersMap.put(rel.user__c, rel.user__r);
    allUsersMap.putAll(l2UserMap);

    // 6) District map (keyed by canonical district name)
    Map<String, Map<String, String>> districtMap = new Map<String, Map<String, String>>();
    for (String canon : canonicalDistricts) {
        districtMap.put(canon, new Map<String, String>{
            'l4Id' => '', 'l4Name' => '',
            'l3Id' => '', 'l3Name' => '',
            'l2Id' => '', 'l2Name' => ''
        });
    }

    // 7) Parse Assigned_District__c (case-insensitive + comma/semicolon)
    // NEW: split on commas or semicolons, trim, lowercase, map via normToCanon
// 7) Parse Assigned_District__c - CORRECT WAY (supports multiple L2s per L3)
for (User u : allUsersMap.values()) {
    if (String.isBlank(u.Assigned_District__c)) continue;

    // Split on semicolon OR comma, with optional spaces
    List<String> rawDistricts = u.Assigned_District__c.split('[;,]\\s*');
    
    for (String raw : rawDistricts) {
        String norm = raw.trim().toLowerCase();
        if (String.isBlank(norm) || !normToCanon.containsKey(norm)) continue;

        String canon = normToCanon.get(norm);
        if (!districtMap.containsKey(canon)) continue;

        Map<String, String> slot = districtMap.get(canon);

        // === L4: First one wins (as per your business rule) ===
        if (l4Ids.contains(u.Id) && String.isBlank(slot.get('l4Id'))) {
            slot.put('l4Id', u.Id);
            slot.put('l4Name', u.Name);
        }

        // === L3: First one wins ===
        if (l3UserIds.contains(u.Id) && String.isBlank(slot.get('l3Id'))) {
            slot.put('l3Id', u.Id);
            slot.put('l3Name', u.Name);
        }

        // === L2: First one wins — BUT ONLY IF L2 HAS THE DISTRICT THEMSELVES ===
        if (l2UserMap.containsKey(u.Id) && String.isBlank(slot.get('l2Id'))) {
            slot.put('l2Id', u.Id);
            slot.put('l2Name', u.Name);
        }
    }
}
    // 8) Build result (sorted by canonical name)
    Integer slNo = 1;
    List<String> sorted = new List<String>(canonicalDistricts);
    sorted.sort();

    for (String district : sorted) {
        Map<String, String> u = districtMap.get(district);
        result.add(new Map<String, Object>{
            'id' => 'row_' + slNo,
            'slNo' => slNo++,
            'districtName' => district,
            'l4UserId' => u.get('l4Id') != null ? u.get('l4Id') : '',
            'l4UserName' => u.get('l4Name') != null ? u.get('l4Name') : '',
            'l3UserId' => u.get('l3Id') != null ? u.get('l3Id') : '',
            'l3UserName' => u.get('l3Name') != null ? u.get('l3Name') : '',
            'l2UserId' => u.get('l2Id') != null ? u.get('l2Id') : '',
            'l2UserName' => u.get('l2Name') != null ? u.get('l2Name') : '',
            'l3Options' => new List<Object>(),
            'l2Options' => new List<Object>(),
            'l3Disabled' => String.isBlank(u.get('l4Id')),
            'l2Disabled' => true
        });
    }

    return result;
}
   
    private static String appendDistrict(String current, String newDist) {
        if (String.isBlank(current)) return newDist;
        List<String> parts = current.split(';');
        if (parts.contains(newDist)) return current;
        return current + ';' + newDist;
    }

    // Helper: merge without duplicates
    private static String mergeDistricts(String oldVal, String newVal) {
        if (String.isBlank(oldVal)) return newVal;
        if (String.isBlank(newVal)) return oldVal;

        Set<String> all = new Set<String>();
        all.addAll(oldVal.split(';'));
        all.addAll(newVal.split(';'));
        all.remove(null);
        all.remove('');
        return String.join(new List<String>(all), ';');
    }
    
    

	
}