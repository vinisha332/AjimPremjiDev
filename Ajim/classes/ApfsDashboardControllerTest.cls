@IsTest
private class ApfsDashboardControllerTest {

    // -------------------------------------------------------------
    // helper: creates a user
    // -------------------------------------------------------------
    private static User newUser(String alias, Id pid) {
        return new User(
            Alias = alias,
            Email = alias + '@test.com',
            EmailEncodingKey='UTF-8',
            LastName='LN',
            LanguageLocaleKey='en_US',
            LocaleSidKey='en_US',
            ProfileId=pid,
            TimeZoneSidKey='Asia/Kolkata',
            UserName=alias + DateTime.now().getTime() + '@test.com'
        );
    }

    // -------------------------------------------------------------
    // FULL test data
    // -------------------------------------------------------------
    private static Map<String,Id> buildData() {

        Map<String,Id> mapIds = new Map<String,Id>();

        Profile p = [SELECT Id FROM Profile LIMIT 1];

        User L1 = newUser('L1U',p.Id);
        User L2 = newUser('L2U',p.Id);
        User L3 = newUser('L3U',p.Id);
        insert new List<User>{L1,L2,L3};

        mapIds.put('L1',L1.Id);
        mapIds.put('L2',L2.Id);
        mapIds.put('L3',L3.Id);

        insert new User_Hierarchy_Management__c(User__c=L1.Id,Hierarchy_Level__c='L1',Supervisor__c=L2.Id);
        insert new User_Hierarchy_Management__c(User__c=L2.Id,Hierarchy_Level__c='L2',Supervisor__c=L3.Id);
        insert new User_Hierarchy_Management__c(User__c=L3.Id,Hierarchy_Level__c='L3');

        insert new Zone_District__c(Name='PUNE',State__c='MH');
        insert new Zone_District__c(Name='MUMBAI',State__c='MH');

        Contact c = new Contact(FirstName='F',LastName='L');
        insert c;

        Scholarship__c s = new Scholarship__c(Scholarship_Name__c='SCH');
        insert s;

        Scholarship_Edition__c ed =
            new Scholarship_Edition__c(Scholarship__c=s.Id,Year__c='2025',Is_Active_Edition__c=true,
                                       Number_Of_Installments_Per_Year__c=1,Total_Amount_Per_Installment__c=1000);
        insert ed;

        Scholarship_Round__c rd =
            new Scholarship_Round__c(Scholarship_Edition__c=ed.Id,Round_Number__c=1,
                                     Round_Type__c='Regular',Is_Active_Round__c=true,
                                     Round_End_Date__c = Date.today().addDays(30));
        insert rd;

        // L1 app
        Application__c a1 = new Application__c(
            Contact__c=c.Id,
            Scholarship_Round__c=rd.Id,
            Application_Internal_Status__c='To Be Reviewed',
            Application_External_Status__c='Submitted',
            Assigned_To__c=L1.Id,
            L1_User__c=L1.Id,
            Total_Processing_Time_Minutes__c=5,
            Total_Elapsed_Time_Minutes__c=10
        );

        // L2 app
        Application__c a2 = new Application__c(
            Contact__c=c.Id,
            Scholarship_Round__c=rd.Id,
            Application_Internal_Status__c='L1 Verification Cleared',
            Application_External_Status__c='Submitted',
            Assigned_To__c=L2.Id,
            L2_User__c=L2.Id,
            L2_Total_Processing_Time__c=5,
            L2_Total_Elapsed_Time__c=10
        );

        // L3 app
        Application__c a3 = new Application__c(
            Contact__c=c.Id,
            Scholarship_Round__c=rd.Id,
            Application_Internal_Status__c='L2 Verification Cleared',
            Application_External_Status__c='Submitted',
            Assigned_To__c=L3.Id,
            L3_User__c=L3.Id,
            L3_Total_Processing_Time__c=5,
            L3_Total_Elapsed_Time__c=10
        );

        insert new List<Application__c>{a1,a2,a3};

        mapIds.put('A1',a1.Id);
        mapIds.put('A2',a2.Id);
        mapIds.put('A3',a3.Id);

        // Comments to cover all branches
        insert new Application_Status_Comment__c(
            Application__c=a1.Id,Hierarchy_Level__c='L1',
            Application_Internal_Status__c='L1 Verification Cleared',
            Comment__c='PRIMARY',Comment_Date__c=Date.today()
        );

        insert new Application_Status_Comment__c(
            Application__c=a1.Id,Hierarchy_Level__c='L1',
            Application_Internal_Status__c='On Hold',
            On_Hold_Reason__c='Low resolution document',Comment_Date__c=Date.today().addDays(-1)
        );

        insert new Application_Status_Comment__c(
            Application__c=a1.Id,Hierarchy_Level__c='L1',
            Application_Internal_Status__c='L1 Escalated',
            Escalated_Reason__c='SUSPICIOUS DOCUMENT',Comment_Date__c=Date.today().addDays(-2)
        );

        insert new Application_Status_Comment__c(
            Application__c=a1.Id,Hierarchy_Level__c='L1',
            Application_Internal_Status__c='Not Selected',
            Rejected_Reason__c='Inadequate documents'
        );

        insert new User_Target__c(User__c=L1.Id,Date__c=Date.today(),Target__c=5);
        insert new User_Target__c(User__c=L2.Id,Date__c=Date.today(),Target__c=10);
        insert new User_Target__c(User__c=L3.Id,Date__c=Date.today(),Target__c=15);

        return mapIds;
    }


    @IsTest
    static void test_Full() {

        Map<String,Id> ids = buildData();

        // -----------------------------------------------------------------
        // L1
        // -----------------------------------------------------------------
        System.runAs(new User(Id = ids.get('L1'))) {

            // getUniqueStates
            ApfsDashboardController.getUniqueStates(new List<String>{'PUNE','MUMBAI'});
            try { ApfsDashboardController.getUniqueStates(new List<String>{}); }
            catch (Exception e) {}

            // getApplications
            ApfsDashboardController.getApplications('L1','unprocessed','L1');
            ApfsDashboardController.getApplications('L1','totalAssigned','L1');

            try { ApfsDashboardController.getApplications('Bad','unprocessed','L1'); }
            catch (Exception e) {}

            try { ApfsDashboardController.getApplications('L1','Bad','L1'); }
            catch (Exception e) {}

            // getDashboardDetails
            ApfsDashboardController.getDashboardDetails();

            // getApplicationDetails full coverage
            ApfsDashboardController.getApplicationDetails('vcL1','L1');
            ApfsDashboardController.getApplicationDetails('notSelected','L1');
            ApfsDashboardController.getApplicationDetails('onHold','L1');
            ApfsDashboardController.getApplicationDetails('escalateL1','L1');

            // invalid
            System.assertEquals(0,
                ApfsDashboardController.getApplicationDetails('invalid','invalid').size()
            );

            // daily targets
            ApfsDashboardController.getDailyTargetsByUser(
                ids.get('L1'), Date.today().addDays(-3), Date.today()
            );

            // performance
            ApfsDashboardController.getPerformanceMetrics(null);

            // workload
            ApfsDashboardController.getDailyWorkload(
                ids.get('L1'), Date.today().addDays(-5), Date.today()
            );
        }

        // -----------------------------------------------------------------
        // L2
        // -----------------------------------------------------------------
        System.runAs(new User(Id = ids.get('L2'))) {
            ApfsDashboardController.getDashboardDetails();
            ApfsDashboardController.getPerformanceMetrics(null);
            ApfsDashboardController.getDailyTargetsByUser(
                ids.get('L2'), Date.today().addDays(-3), Date.today()
            );
        }

        // -----------------------------------------------------------------
        // L3
        // -----------------------------------------------------------------
        System.runAs(new User(Id = ids.get('L3'))) {
            ApfsDashboardController.getDashboardDetails();
            ApfsDashboardController.getPerformanceMetrics(null);
            ApfsDashboardController.getDailyTargetsByUser(
                ids.get('L3'), Date.today().addDays(-3), Date.today()
            );
        }
    }
}