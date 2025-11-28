@isTest
public class APFS_ScholarshipControllerTest {

    // Helper method to create a test Scholarship, Edition, and Round
    private static void createTestData() {
        // Create a test Scholarship
        // 
        Integer currentYear = Date.today().year();
        String nextYear = String.valueOf(currentYear + 1);
        String thirdYear = String.valueOf(currentYear + 2);
        
        Scholarship__c testScholarship = new Scholarship__c(
        Scholarship_Name__c = 'Test Scholarship',
        Is_Active__c = true
        );
        insert testScholarship;

        // Create a test Edition for the Scholarship
        Scholarship_Edition__c testEdition = new Scholarship_Edition__c(
            Scholarship__c = testScholarship.Id,
            Number_Of_Installments_Per_Year__c = 12, // Example value, adjust as per your schema
            Total_Amount_Per_Installment__c = 1000.00,
            	Year__c=nextYear,
            Is_Active_Edition__c = true
            // Use another writable field for the name or leave it if it’s not required
           // Description__c = '2024 Edition' // Assuming Description__c is a writable field
        );
        insert testEdition;

        // Create a test Round for the Edition
        Scholarship_Round__c testRound = new Scholarship_Round__c(
            Scholarship_Edition__c = testEdition.Id,
            Is_Active_Round__c = true,
            Round_End_Date__c = Date.today().addDays(30),
            Round_Type__c = 'Regular',
            Round_Number__c = 1
            // Use another writable field if necessary
        );
        insert testRound;
    }

    // Test method for getActiveScholarships
    @isTest
    static void testGetActiveScholarships() {
        // Create test data
        createTestData();

        // Test the getActiveScholarships method
        Test.startTest();
        List<Map<String, Object>> scholarships = APFS_ScholarshipController.getActiveScholarships();
        Test.stopTest();

        // Verify the results
        System.assertNotEquals(null, scholarships, 'Scholarships list should not be null');
        System.assertEquals(1, scholarships.size(), 'There should be one active scholarship with an active edition and round');

        Map<String, Object> scholarship = scholarships[0];
        System.assertEquals('Test Scholarship', scholarship.get('scholarshipName'), 'Scholarship name should match');
        // Note: Adjust as needed based on actual fields returned
        System.assertNotEquals(null, scholarship.get('editionId'), 'Edition ID should not be null');
        System.assertNotEquals(null, scholarship.get('roundId'), 'Round ID should not be null');
        System.assertEquals('Regular', scholarship.get('roundType'), 'Round type should match');
        System.assertNotEquals(null, scholarship.get('roundEndDate'), 'Round end date should not be null');
        System.assertEquals(1, scholarship.get('roundNumber'), 'Round number should match');
    }
}