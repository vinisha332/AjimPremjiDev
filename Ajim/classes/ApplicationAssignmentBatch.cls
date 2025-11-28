global class ApplicationAssignmentBatch implements Database.Batchable<SObject>, Database.Stateful {

    private String scholarshipRoundId;
    private Integer BufferPercentage;
    private Set<String> selectedDistricts = new Set<String>();
    private Boolean flushesDone = false;

    private Integer totalFirstFlushUnassigned = 0;
    private Integer totalSecondFlushUnassigned = 0;

    global ApplicationAssignmentBatch() {
        try {
            BufferPercentage = Integer.valueOf(System.Label.Buffer_Traget_for_Assignment);
        } catch (Exception e) {
            BufferPercentage = 0;
            System.debug('Buffer percentage label not set. Defaulting to 0.');
        }
    }

    public class DistrictWrapper implements Comparable {
        public String districtName;
        public Integer appCount;

        public DistrictWrapper(String districtName, Integer appCount) {
            this.districtName = districtName;
            this.appCount = appCount;
        }

        public Integer compareTo(Object compareTo) {
            DistrictWrapper other = (DistrictWrapper) compareTo;
            return other.appCount - this.appCount; // Descending order
        }
    }

    global Database.QueryLocator start(Database.BatchableContext bc) {
        System.debug('Batch started: Fetching active scholarship round...');
        Scholarship__c sch = [
            SELECT Id,
                (SELECT Id,
                        (SELECT Id FROM Scholarship_Rounds__r WHERE Is_Active_Round__c = true)
                 FROM Scholarship_Editions__r WHERE Is_Active_Edition__c = true)
            FROM Scholarship__c
            WHERE Is_Active__c = true
            LIMIT 1
        ];
        if (sch.Scholarship_Editions__r.isEmpty() ||
            sch.Scholarship_Editions__r[0].Scholarship_Rounds__r.isEmpty()) {
            throw new CustomException('No active scholarship round found.');
        }
        scholarshipRoundId = sch.Scholarship_Editions__r[0].Scholarship_Rounds__r[0].Id;
        System.debug('Active scholarship round Id: ' + scholarshipRoundId);

        // Load prioritized districts
        for (Zone_District__c zd : [SELECT Name FROM Zone_District__c WHERE Is_Prioritized_District__c = true]) {
            selectedDistricts.add(zd.Name.trim().toUpperCase());
        }
        System.debug('Prioritized districts: ' + selectedDistricts);

        // Return active L3 users
        System.debug('Fetching active SST L3 users for assignment...');
        return Database.getQueryLocator([
            SELECT Id, Assigned_District__c
            FROM User
            WHERE Profile.Name = 'SST L3 Profile'
            AND IsActive = true
        ]);
    }

    global void execute(Database.BatchableContext bc, List<User> l3Users) {
        System.debug('Executing batch for L3 users. Total L3s: ' + l3Users.size());

        if (!flushesDone) {
            System.debug('Performing flushes...');
            performFirstFlush();
            performSecondFlush();
            flushesDone = true;
        }

        for (User l3 : l3Users) {
            System.debug('Processing L3 user: ' + l3.Id + ' | Districts: ' + l3.Assigned_District__c);
            processL3User(l3);
        }
    }

    global void finish(Database.BatchableContext bc) {
        System.debug('Batch complete: ScholarshipRound=' + scholarshipRoundId);
        System.debug('Flush1 unassigned=' + totalFirstFlushUnassigned +
                     ', Flush2 unassigned=' + totalSecondFlushUnassigned);
    }

    private void performFirstFlush() {
        System.debug('Performing first flush: unassigning unworked applications globally...');
        List<Application__c> unassignList = [
            SELECT Id FROM Application__c
            WHERE Assigned_To__r.Profile.Name = 'SST L1 Profile'
            AND Application_Internal_Status__c IN ('To be Reviewed', 'Submitted')
            AND Assigned_To__c != null
        ];
        System.debug('Applications to unassign in Flush1: ' + unassignList.size());

        for (Application__c a : unassignList) {
            a.Assigned_To__c = null;
        }

        if (!unassignList.isEmpty()) {
            Database.update(unassignList, false);
            totalFirstFlushUnassigned += unassignList.size();
        }
    }

    private void performSecondFlush() {
        System.debug('Performing second flush: unassigning due to supervisor/district mismatch...');
        List<User_Hierarchy_Management__c> hier = [
            SELECT User__c, Supervisor__c, Previous_Supervisor__c,
                   Supervisor__r.Assigned_District__c
            FROM User_Hierarchy_Management__c
            WHERE Active__c = true
            AND User__r.Profile.Name = 'SST L1 Profile'
        ];

        Map<Id, Set<String>> l1ToSupDist = new Map<Id, Set<String>>();
        for (User_Hierarchy_Management__c rec : hier) {
            Set<String> d = new Set<String>();
            if (rec.Supervisor__r?.Assigned_District__c != null) {
                for (String s : rec.Supervisor__r.Assigned_District__c.split(';'))
                    d.add(s.trim().toUpperCase());
            }
            l1ToSupDist.put(rec.User__c, d);
        }

        List<Application__c> toCheck = [
            SELECT Id, Assigned_To__c, Contact__r.Class_Twelve_Exam_Centre_District__c
            FROM Application__c
            WHERE Assigned_To__c IN :l1ToSupDist.keySet()
            AND Application_Internal_Status__c IN ('To be Reviewed','On hold')
        ];

        List<Application__c> toUnassign = new List<Application__c>();
        for (Application__c app : toCheck) {
            String appDist = app.Contact__r?.Class_Twelve_Exam_Centre_District__c;
            if (!l1ToSupDist.containsKey(app.Assigned_To__c)
                || !l1ToSupDist.get(app.Assigned_To__c).contains(appDist)) {
                toUnassign.add(new Application__c(Id = app.Id, Assigned_To__c = null));
            }
        }

        System.debug('Applications to unassign in Flush2: ' + toUnassign.size());
        if (!toUnassign.isEmpty()) {
            Database.update(toUnassign, false);
            totalSecondFlushUnassigned += toUnassign.size();
        }
    }

    private void processL3User(User l3) {
        System.debug('Processing assignments for L3 user: ' + l3.Id);

        // 1️⃣ Gather L2s under this L3
        List<User_Hierarchy_Management__c> l2s = [
            SELECT User__c, User__r.Assigned_District__c
            FROM User_Hierarchy_Management__c
            WHERE Supervisor__c = :l3.Id AND Active__c = true
        ];

        Map<Id, List<String>> l2ToDistricts = new Map<Id, List<String>>();
        for (User_Hierarchy_Management__c l2 : l2s) {
            if (String.isNotBlank(l2.User__r.Assigned_District__c)) {
                List<String> listD = new List<String>();
                for (String d : l2.User__r.Assigned_District__c.split(';')) {
                    listD.add(d.trim().toUpperCase());
                }
                l2ToDistricts.put(l2.User__c, listD);
            }
        }

        // 2️⃣ Identify relevant L2s
        Set<Id> relevantL2Ids = new Set<Id>();
        for (Id l2Id : l2ToDistricts.keySet()) {
            for (String district : l2ToDistricts.get(l2Id)) {
                if (selectedDistricts.contains(district)) relevantL2Ids.add(l2Id);
            }
        }
        System.debug('Relevant L2s for L3 ' + l3.Id + ': ' + relevantL2Ids);
        if (relevantL2Ids.isEmpty()) return;

        // 3️⃣ Gather L1s under relevant L2s
        List<User_Hierarchy_Management__c> l1s = [
            SELECT User__c, Supervisor__c, User__r.Weekly_Target_For_Assignment__c
            FROM User_Hierarchy_Management__c
            WHERE Supervisor__c IN :relevantL2Ids AND Active__c = true
            ORDER BY User__r.Name
        ];

        Map<Id, Integer> l1ToTarget = new Map<Id, Integer>();
        Map<Id, Id> l1ToL2 = new Map<Id, Id>();
        Map<Id, Integer> assignedCount = new Map<Id, Integer>();

        for (User_Hierarchy_Management__c l1 : l1s) {
            Decimal base = l1.User__r.Weekly_Target_For_Assignment__c == null ? 0 :
                           l1.User__r.Weekly_Target_For_Assignment__c;
            Decimal buff = base + (base * BufferPercentage) / 100;
            Integer target = Integer.valueOf(Math.floor(buff));

            l1ToTarget.put(l1.User__c, target);
            l1ToL2.put(l1.User__c, l1.Supervisor__c);
            assignedCount.put(l1.User__c, 0);

            System.debug('L1: ' + l1.User__c + ' | Target with buffer: ' + target);
        }

        // 4️⃣ Determine application count per prioritized district
        Map<String, Integer> districtToAppCount = new Map<String, Integer>();
        for (String district : selectedDistricts) {
            Integer appCount = [
                SELECT COUNT()
                FROM Application__c
                WHERE Contact__r.Class_Twelve_Exam_Centre_District__c = :district
                AND Scholarship_Round__c = :scholarshipRoundId
                AND Assigned_To__c = null
                // 🔹 Include 'Submitted' status as well
                AND Application_Internal_Status__c IN ('On hold', 'To be Reviewed', 'Submitted')
            ];
            districtToAppCount.put(district, appCount);
        }
        System.debug('Applications per prioritized district: ' + districtToAppCount);

        // 5️⃣ Sort districts by busiest first
        List<DistrictWrapper> districtList = new List<DistrictWrapper>();
        for (String district : districtToAppCount.keySet()) {
            districtList.add(new DistrictWrapper(district, districtToAppCount.get(district)));
        }
        districtList.sort();

        // 6️⃣ Assignment logic
        for (DistrictWrapper dw : districtList) {
            System.debug('Processing district: ' + dw.districtName + ' | App Count: ' + dw.appCount);
            if (dw.appCount == 0) continue;

            // Step 1: Find L2s for this district
            List<Id> l2ForDistrict = new List<Id>();
            for (Id l2Id : relevantL2Ids) {
                if (l2ToDistricts.get(l2Id).contains(dw.districtName)) l2ForDistrict.add(l2Id);
            }

            // Step 2: Find L1s for this district
            List<Id> l1ForDistrict = new List<Id>();
            for (Id l2Id : l2ForDistrict) {
                for (Id l1Id : l1ToL2.keySet()) {
                    if (l1ToL2.get(l1Id) == l2Id) l1ForDistrict.add(l1Id);
                }
            }
            System.debug('L1s available for district ' + dw.districtName + ': ' + l1ForDistrict);
            if (l1ForDistrict.isEmpty()) continue;

            // Step 3: Fetch unassigned applications (Now includes 'Submitted')
            List<Application__c> apps = [
                SELECT Id, Application_Internal_Status__c, CreatedDate,
                       (SELECT Id FROM Bank_Document_Checks__r WHERE Extracted_Bank_Status__c != 'TRANSACTION APPROVED')
                FROM Application__c
                WHERE Contact__r.Class_Twelve_Exam_Centre_District__c = :dw.districtName
                AND Scholarship_Round__c = :scholarshipRoundId
                AND Assigned_To__c = null
                AND Application_Internal_Status__c IN ('On hold', 'To be Reviewed', 'Submitted')
            ];

            // ✅ Sort manually using comparator (On hold > To be Reviewed > Submitted, then by CreatedDate)
            apps.sort(new ApplicationComparator());

            // Step 4: Filter valid applications
            List<Application__c> validApps = new List<Application__c>();
            for (Application__c app : apps) {
                if (app.Bank_Document_Checks__r == null || app.Bank_Document_Checks__r.isEmpty()) validApps.add(app);
            }
            System.debug('Valid applications to assign in district ' + dw.districtName + ': ' + validApps.size());
            if (validApps.isEmpty()) continue;

            // Step 5: Round-robin assignment
            Integer idx = 0;
            while (idx < validApps.size()) {
                Boolean assignedInThisRound = false;

                for (Id l1 : l1ForDistrict) {
                    if (assignedCount.get(l1) < l1ToTarget.get(l1)) {
                        validApps[idx].Assigned_To__c = l1;
                        // ✅ Update status only if current status is 'Submitted'
                        if (validApps[idx].Application_Internal_Status__c == 'Submitted') {
                            validApps[idx].Application_Internal_Status__c = 'To Be Reviewed';
                        }
                        validApps[idx].L1_User__c = l1;
                        assignedCount.put(l1, assignedCount.get(l1) + 1);
                        idx++;
                        assignedInThisRound = true;
                        if (idx >= validApps.size()) break;
                    }
                }

                if (!assignedInThisRound) {
                    System.debug('All L1s for district ' + dw.districtName + ' have reached their targets.');
                    break;
                }
            }

            System.debug('Assigned counts after district ' + dw.districtName + ': ' + assignedCount);

            if (!validApps.isEmpty()) {
                Database.update(validApps, false);
            }
        }
    }

    // ✅ Custom Comparator Class for Sorting Applications
    public class ApplicationComparator implements Comparator<Application__c> {
        public Integer compare(Application__c a, Application__c b) {
            Integer orderA = getOrder(a.Application_Internal_Status__c);
            Integer orderB = getOrder(b.Application_Internal_Status__c);
            Integer diff = orderA - orderB;
            if (diff != 0) return diff;
            return (a.CreatedDate == b.CreatedDate) ? 0 :
                   (a.CreatedDate < b.CreatedDate ? -1 : 1);
        }

        private Integer getOrder(String status) {
            if (status == 'On hold') return 1;
            if (status == 'To be Reviewed') return 2;
            if (status == 'Submitted') return 3;
            return 4;
        }
    }

    public class CustomException extends Exception {}
}