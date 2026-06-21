@isTest
public class FormsProcessServiceTest {
    private static Operation__c createOperation() {
        Contact contact = new Contact(LastName = 'FormsProcessTest');
        insert contact;

        Operation__c op = new Operation__c(
            Insured_Person__c = contact.Id,
            Operation_Type__c = '5',
            Status__c = 'New'
        );
        insert op;
        return op;
    }

    @isTest
    static void test_createFormProcess_insertsRecord() {
        Operation__c op = createOperation();
        Contact contact = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'FormsProcessTest'
            LIMIT 1
        ];

        FormsProcessService svc = new FormsProcessService();

        Test.startTest();
        Form_Process__c fp = svc.createFormProcess(op.Id, contact.Id);
        Test.stopTest();

        System.assertNotEquals(null, fp.Id, 'Should have an Id after insert');
        System.assertEquals('New', fp.Status__c, 'Status should be New');
        System.assertEquals(op.Id, fp.Operation__c, 'Operation should be set');
        System.assertEquals(
            contact.Id,
            fp.Insured_Person__c,
            'Insured person should be set'
        );
    }

    @isTest
    static void test_markCompleted_updatesStatus() {
        Operation__c op = createOperation();
        Contact contact = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'FormsProcessTest'
            LIMIT 1
        ];

        FormsProcessService svc = new FormsProcessService();
        Form_Process__c fp = svc.createFormProcess(op.Id, contact.Id);

        Test.startTest();
        svc.markCompleted(fp.Id, 'https://forms.example.com/abc123');
        Test.stopTest();

        Form_Process__c updated = [
            SELECT Status__c, Form_URL__c, Error_Message__c
            FROM Form_Process__c
            WHERE Id = :fp.Id
        ];
        System.assertEquals(
            'Completed',
            updated.Status__c,
            'Status should be Completed'
        );
        System.assertEquals(
            'https://forms.example.com/abc123',
            updated.Form_URL__c,
            'Form URL should be set'
        );
        System.assertEquals(
            null,
            updated.Error_Message__c,
            'Error message should be cleared'
        );
    }

    @isTest
    static void test_markError_updatesStatus() {
        Operation__c op = createOperation();
        Contact contact = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'FormsProcessTest'
            LIMIT 1
        ];

        FormsProcessService svc = new FormsProcessService();
        Form_Process__c fp = svc.createFormProcess(op.Id, contact.Id);

        Test.startTest();
        svc.markError(fp.Id, 'API returned 500');
        Test.stopTest();

        Form_Process__c updated = [
            SELECT Status__c, Error_Message__c
            FROM Form_Process__c
            WHERE Id = :fp.Id
        ];
        System.assertEquals(
            'Error',
            updated.Status__c,
            'Status should be Error'
        );
        System.assertEquals(
            'API returned 500',
            updated.Error_Message__c,
            'Error message should be set'
        );
    }

    @isTest
    static void test_getFormProcesses_returnsRecordsForOperation() {
        Operation__c op = createOperation();
        Contact contact = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'FormsProcessTest'
            LIMIT 1
        ];

        FormsProcessService svc = new FormsProcessService();
        svc.createFormProcess(op.Id, contact.Id);
        svc.createFormProcess(op.Id, contact.Id);

        Test.startTest();
        List<Form_Process__c> processes = svc.getFormProcesses(op.Id);
        Test.stopTest();

        System.assertEquals(
            2,
            processes.size(),
            'Should return 2 form processes'
        );
    }

    @isTest
    static void test_getFormProcesses_emptyForOtherOperation() {
        Operation__c op = createOperation();
        Contact contact = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'FormsProcessTest'
            LIMIT 1
        ];
        Operation__c otherOp = new Operation__c(
            Insured_Person__c = contact.Id,
            Operation_Type__c = '3',
            Status__c = 'New'
        );
        insert otherOp;

        FormsProcessService svc = new FormsProcessService();
        svc.createFormProcess(op.Id, contact.Id);

        Test.startTest();
        List<Form_Process__c> processes = svc.getFormProcesses(otherOp.Id);
        Test.stopTest();

        System.assert(
            processes.isEmpty(),
            'Should return no records for a different operation'
        );
    }
}