@isTest
public class FormsIdGeneratorTest {
    @isTest
    static void test_nextPolicyId_incrementsSequentially() {
        FormsIdGenerator gen = new FormsIdGenerator();

        Test.startTest();
        Integer first = gen.nextPolicyId();
        Integer second = gen.nextPolicyId();
        Integer third = gen.nextPolicyId();
        Test.stopTest();

        System.assertEquals(1, first, 'First policy ID should be 1');
        System.assertEquals(2, second, 'Second policy ID should be 2');
        System.assertEquals(3, third, 'Third policy ID should be 3');
    }

    @isTest
    static void test_getPolicyId_sameIdReturnsSameValue() {
        FormsIdGenerator gen = new FormsIdGenerator();
        Contact c = new Contact(LastName = 'FormsIdGenPolicyTest');
        insert c;
        Life_Policy__c policy = new Life_Policy__c(Name = 'TestPolicy');
        insert policy;

        Test.startTest();
        Integer first = gen.getPolicyId(policy.Id);
        Integer second = gen.getPolicyId(policy.Id);
        Test.stopTest();

        System.assertEquals(
            first,
            second,
            'Same SF policy ID should always return the same generated ID'
        );
    }

    @isTest
    static void test_getPolicyId_differentIdsReturnDifferentValues() {
        FormsIdGenerator gen = new FormsIdGenerator();
        Life_Policy__c policy1 = new Life_Policy__c(Name = 'Policy1');
        Life_Policy__c policy2 = new Life_Policy__c(Name = 'Policy2');
        insert new List<Life_Policy__c>{ policy1, policy2 };

        Test.startTest();
        Integer id1 = gen.getPolicyId(policy1.Id);
        Integer id2 = gen.getPolicyId(policy2.Id);
        Test.stopTest();

        System.assertNotEquals(
            id1,
            id2,
            'Different policies should get different IDs'
        );
    }

    @isTest
    static void test_getPersonId_sameContactReturnsSameValue() {
        FormsIdGenerator gen = new FormsIdGenerator();
        Contact c = new Contact(LastName = 'FormsIdGenPersonTest');
        insert c;

        Test.startTest();
        Integer first = gen.getPersonId(c.Id);
        Integer second = gen.getPersonId(c.Id);
        Test.stopTest();

        System.assertEquals(
            first,
            second,
            'Same SF contact should always return the same person ID'
        );
    }

    @isTest
    static void test_getPersonId_differentContactsReturnDifferentValues() {
        FormsIdGenerator gen = new FormsIdGenerator();
        Contact c1 = new Contact(LastName = 'Person1');
        Contact c2 = new Contact(LastName = 'Person2');
        insert new List<Contact>{ c1, c2 };

        Test.startTest();
        Integer id1 = gen.getPersonId(c1.Id);
        Integer id2 = gen.getPersonId(c2.Id);
        Test.stopTest();

        System.assertNotEquals(
            id1,
            id2,
            'Different contacts should get different person IDs'
        );
    }

    @isTest
    static void test_nextBeneficiaryId_incrementsSequentially() {
        FormsIdGenerator gen = new FormsIdGenerator();

        Test.startTest();
        Integer first = gen.nextBeneficiaryId();
        Integer second = gen.nextBeneficiaryId();
        Test.stopTest();

        System.assertEquals(1, first, 'First beneficiary ID should be 1');
        System.assertEquals(2, second, 'Second beneficiary ID should be 2');
    }

    @isTest
    static void test_countersAreIndependent() {
        FormsIdGenerator gen = new FormsIdGenerator();
        Contact c = new Contact(LastName = 'IndependentCounterTest');
        insert c;

        Test.startTest();
        Integer personId = gen.getPersonId(c.Id);
        Integer beneId = gen.nextBeneficiaryId();
        Test.stopTest();

        System.assertEquals(1, personId, 'Person counter starts at 1');
        System.assertEquals(
            1,
            beneId,
            'Beneficiary counter starts at 1 independently'
        );
    }

    @isTest
    static void test_getPolicyId_andNextPolicyId_shareCounter() {
        FormsIdGenerator gen = new FormsIdGenerator();
        Life_Policy__c policy = new Life_Policy__c(
            Name = 'SharedCounterPolicy'
        );
        insert policy;

        Test.startTest();
        Integer fromGet = gen.getPolicyId(policy.Id);
        Integer fromNext = gen.nextPolicyId();
        Test.stopTest();

        System.assertEquals(1, fromGet, 'getPolicyId starts counter at 1');
        System.assertEquals(
            2,
            fromNext,
            'nextPolicyId continues the same counter'
        );
    }
}