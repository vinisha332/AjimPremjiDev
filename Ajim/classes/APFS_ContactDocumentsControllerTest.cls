@isTest
private class APFS_ContactDocumentsControllerTest {

    // ---------- Helpers ----------
    private static void safePut(SObject sobj, String fieldApiName, Object value) {
        Map<String, Schema.SObjectField> fm = sobj.getSObjectType().getDescribe().fields.getMap();
        if (fm.containsKey(fieldApiName) && fm.get(fieldApiName).getDescribe().isCreateable()) {
            try { sobj.put(fieldApiName, value); } catch (Exception e) { /* ignore */ }
        }
    }

    private static String getActivePicklistValue(String sObjectApiName, String fieldApiName, String preferredValue) {
        Map<String, Schema.SObjectType> gd = Schema.getGlobalDescribe();
        if (!gd.containsKey(sObjectApiName)) return null;
        Schema.DescribeSObjectResult dsr = gd.get(sObjectApiName).getDescribe();
        Map<String, Schema.SObjectField> fm = dsr.fields.getMap();
        if (!fm.containsKey(fieldApiName)) return null;
        Schema.DescribeFieldResult fdr = fm.get(fieldApiName).getDescribe();
        // Try preferred first
        if (preferredValue != null) {
            for (Schema.PicklistEntry pe : fdr.getPicklistValues()) {
                if (pe.isActive() && pe.getValue() == preferredValue) return preferredValue;
            }
        }
        // fallback to first active
        for (Schema.PicklistEntry pe : fdr.getPicklistValues()) {
            if (pe.isActive()) return pe.getValue();
        }
        return null;
    }

    private static Id ensureScholarshipRound() {
        if (!Schema.getGlobalDescribe().containsKey('Scholarship_Round__c')) return null;
        List<Scholarship_Round__c> exist = [SELECT Id FROM Scholarship_Round__c LIMIT 1];
        if (!exist.isEmpty()) return exist[0].Id;
        Id schId = null;
        Id edId = null;
        try {
            if (Schema.getGlobalDescribe().containsKey('Scholarship__c')) {
                Scholarship__c s = new Scholarship__c();
                safePut(s, 'Scholarship_Name__c', 'UT Scholarship');
                insert s;
                schId = s.Id;
            }
            if (Schema.getGlobalDescribe().containsKey('Scholarship_Edition__c')) {
                Scholarship_Edition__c ed = new Scholarship_Edition__c();
                safePut(ed, 'Scholarship__c', schId);
                safePut(ed, 'Total_Amount_Per_Installment__c', 1000);
                safePut(ed, 'Number_Of_Installments_Per_Year__c', 1);
                safePut(ed, 'Year__c', '2025');
                insert ed;
                edId = ed.Id;
            }
            Scholarship_Round__c r = new Scholarship_Round__c();
            safePut(r, 'Is_Active_Round__c', true);
            safePut(r, 'Round_End_Date__c', Date.today().addDays(30));
            safePut(r, 'Round_Type__c', 'Regular');
            safePut(r, 'Round_Number__c', 1);
            safePut(r, 'Scholarship_Edition__c', edId);
            insert r;
            return r.Id;
        } catch (Exception ex) {
            try {
                Scholarship_Round__c r2 = new Scholarship_Round__c();
                safePut(r2, 'Name', 'UT Round Fallback');
                insert r2;
                return r2.Id;
            } catch (Exception nested) {
                return null;
            }
        }
    }

    private static ContentVersion createContentVersion(Id contactId, Id applicationId, String title, String docType, String status) {
        ContentVersion cv = new ContentVersion();
        safePut(cv, 'Title', title);
        safePut(cv, 'PathOnClient', title + '.pdf');
        safePut(cv, 'VersionData', Blob.valueOf('data-' + title));
        safePut(cv, 'Applicant_Document_Type__c', docType);
        if (status != null) safePut(cv, 'Applicant_Document_Status__c', status);
        safePut(cv, 'FirstPublishLocationId', contactId);
        if (applicationId != null && Schema.sObjectType.ContentVersion.fields.getMap().containsKey('Application__c')) {
            cv.put('Application__c', applicationId);
        }
        insert cv;
        // ensure ContentDocumentLink exists (some orgs auto-create, some don't)
        ContentVersion q = [SELECT Id, ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id LIMIT 1];
        if (q.ContentDocumentId != null) {
            Integer cnt = [SELECT COUNT() FROM ContentDocumentLink WHERE ContentDocumentId = :q.ContentDocumentId AND LinkedEntityId = :contactId];
            if (cnt == 0) {
                try {
                    insert new ContentDocumentLink(ContentDocumentId = q.ContentDocumentId, LinkedEntityId = contactId, ShareType = 'V', Visibility='AllUsers');
                } catch (Exception e) { /* ignore */ }
            }
        }
        cv = [SELECT Id, ContentDocumentId, VersionData, Title, Applicant_Document_Type__c, Applicant_Document_Status__c, Application__c, PathOnClient, L1_Comment__c, L2_Comment__c, L3_Comment__c FROM ContentVersion WHERE Id = :cv.Id LIMIT 1];
        return cv;
    }

    // ---------- TestSetup: create records needed for all tests ----------
    @TestSetup
    static void setupTestData() {
        // Create Account & Contact
        Account acct = new Account(Name = 'UT Account');
        insert acct;

        Contact c = new Contact(FirstName='UT', LastName='Contact', Email='ut@example.com', AccountId = acct.Id, LeadSource='Web');
        insert c;

        // Scholarship round for org validations
        Id roundId = ensureScholarshipRound();

        // Application
        Application__c app = new Application__c();
        safePut(app, 'Contact__c', c.Id);
        safePut(app, 'Scholarship_Round__c', roundId);
        safePut(app, 'Application_External_Status__c', 'Draft');
        safePut(app, 'Application_Internal_Status__c', 'Submitted');
        safePut(app, 'Submission_Date__c', Datetime.now());
        insert app;

        // Admission record
        Admission__c adm = new Admission__c();
        safePut(adm, 'Contact__c', c.Id);
        safePut(adm, 'Application__c', app.Id);
        safePut(adm, 'Is_Active__c', true);
        safePut(adm, 'Name_Of_The_Institute__c', 'UT Institute');
        insert adm;

        // Bank detail (if object exists)
        if (Schema.getGlobalDescribe().containsKey('Bank_Detail__c')) {
            Bank_Detail__c b = new Bank_Detail__c();
            safePut(b, 'Name', 'UT Bank');
            safePut(b, 'Contact__c', c.Id);
            safePut(b, 'Account_Holder_Name__c', 'UT Holder');
            safePut(b, 'Encrypted_Bank_Account_Number__c', 'xxxx');
            safePut(b, 'Is_Revised_Bank_Detail__c', true); // if exists
            try { insert b; } catch (Exception e) { /* ignore */ }
        }

        // Offer + junction if available
        Id offerId = null;
        if (Schema.getGlobalDescribe().containsKey('Offer__c')) {
            Offer__c off = new Offer__c();
            safePut(off, 'Offer_Start_Date__c', Date.today());
            safePut(off, 'Offer_End_Date__c', Date.today().addDays(30));
            safePut(off, 'Is_Active__c', true);
            safePut(off, 'Net_Course_Duration__c', 12);
            safePut(off, 'Total_Scholarship_Amount__c', 50000);
            try { insert off; offerId = off.Id; } catch (Exception ex) { offerId = null; }
        }
        if (Schema.getGlobalDescribe().containsKey('Application_Offer_Relation__c')) {
            Application_Offer_Relation__c j = new Application_Offer_Relation__c();
            safePut(j, 'Application__c', app.Id);
            safePut(j, 'Offer__c', offerId);
            safePut(j, 'Scholarship_Round__c', roundId);
            safePut(j, 'Is_Active_Offer__c', true);
            try { insert j; } catch (Exception ex) { /* ignore */ }
        }

        // Create some School and Institute records if objects exist
        if (Schema.getGlobalDescribe().containsKey('Institute__c')) {
            Institute__c inst = new Institute__c();
            safePut(inst, 'Institute_Name__c', 'UT Institute');
            safePut(inst, 'Institute_State__c', 'UT State');
            safePut(inst, 'Institute_District__c', 'UT District');
            try { insert inst; } catch (Exception e) { /* ignore */ }
        }
        if (Schema.getGlobalDescribe().containsKey('School__c')) {
            School__c s = new School__c();
            safePut(s, 'School_Name__c', 'UT Alpha School');
            safePut(s, 'School_State__c', 'UT State');
            safePut(s, 'School_District__c', 'UT District');
            safePut(s, 'School_Block__c', 'UT Block');
            safePut(s, 'Is_Eight__c', true);
            safePut(s, 'Is_Ten__c', true);
            safePut(s, 'Is_Twelve__c', true);
            try { insert s; } catch (Exception e) { /* ignore */ }
        }

        // Picklist values for statuses (avoid restricted picklist errors)
        String rejectedStatus = getActivePicklistValue('ContentVersion', 'Applicant_Document_Status__c', 'Rejected');
        String reUploadedStatus = getActivePicklistValue('ContentVersion', 'Applicant_Document_Status__c', 'Re Uploaded');
        String uploadedStatus = getActivePicklistValue('ContentVersion', 'Applicant_Document_Status__c', 'Uploaded');
        String pendingStatus = getActivePicklistValue('ContentVersion', 'Applicant_Document_Status__c', 'Pending');

        if (uploadedStatus == null) uploadedStatus = 'Uploaded';
        if (rejectedStatus == null) rejectedStatus = 'Rejected';
        if (reUploadedStatus == null) reUploadedStatus = 'Re Uploaded';
        if (pendingStatus == null) pendingStatus = 'Pending';

        // Create ContentVersion records covering many branches
        createContentVersion(c.Id, app.Id, 'SelfPhoto1', 'Self Photo', uploadedStatus);
        createContentVersion(c.Id, app.Id, 'BankProof1', 'Bank Proof', uploadedStatus);
        createContentVersion(c.Id, app.Id, 'Class10', 'Class Ten Marks Card', uploadedStatus);
        createContentVersion(c.Id, app.Id, 'Class12', 'Class Twelve Marks Card', uploadedStatus);
        createContentVersion(c.Id, app.Id, 'AdmissionProof', 'College Admission Proof', pendingStatus);
        createContentVersion(c.Id, app.Id, 'FeeReceipt', 'College Fee Receipt', pendingStatus);
        createContentVersion(c.Id, app.Id, 'OfferLetterDoc', 'Aadhaar Card', uploadedStatus);
        createContentVersion(c.Id, app.Id, 'SignedAgreement', 'Signed Scholarship Agreement', uploadedStatus);
        createContentVersion(c.Id, app.Id, 'Rejected', 'Signature', rejectedStatus);
        createContentVersion(c.Id, app.Id, 'Re Uploaded', 'Self Photo', reUploadedStatus);
    }

    // ---------- Tests ----------

    @isTest
    static void test_getFileData_and_basic_helpers() {
        // pick a CV
        ContentVersion cv = [SELECT Id, ContentDocumentId, VersionData, FileExtension FROM ContentVersion WHERE Applicant_Document_Type__c = 'Self Photo' LIMIT 1];
        String data = APFS_ContactDocumentsController.getFileData(cv.Id);
        System.assertNotEquals(null, data);
        System.assert(data.contains('base64Data'));

        // admission
        Application__c app = [SELECT Id, Contact__c FROM Application__c LIMIT 1];
        List<Admission__c> adm = APFS_ContactDocumentsController.getAdmissionRecords(app.Contact__c, app.Id);
        System.assertNotEquals(null, adm);

        // bank detail (string param)
        List<Bank_Detail__c> bank = APFS_ContactDocumentsController.getBankDetail(String.valueOf(app.Id));
        System.assertNotEquals(null, bank);

        // profile name
        String prof = APFS_ContactDocumentsController.getCurrentUserProfileName();
        System.assertNotEquals(null, prof);
    }

    @isTest
    static void test_updateFileStatus_and_filtered_documents() {
        ContentVersion cvBank = [SELECT Id FROM ContentVersion WHERE Applicant_Document_Type__c = 'Bank Proof' LIMIT 1];
        // updateFileStatus (should update record)
        APFS_ContactDocumentsController.updateFileStatus(cvBank.Id, 'Rejected', 'Bad');
        // filtered docs wrappers
        Application__c app = [SELECT Id FROM Application__c LIMIT 1];
        APFS_ContactDocumentsController.ContentVersionWrapper res1 = APFS_ContactDocumentsController.getFilteredDocuments(app.Id);
        APFS_ContactDocumentsController.ContentVersionWrapper res2 = APFS_ContactDocumentsController.getFilteredDocumentForApplication(app.Id);
        System.assertNotEquals(null, res1);
        System.assertNotEquals(null, res2);
    }

    @isTest
    static void test_resubmission_and_missing_types() {
        Application__c app = [SELECT Id, Contact__c FROM Application__c LIMIT 1];
        APFS_ContactDocumentsController.ContentWrapper re = APFS_ContactDocumentsController.getReSubmissionDocuments(app.Id);
        System.assertNotEquals(null, re);

        List<String> missingAppDoc = APFS_ContactDocumentsController.getMissingDocumentTypes(app.Id, 'applicationDoc');
        List<String> missingAll = APFS_ContactDocumentsController.getMissingDocumentTypes(app.Id, 'All');
        List<String> missingOther = APFS_ContactDocumentsController.getMissingDocumentTypes(app.Id, 'other');
        System.assertNotEquals(null, missingAppDoc);
        System.assertNotEquals(null, missingAll);
        System.assertNotEquals(null, missingOther);
    }

    @isTest
    static void test_updateDocumentStatus_createComment_and_delete() {
        Application__c app = [SELECT Id, Contact__c FROM Application__c LIMIT 1];
        ContentVersion normal = [SELECT Id, ContentDocumentId FROM ContentVersion WHERE Applicant_Document_Type__c = 'Self Photo' LIMIT 1];
        ContentVersion special = [SELECT Id, ContentDocumentId FROM ContentVersion WHERE Applicant_Document_Type__c = 'Aadhaar Card' LIMIT 1];

        // updateDocumentStatus for normal doc
        APFS_ContactDocumentsController.updateDocumentStatus(normal.ContentDocumentId, 'Rejected', String.valueOf(app.Id));
        // updateDocumentStatus for special doc (should set Application__c)
        APFS_ContactDocumentsController.updateDocumentStatus(special.ContentDocumentId, 'Rejected', String.valueOf(app.Id));

        // createApplicationStatusComment for each branch (internal status variations)
        String r1 = APFS_ContactDocumentsController.createApplicationStatusComment(app.Id, 'Name mismatch', 'cmt1', 'reason1');
        System.assertEquals('Success', r1);
        String r2 = APFS_ContactDocumentsController.createApplicationStatusComment(app.Id, 'Wrong file format', 'cmt2', 'reason2');
        System.assertEquals('Success', r2);
        String r3 = APFS_ContactDocumentsController.createApplicationStatusComment(app.Id, 'Name mismatch', 'cmt3', 'reason3');
        System.assertEquals('Success', r3);
        String r4 = APFS_ContactDocumentsController.createApplicationStatusComment(app.Id, 'Offer NS 1', 'cmt4', 'reason4');
        System.assertEquals('Success', r4);

        // deleteAllProcessedFiles - pass a couple of ContentVersion ids
        List<ContentVersion> cvs = [SELECT Id FROM ContentVersion LIMIT 2];
        List<String> ids = new List<String>();
        for (ContentVersion c : cvs) ids.add(c.Id);
        APFS_ContactDocumentsController.deleteAllProcessedFiles(ids);
    }

    @isTest
    static void test_dynamic_picklist_and_future_count() {
        Map<String, List<String>> mp = APFS_ContactDocumentsController.getDynamicPicklistValues('Contact', new List<String>{'LeadSource'});
        System.assertNotEquals(null, mp);

        Application__c app = [SELECT Id FROM Application__c LIMIT 1];
        Test.startTest();
            APFS_ContactDocumentsController.MissingOrRejectedDocumentCount(app.Id, 'applicationDoc');
        Test.stopTest();
    }

    @isTest
    static void test_application_documents_and_delete_by_docids() {
        Application__c app = [SELECT Id, Contact__c FROM Application__c LIMIT 1];
        APFS_ContactDocumentsController.ContentVersionWrapperForOffer offerDocs = APFS_ContactDocumentsController.getApplicationDocuments(app.Id);
        System.assertNotEquals(null, offerDocs);

        // deleteFilesByContentDocumentIds if docs present
        List<ContentDocument> docs = [SELECT Id FROM ContentDocument WHERE Id IN (SELECT ContentDocumentId FROM ContentVersion WHERE FirstPublishLocationId = :app.Contact__c) LIMIT 5];
        if (!docs.isEmpty()) {
            List<Id> docIds = new List<Id>();
            for (ContentDocument d : docs) docIds.add(d.Id);
            APFS_ContactDocumentsController.deleteFilesByContentDocumentIds(docIds);
        }
    }

    @isTest
    static void test_profile_and_offer_and_missing_data_and_applicant_status_update() {
        Application__c app = [SELECT Id, Contact__c FROM Application__c LIMIT 1];

        // fetchprofileDocumentsByType
        List<APFS_ContactDocumentsController.DocumentWrapper> profile = APFS_ContactDocumentsController.fetchprofileDocumentsByType('Self Photo', String.valueOf(app.Id));
        System.assertNotEquals(null, profile);

        // getApplicationByOffer: safe offer id retrieval
        Id safeOfferId = null;
        if (Schema.getGlobalDescribe().containsKey('Offer__c')) {
            List<Offer__c> offs = [SELECT Id FROM Offer__c LIMIT 1];
            if (!offs.isEmpty()) safeOfferId = offs[0].Id;
        }
        List<Application_Offer_Relation__c> ao = APFS_ContactDocumentsController.getApplicationByOffer(safeOfferId == null ? '' : String.valueOf(safeOfferId), String.valueOf(app.Id));
        System.assertNotEquals(null, ao);

        List<Application_Offer_Relation__c> offerDetails = APFS_ContactDocumentsController.getOfferDetailsByApplicationId(app.Id);
        System.assertNotEquals(null, offerDetails);

        List<Application_Offer_Relation__c> activeOffer = APFS_ContactDocumentsController.getActiveOfferByAppId(app.Id);
        System.assertNotEquals(null, activeOffer);

        // getMissingDocumentData
        List<APFS_ContactDocumentsController.DocumentDataWrapper> md = APFS_ContactDocumentsController.getMissingDocumentData(app.Id, 'applicationDoc');
        System.assertNotEquals(null, md);

        // updateApplicantDocumentStatus - create a CV & test profile L1/L2/L3 branches
        Application__c appRec = [SELECT Contact__c FROM Application__c WHERE Id = :app.Id LIMIT 1];
        Id contactId = appRec.Contact__c;
        String uploaded = getActivePicklistValue('ContentVersion', 'Applicant_Document_Status__c', 'Uploaded');
        if (uploaded == null) uploaded = 'Uploaded';
        ContentVersion cv = createContentVersion(contactId, app.Id, 'ToUpdateApplicant', 'Signature', uploaded);

        // L1
        APFS_ContactDocumentsController.updateApplicantDocumentStatus(cv.Id, 'Rejected', 'SST L1 Profile', 'L1 test');
        ContentVersion after1 = [SELECT L1_Comment__c FROM ContentVersion WHERE Id = :cv.Id];
        System.assertEquals('L1 test', after1.L1_Comment__c);

        // L2
        APFS_ContactDocumentsController.updateApplicantDocumentStatus(cv.Id, 'Rejected', 'SST L2 Profile', 'L2 test');
        ContentVersion after2 = [SELECT L2_Comment__c FROM ContentVersion WHERE Id = :cv.Id];
        System.assertEquals('L2 test', after2.L2_Comment__c);

        // L3
        APFS_ContactDocumentsController.updateApplicantDocumentStatus(cv.Id, 'Rejected', 'SST L3 Profile', 'L3 test');
        ContentVersion after3 = [SELECT L3_Comment__c FROM ContentVersion WHERE Id = :cv.Id];
        System.assertEquals('L3 test', after3.L3_Comment__c);

        // unknown profile (no comment change)
        APFS_ContactDocumentsController.updateApplicantDocumentStatus(cv.Id, 'Rejected', 'Unknown Profile', 'No effect');
        ContentVersion after4 = [SELECT L1_Comment__c, L2_Comment__c, L3_Comment__c FROM ContentVersion WHERE Id = :cv.Id];
        // previous values remain
        System.assertEquals('L3 test', after4.L3_Comment__c);
    }
}