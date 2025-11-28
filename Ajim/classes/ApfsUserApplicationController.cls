public with sharing class ApfsUserApplicationController {    
    @AuraEnabled(cacheable=true)
    public static Id getCurrentUserSupervisorId() {
        List<User_Hierarchy_Management__c> mappings = [
            SELECT Supervisor__c
            FROM User_Hierarchy_Management__c
            WHERE User__c = :UserInfo.getUserId()
            LIMIT 1
        ];
    
        return (mappings.isEmpty() ? null : mappings[0].Supervisor__c);
    }

    @AuraEnabled(cacheable=true)
    public static Id getCurrentSupervisorByDistrict(String applicationId, String profileName) {
        try {
            // Fetch the Application record
            Application__c app = [
                SELECT Id, Name, Class_Twelve_Exam_Centre_District__c 
                FROM Application__c 
                WHERE Id = :applicationId 
                LIMIT 1
            ];

            if (app == null || String.isBlank(app.Class_Twelve_Exam_Centre_District__c)) { throw new AuraHandledException('Application or District not found.');
            }

            // Determine the next level profile name based on current profile
            String nextProfile = '';
            if (profileName == 'SST L1 Profile') { nextProfile = 'SST L2 Profile';
            } else if (profileName == 'SST L2 Profile') {
                nextProfile = 'SST L3 Profile';
            } else if (profileName == 'SST L3 Profile') { nextProfile = 'SST L4 Profile';
            } else { throw new AuraHandledException('Invalid profile name provided.');
            }

            // Query users with the next-level profile
            List<User> supervisors = [
                SELECT Id, Name, Assigned_District__c 
                FROM User 
                WHERE Profile.Name = :nextProfile
            ];

            // Match district from Assigned_District__c (semicolon separated)
            for (User u : supervisors) {
                if (u.Assigned_District__c != null) {
                    List<String> districts = u.Assigned_District__c.split(';');
                    for (String dist : districts) {
                        if (dist.trim().equalsIgnoreCase(app.Class_Twelve_Exam_Centre_District__c.trim())) { return u.Id;
                        }
                    }
                }
            }

            // If no match found
            return null;

        } catch (Exception e) {   throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled(cacheable=true)
public static String getDistrictByUser() {
    List<User_Hierarchy_Management__c> mappings = [
        SELECT Supervisor__r.Assigned_District__c
        FROM User_Hierarchy_Management__c
        WHERE User__c = :UserInfo.getUserId()
        LIMIT 1
    ];
    
    return (mappings.isEmpty() ? null : mappings[0].Supervisor__r.Assigned_District__c);
}

}