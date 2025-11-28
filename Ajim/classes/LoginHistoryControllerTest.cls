@IsTest
public class LoginHistoryControllerTest {

    @IsTest
    static void testGetLoginHistories_AllRecords() {
        
        Test.startTest();
        LoginHistoryController.HistoryResponse resp = LoginHistoryController.getLoginHistories(
            String.valueOf(Date.today()),
            String.valueOf(Date.today()),
            'AllRecords',
            'Telangana',
            10,
            1,
            'LoginTime',
            'DESC'
        );
        Test.stopTest();
    }

    @IsTest
    static void testGetLoginHistories_UniqueRecords() {
        Test.startTest();
        LoginHistoryController.HistoryResponse resp = LoginHistoryController.getLoginHistories(
            String.valueOf(Date.today()),
            String.valueOf(Date.today()),
            'UniqueRecords',
            'Telangana',
            5,
            1,
            'LoginTime',
            'ASC'
        );
        Test.stopTest();
    }

    @IsTest
    static void testInvalidInputs() {
        Boolean caught = false;
        try {
            Test.startTest();
            LoginHistoryController.getLoginHistories(
                String.valueOf(Date.today()), 
                String.valueOf(Date.today()),
                'AllRecords',
                'All',
                0,
                1,
                'LoginTime',
                'DESC'
            );
            Test.stopTest();
        } catch (AuraHandledException e) {
            caught = true;
        }

    }

    @IsTest
    static void testStartExportInTestContext() {
        Test.startTest();
        Id result = LoginHistoryController.startExport(
            String.valueOf(Date.today().addDays(-1)),
            String.valueOf(Date.today()),
            'AllRecords',
            'All'
        );
        Test.stopTest();

    }

    @IsTest
    static void testBatchExecution() {
        Date startDate = Date.today();
        Date endDate = Date.today();
        LoginHistoryExportBatch batch = new LoginHistoryExportBatch(startDate, endDate, 'All', 'Telangana');

        Test.startTest();
        Database.executeBatch(batch, 200);
        Test.stopTest();
    }

    @IsTest
    static void testBatchUniqueRecordsPath() {
        Date startDate = Date.today();
        Date endDate = Date.today();
        LoginHistoryExportBatch batch = new LoginHistoryExportBatch(startDate, endDate, 'UniqueRecords', 'Telangana');

        Test.startTest();
        Database.executeBatch(batch, 200);
        Test.stopTest();
    }

    @IsTest
    static void testGetAvailableStates() {
        Test.startTest();
        List<String> states = LoginHistoryController.getAvailableStates();
        Test.stopTest();

    }
}