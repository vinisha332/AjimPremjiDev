@isTest
private class APFS_OfferCreationBatchControllerTest {

    @isTest
    static void testBatchExecution() {
        Account acc = new Account(Name = 'testPortalOffer');
        insert acc;

        Contact con = new Contact(
            FirstName = 'Test',
            LastName = 'ContactOffer',
            Email = 'testcontactoffer@example.com',
            MobilePhone = '9053456789',
            AccountId = acc.Id
        );
        insert con;

        Scholarship__c scholarship = new Scholarship__c(Scholarship_Name__c = 'Test Scholarship Offer');
        insert scholarship;

        Scholarship_Edition__c activeEdition = new Scholarship_Edition__c(
            Scholarship__c = scholarship.Id,
            Total_Amount_Per_Installment__c = 300000,
            Number_Of_Installments_Per_Year__c = 3,
            Year__c = '2024',
            Is_Active_Edition__c = true,
            Offer_Start_Month__c = 'January'
        );
        insert activeEdition;

        Scholarship_Round__c scholarRound = new Scholarship_Round__c(
            Is_Active_Round__c = true,
            Round_End_Date__c = Date.today().addDays(30),
            Round_Type__c = 'Regular',
            Round_Number__c = 1,
            Scholarship_Edition__c = activeEdition.Id
        );
        insert scholarRound;
        Application__c application1 = new Application__c(
            Contact__c = con.Id,
            Scholarship_Round__c = scholarRound.Id,
            Application_External_Status__c = 'Draft',
            Submission_Date__c = DateTime.now()
        );
        insert application1;

        Application__c application = new Application__c(
            Contact__c = con.Id,
            Scholarship_Round__c = scholarRound.Id,
            Application_External_Status__c = 'Draft',
            Submission_Date__c = DateTime.now(),
            Parent_Renewal_Application__c = application1.Id 
        );
        insert application;

        Offer__c activeOffer = new Offer__c(
            Number_Of_Installments_Per_Year__c = 3, 
            Scholarship_Amount_Per_Installment__c = 30000
        );
        insert activeOffer;

        Application_Offer_Relation__c applicationOfferRelation = new Application_Offer_Relation__c(
            Application__c = application.Id,
            Offer__c = activeOffer.Id
        );
        insert applicationOfferRelation;

        Admission__c testAdmission = new Admission__c(
                Contact__c = con.Id,
                Application__c = application.Id,
                Course_Type__c = 'Undergraduate Degree',
                Course_Year_Of_Studying__c = '2',
                Course_Start_Date__c = '2020-08-01',
                College_Student_Id__c = 'ST123456',
                Accommodation_Type__c = 'Hostel',
                Course_Duration_In_Years__c = '4',
                Year_Of_Admission__c = '2022',
                Is_Active__c = true,
                Name_Of_The_Institute__c = 'Test Institute',
                Institute_State__c = 'Test State',
                Institute_District__c = 'Test District',
                Course_Name__c = 'Engineering'
            );
            insert testAdmission;

        // Prepare a list of applications for the batch input
        List<Application__c> applications = [SELECT Id FROM Application__c WHERE Id = :application.Id];

        // Execute the batch process
        Test.startTest();
        APFS_OfferCreationBatchController batch = new APFS_OfferCreationBatchController(applications);
        Database.executeBatch(batch);
        Test.stopTest();

    }
}