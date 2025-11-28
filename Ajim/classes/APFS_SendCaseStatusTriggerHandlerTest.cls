@isTest
public class APFS_SendCaseStatusTriggerHandlerTest {

    // --------------------- English Tests ---------------------
    @isTest
    static void testOnAfterUpdate_StatusChanged_English() {
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

        Contact testContact = new Contact(
            FirstName = 'Test',
            LastName = 'Contact',
            MobilePhone = '1234567890',
            Preferred_Communication_Language__c = 'English'
        );
        insert testContact;

        Case case1 = new Case(Status = 'New', ContactId = testContact.Id);
        Case case2 = new Case(Status = 'In Progress', ContactId = testContact.Id);
        insert new List<Case>{case1, case2};

        case1.Status = 'Closed';
        case2.Status = 'Closed';
        update new List<Case>{case1, case2};

        Test.startTest();
        APFS_SendCaseStatusTriggerHandler.onAfterUpdate(
            new List<Case>{case1, case2}, 
            new Map<Id, Case>{case1.Id => case1, case2.Id => case2}
        );
        Test.stopTest();

        List<Case> updatedCases = [SELECT Id, Status FROM Case WHERE Status = 'Closed'];
        System.assertEquals(2, updatedCases.size(), 'Two cases should have been updated to Closed status.');
    }

    @isTest
    static void testOnAfterUpdate_NoStatusChange_English() {
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

        Contact testContact = new Contact(
            FirstName = 'Test',
            LastName = 'Contact',
            MobilePhone = '1234567890',
            Preferred_Communication_Language__c = 'English'
        );
        insert testContact;

        Case case1 = new Case(Status = 'New', ContactId = testContact.Id);
        Case case2 = new Case(Status = 'In Progress', ContactId = testContact.Id);
        insert new List<Case>{case1, case2};

        Test.startTest();
        APFS_SendCaseStatusTriggerHandler.onAfterUpdate(
            new List<Case>{case1, case2}, 
            new Map<Id, Case>{case1.Id => case1, case2.Id => case2}
        );
        Test.stopTest();

        List<Case> unchangedCases = [SELECT Id, Status FROM Case WHERE Status != 'Closed'];
        System.assertEquals(2, unchangedCases.size(), 'No cases should have been updated to Closed status.');
    }

    // --------------------- Kannada Tests ---------------------
    @isTest
    static void testOnAfterUpdate_StatusChanged_Kannada() {
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

        Contact testContact = new Contact(
            FirstName = 'Kannada',
            LastName = 'User',
            MobilePhone = '9876543210',
            Preferred_Communication_Language__c = 'Kannada'
        );
        insert testContact;

        Case case1 = new Case(Status = 'New', ContactId = testContact.Id);
        insert case1;

        case1.Status = 'Closed';
        update case1;

        Test.startTest();
        APFS_SendCaseStatusTriggerHandler.onAfterUpdate(
            new List<Case>{case1}, 
            new Map<Id, Case>{case1.Id => case1}
        );
        Test.stopTest();

        List<Case> updatedCases = [SELECT Id, Status FROM Case WHERE Id = :case1.Id AND Status = 'Closed'];
        System.assertEquals(1, updatedCases.size(), 'Kannada case should have been updated to Closed status.');
    }

    @isTest
    static void testOnAfterUpdate_NoStatusChange_Kannada() {
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

        Contact testContact = new Contact(
            FirstName = 'Kannada',
            LastName = 'User',
            MobilePhone = '9876543210',
            Preferred_Communication_Language__c = 'Kannada'
        );
        insert testContact;

        Case case1 = new Case(Status = 'New', ContactId = testContact.Id);
        insert case1;

        Test.startTest();
        APFS_SendCaseStatusTriggerHandler.onAfterUpdate(
            new List<Case>{case1}, 
            new Map<Id, Case>{case1.Id => case1}
        );
        Test.stopTest();

        List<Case> unchangedCases = [SELECT Id, Status FROM Case WHERE Id = :case1.Id AND Status != 'Closed'];
        System.assertEquals(1, unchangedCases.size(), 'Kannada case should not have been updated to Closed status.');
    }

    // --------------------- Hindi Tests ---------------------
    @isTest
    static void testOnAfterUpdate_StatusChanged_Hindi() {
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

        Contact testContact = new Contact(
            FirstName = 'Hindi',
            LastName = 'User',
            MobilePhone = '9876501234',
            Preferred_Communication_Language__c = 'Hindi'
        );
        insert testContact;

        Case case1 = new Case(Status = 'New', ContactId = testContact.Id);
        insert case1;

        case1.Status = 'Closed';
        update case1;

        Test.startTest();
        APFS_SendCaseStatusTriggerHandler.onAfterUpdate(
            new List<Case>{case1}, 
            new Map<Id, Case>{case1.Id => case1}
        );
        Test.stopTest();

        List<Case> updatedCases = [SELECT Id, Status FROM Case WHERE Id = :case1.Id AND Status = 'Closed'];
        System.assertEquals(1, updatedCases.size(), 'Hindi case should have been updated to Closed status.');
    }

    @isTest
    static void testOnAfterUpdate_NoStatusChange_Hindi() {
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator());

        Contact testContact = new Contact(
            FirstName = 'Hindi',
            LastName = 'User',
            MobilePhone = '9876501234',
            Preferred_Communication_Language__c = 'Hindi'
        );
        insert testContact;

        Case case1 = new Case(Status = 'New', ContactId = testContact.Id);
        insert case1;

        Test.startTest();
        APFS_SendCaseStatusTriggerHandler.onAfterUpdate(
            new List<Case>{case1}, 
            new Map<Id, Case>{case1.Id => case1}
        );
        Test.stopTest();

        List<Case> unchangedCases = [SELECT Id, Status FROM Case WHERE Id = :case1.Id AND Status != 'Closed'];
        System.assertEquals(1, unchangedCases.size(), 'Hindi case should not have been updated to Closed status.');
    }
}