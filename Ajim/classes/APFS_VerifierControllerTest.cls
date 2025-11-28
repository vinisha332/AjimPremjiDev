@isTest
private class APFS_VerifierControllerTest {

    // Helper: create Scholarship_Round__c (and Scholarship / Scholarship_Edition if needed) and return Id.
    // Returns null if Scholarship_Round__c does not exist in this org.
    private static Id createScholarshipRoundIfNeeded() {
        if (!Schema.getGlobalDescribe().containsKey('Scholarship_Round__c')) {
            return null;
        }

        // If one already exists, use it
        List<Scholarship_Round__c> existing = [SELECT Id FROM Scholarship_Round__c LIMIT 1];
        if (!existing.isEmpty()) return existing[0].Id;

        Id scholarshipId;
        Id editionId;

        // Create Scholarship__c if the object exists
        if (Schema.getGlobalDescribe().containsKey('Scholarship__c')) {
            Scholarship__c sch = new Scholarship__c();
            Map<String, Schema.SObjectField> sf = Schema.sObjectType.Scholarship__c.fields.getMap();
            if (sf.containsKey('Scholarship_Name__c') && sf.get('Scholarship_Name__c').getDescribe().isCreateable()) {
                sch.put('Scholarship_Name__c', 'UT Scholarship');
            } else if (sf.containsKey('Name') && sf.get('Name').getDescribe().isCreateable()) {
                sch.put('Name', 'UT Scholarship');
            }
            try {
                insert sch;
                scholarshipId = sch.Id;
            } catch (Exception e) {
                // continue, maybe not required
                scholarshipId = null;
                System.debug('createScholarshipRoundIfNeeded: Scholarship insert failed: ' + e.getMessage());
            }
        }

        // Create Scholarship_Edition__c if exists
        if (Schema.getGlobalDescribe().containsKey('Scholarship_Edition__c')) {
            Scholarship_Edition__c ed = new Scholarship_Edition__c();
            Map<String, Schema.SObjectField> ef = Schema.sObjectType.Scholarship_Edition__c.fields.getMap();
            if (ef.containsKey('Scholarship__c') && ef.get('Scholarship__c').getDescribe().isCreateable() && scholarshipId != null) ed.put('Scholarship__c', scholarshipId);
            if (ef.containsKey('Total_Amount_Per_Installment__c') && ef.get('Total_Amount_Per_Installment__c').getDescribe().isCreateable()) ed.put('Total_Amount_Per_Installment__c', 1000);
            if (ef.containsKey('Number_Of_Installments_Per_Year__c') && ef.get('Number_Of_Installments_Per_Year__c').getDescribe().isCreateable()) ed.put('Number_Of_Installments_Per_Year__c', 1);
            if (ef.containsKey('Year__c') && ef.get('Year__c').getDescribe().isCreateable()) ed.put('Year__c', '2025');
            try {
                insert ed;
                editionId = ed.Id;
            } catch (Exception ex) {
                editionId = null;
                System.debug('createScholarshipRoundIfNeeded: Scholarship_Edition insert failed: ' + ex.getMessage());
            }
        }

        // Create Scholarship_Round__c with safe fields
        Scholarship_Round__c round = new Scholarship_Round__c();
        Map<String, Schema.SObjectField> rf = Schema.sObjectType.Scholarship_Round__c.fields.getMap();
        if (rf.containsKey('Is_Active_Round__c') && rf.get('Is_Active_Round__c').getDescribe().isCreateable()) round.put('Is_Active_Round__c', true);
        if (rf.containsKey('Round_End_Date__c') && rf.get('Round_End_Date__c').getDescribe().isCreateable()) round.put('Round_End_Date__c', Date.today().addDays(30));
        if (rf.containsKey('Round_Type__c') && rf.get('Round_Type__c').getDescribe().isCreateable()) round.put('Round_Type__c', 'Regular');
        if (rf.containsKey('Round_Number__c') && rf.get('Round_Number__c').getDescribe().isCreateable()) round.put('Round_Number__c', 1);
        if (rf.containsKey('Scholarship_Edition__c') && rf.get('Scholarship_Edition__c').getDescribe().isCreateable() && editionId != null) round.put('Scholarship_Edition__c', editionId);

        try {
            insert round;
            return round.Id;
        } catch (Exception e) {
            // try minimal fallback using Name if createable
            try {
                Scholarship_Round__c r2 = new Scholarship_Round__c();
                if (rf.containsKey('Name') && rf.get('Name').getDescribe().isCreateable()) r2.put('Name', 'UT Round Fallback');
                insert r2;
                return r2.Id;
            } catch (Exception nested) {
                System.debug('createScholarshipRoundIfNeeded: fallback insert failed: ' + nested.getMessage());
                return null;
            }
        }
    }

    // Helper: create Application__c with Contact__c and Scholarship_Round__c (if present) and return it
    private static Application__c createApplication(Id contactId, Id scholarshipRoundId) {
        Application__c app = new Application__c();
        Map<String, Schema.SObjectField> af = Schema.sObjectType.Application__c.fields.getMap();

        if (af.containsKey('Contact__c') && af.get('Contact__c').getDescribe().isCreateable()) app.put('Contact__c', contactId);
        if (scholarshipRoundId != null && af.containsKey('Scholarship_Round__c') && af.get('Scholarship_Round__c').getDescribe().isCreateable()) app.put('Scholarship_Round__c', scholarshipRoundId);
        if (af.containsKey('Application_External_Status__c') && af.get('Application_External_Status__c').getDescribe().isCreateable()) app.put('Application_External_Status__c', 'Submitted');
        if (af.containsKey('Application_Internal_Status__c') && af.get('Application_Internal_Status__c').getDescribe().isCreateable()) app.put('Application_Internal_Status__c', 'Submitted');

        insert app;
        return app;
    }

    // Helper: create ContentVersion attached to contact (FirstPublishLocationId) and optionally set Application__c
    private static ContentVersion createContentVersion(Id contactId, Id applicationId, String title, String docType) {
        ContentVersion cv = new ContentVersion(
            Title = title,
            PathOnClient = title + '.pdf',
            VersionData = Blob.valueOf('TestContent-' + title),
            Applicant_Document_Type__c = docType,
            Applicant_Document_Status__c = 'Rejected',
            FirstPublishLocationId = contactId
        );
        if (applicationId != null && Schema.sObjectType.ContentVersion.fields.getMap().containsKey('Application__c')) {
            cv.put('Application__c', applicationId);
        }
        insert cv;

        cv = [SELECT Id, ContentDocumentId, VersionData, Title, Applicant_Document_Type__c, Applicant_Document_Status__c, Application_Document_Comment__c, PathOnClient, L1_Comment__c, L2_Comment__c, L3_Comment__c
              FROM ContentVersion WHERE Id = :cv.Id LIMIT 1];
        return cv;
    }

    // ---------- Tests ----------

    @isTest
    static void testGetDocumentByType_ClassTwelve_Success() {
        // Arrange
        Account acct = new Account(Name = 'AcctClass12'); insert acct;
        Contact c = new Contact(FirstName='CT', LastName='User', AccountId = acct.Id); insert c;

        // Ensure scholarship round exists if required
        Id roundId = createScholarshipRoundIfNeeded();
        if (Schema.getGlobalDescribe().containsKey('Scholarship_Round__c')) {
            System.assertNotEquals(null, roundId, 'Scholarship_Round__c is required by org; helper must create one for tests to run');
        }

        Application__c app = createApplication(c.Id, roundId);

        ContentVersion cv = createContentVersion(c.Id, app.Id, 'CV_Class12', 'Class Twelve Marks Card');

        // Act
        Test.startTest();
            APFS_VerifierController.ContentVersionDataWrapper res = APFS_VerifierController.getDocumentByType(app.Id, 'Class Twelve Marks Card');
        Test.stopTest();

        // Assert
        System.assertNotEquals(null, res, 'Result wrapper should not be null');
        System.assertEquals(cv.Id, res.Id, 'Expected returned ContentVersion Id');
        System.assertEquals('Class Twelve Marks Card', res.docType);
        System.assertNotEquals(null, res.encodedVersionData);
    }

    @isTest
    static void testGetDocumentByType_BonafideFallbackToFeeReceipt() {
        // Arrange
        Account acct = new Account(Name='AcctBF'); insert acct;
        Contact c = new Contact(FirstName='BF', LastName='User', AccountId = acct.Id); insert c;

        Id roundId = createScholarshipRoundIfNeeded();
        if (Schema.getGlobalDescribe().containsKey('Scholarship_Round__c')) {
            System.assertNotEquals(null, roundId);
        }

        Application__c app = createApplication(c.Id, roundId);

        // Only create College Fee Receipt (no Bonafide)
        ContentVersion fee = createContentVersion(c.Id, app.Id, 'CV_Fee', 'College Fee Receipt');

        // Act
        Test.startTest();
            APFS_VerifierController.ContentVersionDataWrapper res = APFS_VerifierController.getDocumentByType(app.Id, 'Bonafide Certificate');
        Test.stopTest();

        // Assert fallback to fee
        System.assertNotEquals(null, res, 'Wrapper should not be null');
        System.assertEquals(fee.Id, res.Id, 'Should return fee receipt when bonafide missing');
        System.assertEquals('College Fee Receipt', res.docType);
    }

    @isTest
    static void testGetDocumentByType_NoContentDocumentLinks_ReturnsEmptyWrapper() {
        // Arrange: new contact + application but no ContentVersions created
        Account a = new Account(Name='NoDocsAccount'); insert a;
        Contact c = new Contact(FirstName='NoDocs', LastName='User', AccountId = a.Id); insert c;

        Id roundId = createScholarshipRoundIfNeeded();
        if (Schema.getGlobalDescribe().containsKey('Scholarship_Round__c')) {
            System.assertNotEquals(null, roundId);
        }

        Application__c app = createApplication(c.Id, roundId);

        // Ensure no ContentDocumentLinks exist for this contact (best-effort)
        try { delete [SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :c.Id]; } catch (Exception ex) { /* ignore */ }

        // Act
        Test.startTest();
            APFS_VerifierController.ContentVersionDataWrapper res = APFS_VerifierController.getDocumentByType(app.Id, 'Class Twelve Marks Card');
        Test.stopTest();

        // Assert empty wrapper
        System.assertNotEquals(null, res, 'Wrapper should be returned even when no docs');
        System.assertEquals(null, res.Id);
        System.assertEquals(null, res.encodedVersionData);
        System.assertEquals(null, res.docType);
    }

    @isTest
    static void testGetDocumentByType_NoContact_ThrowsAPFSCustomException() {
        // We cannot reliably insert Application__c with Contact__c = null in orgs that enforce Contact__c.
        // Instead pass a non-existent but well-formed Id to trigger the controller's exception path.
        // Use an sObject Id prefix that's not Application__c; controller query will throw "SObject row was not found" then be wrapped.
        // Use a valid 15/18-char Id format that is unlikely to exist.
        String nonExistentAppId = 'a00' + '000000000000000'; // deliberately invalid prefix, guarantees row-not-found or query exception

        Test.startTest();
            try {
                APFS_VerifierController.getDocumentByType(nonExistentAppId, 'Class Twelve Marks Card');
                System.assert(false, 'Expected APFS_CustomException');
            } catch (APFS_CustomException ex) {
                System.assertNotEquals(null, ex.getMessage());
            }
        Test.stopTest();
    }

    @isTest
    static void testGetDocumentByType_InvalidApplicationId_ThrowsAPFSCustomException() {
        Test.startTest();
            try {
                APFS_VerifierController.getDocumentByType('InvalidId', 'Class Twelve Marks Card');
                System.assert(false, 'Expected APFS_CustomException for invalid id format');
            } catch (APFS_CustomException ex) {
                System.assertNotEquals(null, ex.getMessage());
            }
        Test.stopTest();
    }
}