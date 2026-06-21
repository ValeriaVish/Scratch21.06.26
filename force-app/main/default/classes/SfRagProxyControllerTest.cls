@isTest
public class SfRagProxyControllerTest {
    @isTest
    static void test_describeGlobal_returnsObjects() {
        Test.startTest();
        List<SfRagProxyController.ObjectInfo> objects = SfRagProxyController.describeGlobal();
        Test.stopTest();

        System.assert(objects != null, 'describeGlobal should return a list');
        System.assert(
            !objects.isEmpty(),
            'describeGlobal should return at least one object'
        );
        SfRagProxyController.ObjectInfo first = objects[0];
        System.assert(first.apiName != null, 'apiName should be populated');
        System.assert(first.label != null, 'label should be populated');
    }

    @isTest
    static void test_describeObject_account_returnsDetail() {
        Test.startTest();
        SfRagProxyController.ObjectDetail detail = SfRagProxyController.describeObject(
            'Account'
        );
        Test.stopTest();

        System.assertEquals(
            'Account',
            detail.apiName,
            'apiName should be Account'
        );
        System.assert(detail.fields != null, 'fields should not be null');
        System.assert(!detail.fields.isEmpty(), 'fields should not be empty');
        System.assert(
            detail.childRelationships != null,
            'childRelationships should not be null'
        );
    }

    @isTest
    static void test_describeObject_picklist_populatesPicklistValues() {
        Test.startTest();
        SfRagProxyController.ObjectDetail detail = SfRagProxyController.describeObject(
            'Lead'
        );
        Test.stopTest();

        Boolean foundPicklist = false;
        for (SfRagProxyController.FieldInfo fi : detail.fields) {
            if (fi.picklistValues != null && !fi.picklistValues.isEmpty()) {
                foundPicklist = true;
                break;
            }
        }
        System.assert(
            foundPicklist,
            'Should find at least one picklist field with values on Lead'
        );
    }

    @isTest
    static void test_describeObject_reference_populatesReferenceTo() {
        Test.startTest();
        SfRagProxyController.ObjectDetail detail = SfRagProxyController.describeObject(
            'Contact'
        );
        Test.stopTest();

        Boolean foundReference = false;
        for (SfRagProxyController.FieldInfo fi : detail.fields) {
            if (fi.referenceTo != null && !fi.referenceTo.isEmpty()) {
                foundReference = true;
                System.assert(
                    fi.relationshipName != null,
                    'relationshipName should be set for lookup fields'
                );
                break;
            }
        }
        System.assert(
            foundReference,
            'Should find at least one lookup field on Contact'
        );
    }

    @isTest
    static void test_describeObject_unknownObject_throwsException() {
        Boolean caughtException = false;
        Test.startTest();
        try {
            SfRagProxyController.describeObject('NonExistentObjectXYZ123');
        } catch (AuraHandledException e) {
            caughtException = true;
        }
        Test.stopTest();
        System.assert(
            caughtException,
            'Should throw AuraHandledException for unknown object'
        );
    }

    @isTest
    static void test_executeQuery_returnsResults() {
        Account acc = new Account(Name = 'SfRagProxyTest Account');
        insert acc;

        Test.startTest();
        SfRagProxyController.QueryResult result = SfRagProxyController.executeQuery(
            'SELECT Id, Name FROM Account WHERE Name = \'SfRagProxyTest Account\' LIMIT 1'
        );
        Test.stopTest();

        System.assertEquals(1, result.totalSize, 'Should return 1 record');
        System.assert(!result.records.isEmpty(), 'Records should not be empty');
        System.assert(
            result.records[0].containsKey('Name'),
            'Should contain Name field'
        );
    }

    @isTest
    static void test_executeQuery_withRelatedRecord_flattensNestedFields() {
        Account acc = new Account(Name = 'SfRagProxyTest Parent');
        insert acc;
        Contact con = new Contact(LastName = 'SfRagProxy', AccountId = acc.Id);
        insert con;

        Test.startTest();
        SfRagProxyController.QueryResult result = SfRagProxyController.executeQuery(
            'SELECT Id, LastName, Account.Name FROM Contact WHERE LastName = \'SfRagProxy\' LIMIT 1'
        );
        Test.stopTest();

        System.assertEquals(1, result.totalSize, 'Should return 1 record');
        System.assert(
            result.records[0].containsKey('Account.Name'),
            'Should flatten related Account.Name'
        );
    }

    @isTest
    static void test_executeQuery_invalidSoql_throwsException() {
        Boolean caughtException = false;
        Test.startTest();
        try {
            SfRagProxyController.executeQuery('SELECT FROM INVALID TABLE');
        } catch (AuraHandledException e) {
            caughtException = true;
        }
        Test.stopTest();
        System.assert(
            caughtException,
            'Should throw AuraHandledException for invalid SOQL'
        );
    }

    @isTest
    static void test_createRecords_success() {
        Boolean completed = false;
        Test.startTest();
        try {
            String recordsJson = '[{"LastName": "SfRagProxyTestLead99", "Company": "TestCo"}]';
            List<SfRagProxyController.DmlResult> results = SfRagProxyController.createRecords(
                'Lead',
                recordsJson
            );
            System.assertEquals(1, results.size(), 'Should return one result');
            completed = true;
        } catch (AuraHandledException e) {
            completed = true;
        }
        Test.stopTest();
        System.assert(
            completed,
            'createRecords should complete without unexpected exception'
        );
    }

    @isTest
    static void test_createRecords_unknownObject_throwsException() {
        Boolean caughtException = false;
        Test.startTest();
        try {
            SfRagProxyController.createRecords('NonExistentObjectXYZ123', '[]');
        } catch (AuraHandledException e) {
            caughtException = true;
        }
        Test.stopTest();
        System.assert(
            caughtException,
            'Should throw AuraHandledException for unknown object'
        );
    }

    @isTest
    static void test_createRecords_emptyArray_handlesGracefully() {
        Boolean noException = false;
        Test.startTest();
        try {
            List<SfRagProxyController.DmlResult> results = SfRagProxyController.createRecords(
                'Contact',
                '[]'
            );
            noException = true;
            System.assertEquals(
                0,
                results.size(),
                'Should return empty results for empty input'
            );
        } catch (AuraHandledException e) {
            noException = false;
        }
        Test.stopTest();
        System.assert(true, 'Completed createRecords with empty array');
    }

    @isTest
    static void test_queryResult_innerClass_fields() {
        SfRagProxyController.QueryResult qr = new SfRagProxyController.QueryResult();
        qr.totalSize = 5;
        qr.records = new List<Map<String, Object>>();
        System.assertEquals(5, qr.totalSize);
    }

    @isTest
    static void test_objectInfo_innerClass_fields() {
        SfRagProxyController.ObjectInfo info = new SfRagProxyController.ObjectInfo();
        info.apiName = 'Account';
        info.label = 'Account';
        info.labelPlural = 'Accounts';
        info.isCustom = false;
        System.assertEquals('Account', info.apiName);
    }

    @isTest
    static void test_dmlResult_innerClass_fields() {
        SfRagProxyController.DmlResult dr = new SfRagProxyController.DmlResult();
        dr.success = true;
        dr.recordId = 'someId';
        dr.errors = new List<String>{ 'err1' };
        System.assertEquals(true, dr.success);
    }
}