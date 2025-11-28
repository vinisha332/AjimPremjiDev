@isTest
public class APFS_MyProfileStateDistrictTest {
    
    @testSetup
    static void setupTestData() {
        // Create test referral partner account (India)
        Account referralPartner = new Account(Name = 'India');
        insert referralPartner;
        
        // Create test state accounts under the referral partner account
        Account state1 = new Account(Name = 'State1', ParentId = referralPartner.Id);
        Account state2 = new Account(Name = 'State2', ParentId = referralPartner.Id);
        insert new List<Account>{state1, state2};
        
        // Create test district accounts under the state accounts
        Account district1 = new Account(Name = 'District1', ParentId = state1.Id);
        Account district2 = new Account(Name = 'District2', ParentId = state1.Id);
        Account district3 = new Account(Name = 'District3', ParentId = state2.Id);
        insert new List<Account>{district1, district2, district3};
        
        // Create test block accounts under the district accounts
        Account block1 = new Account(Name = 'Block1', ParentId = district1.Id);
        Account block2 = new Account(Name = 'Block2', ParentId = district1.Id);
        Account block3 = new Account(Name = 'Block3', ParentId = district2.Id);
        insert new List<Account>{block1, block2, block3};
        
        // Create test school accounts under the block accounts
        Account school1 = new Account(Name = 'School1', ParentId = block1.Id);
        Account school2 = new Account(Name = 'School2', ParentId = block1.Id);
        Account school3 = new Account(Name = 'School3', ParentId = block2.Id);
        insert new List<Account>{school1, school2, school3};
    }
    
    @isTest
    static void testGetIndia() {
        // Test method for getIndia
        Id indiaAccountId = APFS_MyProfileStateDistrictController.getIndia();
        System.assertNotEquals(null, indiaAccountId, 'India account ID should not be null');
        Account indiaAccount = [SELECT Name FROM Account WHERE Id = :indiaAccountId];
        System.assertEquals('India', indiaAccount.Name, 'Account name should be India');
    }
    
    @isTest
    static void testGetStateChildAccounts() {
        // Retrieve the referral partner account ID
        Id indiaAccountId = APFS_MyProfileStateDistrictController.getIndia();
        List<Id> parentAccountIds = new List<Id>{indiaAccountId};
        
        // Test method for getStateChildAccounts
        List<Account> stateAccounts = APFS_MyProfileStateDistrictController.getStateChildAccounts(parentAccountIds);
        System.assertEquals(2, stateAccounts.size(), 'There should be 2 state accounts');
        System.assert(stateAccounts[0].Name.startsWith('State'), 'State account names should start with "State"');
    }
    
    @isTest
    static void testGetDistrictAccounts() {
        // Retrieve state accounts
        Id indiaAccountId = APFS_MyProfileStateDistrictController.getIndia();
        List<Id> parentAccountIds = new List<Id>{indiaAccountId};
        List<Account> stateAccounts = APFS_MyProfileStateDistrictController.getStateChildAccounts(parentAccountIds);
        List<Id> stateAccountIds = new List<Id>{stateAccounts[0].Id};
        
        // Test method for getDistrictAccounts
        List<Account> districtAccounts = APFS_MyProfileStateDistrictController.getDistrictAccounts(stateAccountIds);
        System.assertEquals(2, districtAccounts.size(), 'There should be 2 district accounts under State1');
        System.assert(districtAccounts[0].Name.startsWith('District'), 'District account names should start with "District"');
    }
    
    @isTest
    static void testGetBlockAccounts() {
        // Retrieve district accounts
        Id indiaAccountId = APFS_MyProfileStateDistrictController.getIndia();
        List<Id> parentAccountIds = new List<Id>{indiaAccountId};
        List<Account> stateAccounts = APFS_MyProfileStateDistrictController.getStateChildAccounts(parentAccountIds);
        List<Id> stateAccountIds = new List<Id>{stateAccounts[0].Id};
        List<Account> districtAccounts = APFS_MyProfileStateDistrictController.getDistrictAccounts(stateAccountIds);
        List<Id> districtAccountIds = new List<Id>{districtAccounts[0].Id};
        
        // Test method for getBlockAccounts
        List<Account> blockAccounts = APFS_MyProfileStateDistrictController.getBlockAccounts(districtAccountIds);
        System.assertEquals(2, blockAccounts.size(), 'There should be 2 block accounts under District1');
        System.assert(blockAccounts[0].Name.startsWith('Block'), 'Block account names should start with "Block"');
    }
    
    @isTest
    static void testGetSchoolAccounts() {
        // Retrieve block accounts
        Id indiaAccountId = APFS_MyProfileStateDistrictController.getIndia();
        List<Id> parentAccountIds = new List<Id>{indiaAccountId};
        List<Account> stateAccounts = APFS_MyProfileStateDistrictController.getStateChildAccounts(parentAccountIds);
        List<Id> stateAccountIds = new List<Id>{stateAccounts[0].Id};
        List<Account> districtAccounts = APFS_MyProfileStateDistrictController.getDistrictAccounts(stateAccountIds);
        List<Id> districtAccountIds = new List<Id>{districtAccounts[0].Id};
        List<Account> blockAccounts = APFS_MyProfileStateDistrictController.getBlockAccounts(districtAccountIds);
        List<Id> blockAccountIds = new List<Id>{blockAccounts[0].Id};
        
        // Test method for getSchoolAccounts
        List<Account> schoolAccounts = APFS_MyProfileStateDistrictController.getSchoolAccounts(blockAccountIds);
        System.assertEquals(2, schoolAccounts.size(), 'There should be 2 school accounts under Block1');
        System.assert(schoolAccounts[0].Name.startsWith('School'), 'School account names should start with "School"');
    }
    
    @isTest
    static void testGetStatePicklistValues() {
        // Test method for getStatePicklistValues
        Map<Id, String> statePicklistValues = APFS_MyProfileStateDistrictController.getStatePicklistValues();
        System.assertEquals(2, statePicklistValues.size(), 'There should be 2 state picklist values');
        System.assert(statePicklistValues.values().contains('State1'), 'State1 should be in the picklist values');
    }
    
    @isTest
    static void testGetDistrictPicklistValues() {
        // Retrieve state accounts
        Id indiaAccountId = APFS_MyProfileStateDistrictController.getIndia();
        List<Id> parentAccountIds = new List<Id>{indiaAccountId};
        List<Account> stateAccounts = APFS_MyProfileStateDistrictController.getStateChildAccounts(parentAccountIds);
        Id stateId = stateAccounts[0].Id;
        
        // Test method for getDistrictPicklistValues
        Map<Id, String> districtPicklistValues = APFS_MyProfileStateDistrictController.getDistrictPicklistValues(stateId);
        System.assertEquals(2, districtPicklistValues.size(), 'There should be 2 district picklist values for State1');
        System.assert(districtPicklistValues.values().contains('District1'), 'District1 should be in the picklist values');
    }
    
    @isTest
    static void testGetBlockPicklistValues() {
        // Retrieve district accounts
        Id indiaAccountId = APFS_MyProfileStateDistrictController.getIndia();
        List<Id> parentAccountIds = new List<Id>{indiaAccountId};
        List<Account> stateAccounts = APFS_MyProfileStateDistrictController.getStateChildAccounts(parentAccountIds);
        List<Id> stateAccountIds = new List<Id>{stateAccounts[0].Id};
        List<Account> districtAccounts = APFS_MyProfileStateDistrictController.getDistrictAccounts(stateAccountIds);
        Id districtId = districtAccounts[0].Id;
        
        // Test method for getBlockPicklistValues
        Map<Id, String> blockPicklistValues = APFS_MyProfileStateDistrictController.getBlockPicklistValues(districtId);
        System.assertEquals(2, blockPicklistValues.size(), 'There should be 2 block picklist values for District1');
        System.assert(blockPicklistValues.values().contains('Block1'), 'Block1 should be in the picklist values');
    }
    
    @isTest
    static void testGetSchoolPicklistValues() {
        // Retrieve block accounts
        Id indiaAccountId = APFS_MyProfileStateDistrictController.getIndia();
        List<Id> parentAccountIds = new List<Id>{indiaAccountId};
        List<Account> stateAccounts = APFS_MyProfileStateDistrictController.getStateChildAccounts(parentAccountIds);
        List<Id> stateAccountIds = new List<Id>{stateAccounts[0].Id};
        List<Account> districtAccounts = APFS_MyProfileStateDistrictController.getDistrictAccounts(stateAccountIds);
        List<Id> districtAccountIds = new List<Id>{districtAccounts[0].Id};
        List<Account> blockAccounts = APFS_MyProfileStateDistrictController.getBlockAccounts(districtAccountIds);
        Id blockId = blockAccounts[0].Id;
        
        // Test method for getSchoolPicklistValues
        Map<Id, String> schoolPicklistValues = APFS_MyProfileStateDistrictController.getSchoolPicklistValues(blockId);
        System.assertEquals(2, schoolPicklistValues.size(), 'There should be 2 school picklist values for Block1');
        System.assert(schoolPicklistValues.values().contains('School1'), 'School1 should be in the picklist values');
    }
}