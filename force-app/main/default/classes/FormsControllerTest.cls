/**
 * @description Comprehensive test class for FormsController
 * Tests all 4 controller methods with edge cases and error handling
 */
@isTest
private class FormsControllerTest {
    // ==================== HTTP MOCK CLASSES ====================

    /**
     * @description Mock successful HTTP responses from 2Team API
     */
    private class MockHttpResponseSuccess implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');

            if (req.getEndpoint().contains('/forms/jobs')) {
                // Poll response - job completed
                res.setStatusCode(200);
                res.setBody(
                    '{"status":"done","result":"https://forms.2team.co.il/form/abc123"}'
                );
            } else {
                // Submit response - job started
                res.setStatusCode(202);
                res.setBody('{"job_id":"job-123","status":"pending"}');
            }
            return res;
        }
    }

    /**
     * @description Mock HTTP error response from 2Team API
     */
    private class MockHttpResponseError implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(422);
            res.setBody('{"error":"Validation failed"}');
            return res;
        }
    }

    /**
     * @description Mock HTTP response that returns pending status (202) then polls to done
     */
    private class MockHttpResponsePendingThenDone implements HttpCalloutMock {
        private Integer callCount = 0;

        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');

            if (req.getEndpoint().contains('/forms/jobs')) {
                // Poll response
                callCount++;
                if (callCount <= 2) {
                    // First 2 polls: still pending
                    res.setStatusCode(200);
                    res.setBody('{"status":"pending"}');
                } else {
                    // Third poll: done
                    res.setStatusCode(200);
                    res.setBody(
                        '{"status":"done","result":"https://forms.2team.co.il/form/polling123"}'
                    );
                }
            } else {
                // Submit response - return pending with job_id
                res.setStatusCode(202);
                res.setBody('{"job_id":"job-polling-test","status":"pending"}');
            }
            return res;
        }
    }

    /**
     * @description Mock HTTP response that always returns pending (to test timeout)
     */
    private class MockHttpResponseAlwaysPending implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');

            if (req.getEndpoint().contains('/forms/jobs')) {
                // Poll response - always pending
                res.setStatusCode(200);
                res.setBody('{"status":"pending"}');
            } else {
                // Submit response
                res.setStatusCode(202);
                res.setBody('{"job_id":"job-timeout-test","status":"pending"}');
            }
            return res;
        }
    }

    /**
     * @description Mock HTTP response that returns error during polling
     */
    private class MockHttpResponsePollingError implements HttpCalloutMock {
        private Integer callCount = 0;

        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');

            if (req.getEndpoint().contains('/forms/jobs')) {
                // Poll response - return error on second poll
                callCount++;
                if (callCount == 1) {
                    res.setStatusCode(200);
                    res.setBody('{"status":"pending"}');
                } else {
                    res.setStatusCode(422);
                    res.setBody('{"error":"Polling failed"}');
                }
            } else {
                // Submit response
                res.setStatusCode(202);
                res.setBody('{"job_id":"job-error-test","status":"pending"}');
            }
            return res;
        }
    }

    /**
     * @description Mock HTTP response with no job_id or form_url
     */
    private class MockHttpResponseNoJobId implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(202);
            res.setBody('{"status":"pending"}'); // Missing job_id
            return res;
        }
    }

    /**
     * @description Mock HTTP response that returns form URL immediately (HTTP 200)
     * When 2Team API returns HTTP 200 with result, it means form is ready immediately
     */
    private class MockHttpResponseImmediateUrl implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');

            // API returns HTTP 200 with form_url immediately (not 202)
            res.setStatusCode(200);
            res.setBody(
                '{"form_url":"https://forms.2team.co.il/form/immediate123"}'
            );
            return res;
        }
    }

    // ==================== saveOperationFormsData TESTS ====================

    @isTest
    static void testSaveOperationFormsData_WithAdminUser() {
        // Use the running user directly — avoids hardcoded English profile names
        // that fail in Hebrew orgs ('System Administrator' → 'מנהל מערכת').
        User adminUser = [
            SELECT Id
            FROM User
            WHERE Id = :UserInfo.getUserId()
            LIMIT 1
        ];

        // Assign the Productive_Finance permission set to ensure field access
        // In 2GP packaging, System Administrator does NOT have implicit access to package fields.
        // Only the permission set grants FLS — this mirrors real subscriber org behavior.
        PermissionSet ps = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'Productive_Finance'
            LIMIT 1
        ];
        // Check if assignment already exists to avoid duplicate errors
        List<PermissionSetAssignment> existing = [
            SELECT Id
            FROM PermissionSetAssignment
            WHERE AssigneeId = :adminUser.Id AND PermissionSetId = :ps.Id
        ];
        if (existing.isEmpty()) {
            System.runAs(new User(Id = UserInfo.getUserId())) {
                insert new PermissionSetAssignment(
                    AssigneeId = adminUser.Id,
                    PermissionSetId = ps.Id
                );
            }
        }

        // Create test data as running user (with full access)
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );
        Operation__c op = FormsTestDataFactory.createOperation(
            client.Id,
            policy.Id,
            '5'
        );

        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();

        // Execute test as System Administrator with Productive_Finance permission set
        // This validates that the permission set correctly grants FLS on Operation__c fields
        Test.startTest();
        System.runAs(adminUser) {
            // Verify FLS is accessible for ALL Operation__c JSON fields
            // This will FAIL if permission set is not configured properly
            System.assert(
                Schema.sObjectType.Operation__c.fields.New_Policy_Snapshot_Json__c.isAccessible(),
                'Admin should have read access to New_Policy_Snapshot_Json__c - Productive_Finance permission set must include this field'
            );
            System.assert(
                Schema.sObjectType.Operation__c.fields.New_Policy_Snapshot_Json__c.isUpdateable(),
                'Admin should have write access to New_Policy_Snapshot_Json__c - Productive_Finance permission set must include this field'
            );

            System.assert(
                Schema.sObjectType.Operation__c.fields.Existed_Policy_Snapshot_Json__c.isAccessible(),
                'Admin should have read access to Existed_Policy_Snapshot_Json__c - Productive_Finance permission set must include this field'
            );
            System.assert(
                Schema.sObjectType.Operation__c.fields.Existed_Policy_Snapshot_Json__c.isUpdateable(),
                'Admin should have write access to Existed_Policy_Snapshot_Json__c - Productive_Finance permission set must include this field'
            );

            System.assert(
                Schema.sObjectType.Operation__c.fields.Client_Json__c.isAccessible(),
                'Admin should have read access to Client_Json__c - Productive_Finance permission set must include this field'
            );
            System.assert(
                Schema.sObjectType.Operation__c.fields.Client_Json__c.isUpdateable(),
                'Admin should have write access to Client_Json__c - Productive_Finance permission set must include this field'
            );

            System.assert(
                Schema.sObjectType.Operation__c.fields.New_Policy_Form_Json__c.isAccessible(),
                'Admin should have read access to New_Policy_Form_Json__c - Productive_Finance permission set must include this field'
            );
            System.assert(
                Schema.sObjectType.Operation__c.fields.New_Policy_Form_Json__c.isUpdateable(),
                'Admin should have write access to New_Policy_Form_Json__c - Productive_Finance permission set must include this field'
            );

            System.assert(
                Schema.sObjectType.Operation__c.fields.Calculator_Results_Json__c.isAccessible(),
                'Admin should have read access to Calculator_Results_Json__c - Productive_Finance permission set must include this field'
            );
            System.assert(
                Schema.sObjectType.Operation__c.fields.Calculator_Results_Json__c.isUpdateable(),
                'Admin should have write access to Calculator_Results_Json__c - Productive_Finance permission set must include this field'
            );

            System.assert(
                Schema.sObjectType.Operation__c.fields.Policy_Type__c.isAccessible(),
                'Admin should have read access to Policy_Type__c - Productive_Finance permission set must include this field'
            );
            System.assert(
                Schema.sObjectType.Operation__c.fields.Policy_Type__c.isUpdateable(),
                'Admin should have write access to Policy_Type__c - Productive_Finance permission set must include this field'
            );

            // Save data
            FormsController.saveOperationFormsData(
                op.Id,
                calcInput,
                calcInput,
                calcResults,
                'Pension'
            );

            // Query fields to verify FLS allows read
            Operation__c updated = [
                SELECT
                    New_Policy_Snapshot_Json__c,
                    Existed_Policy_Snapshot_Json__c,
                    Client_Json__c,
                    Policy_Type__c,
                    New_Policy_Form_Json__c,
                    Calculator_Results_Json__c
                FROM Operation__c
                WHERE Id = :op.Id
            ];

            // Assert
            System.assertNotEquals(
                null,
                updated.New_Policy_Snapshot_Json__c,
                'New policy JSON should be saved'
            );
            System.assertNotEquals(
                null,
                updated.Client_Json__c,
                'Client JSON should be saved'
            );
            System.assertEquals(
                'Pension',
                updated.Policy_Type__c,
                'Policy type should be Pension'
            );
        }
        Test.stopTest();
    }

    @isTest
    static void testSaveOperationFormsData_Pension() {
        // Setup
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );
        Operation__c op = FormsTestDataFactory.createOperation(
            client.Id,
            policy.Id,
            '5'
        );

        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();

        // Execute
        Test.startTest();
        FormsController.saveOperationFormsData(
            op.Id,
            null,
            calcInput,
            calcResults,
            'Pension'
        );
        Test.stopTest();

        // Assert
        Operation__c updated = [
            SELECT
                New_Policy_Snapshot_Json__c,
                Existed_Policy_Snapshot_Json__c,
                Client_Json__c,
                Policy_Type__c,
                New_Policy_Form_Json__c,
                Calculator_Results_Json__c
            FROM Operation__c
            WHERE Id = :op.Id
        ];
        System.assertNotEquals(
            null,
            updated.New_Policy_Snapshot_Json__c,
            'New policy JSON should be saved'
        );
        System.assertNotEquals(
            null,
            updated.Client_Json__c,
            'Client JSON should be saved'
        );
        System.assertEquals(
            'Pension',
            updated.Policy_Type__c,
            'Policy type should be Pension'
        );
        System.assertNotEquals(
            null,
            updated.New_Policy_Form_Json__c,
            'Calculator input should be saved'
        );
        System.assertNotEquals(
            null,
            updated.Calculator_Results_Json__c,
            'Calculator results should be saved'
        );
        System.assertEquals(
            null,
            updated.Existed_Policy_Snapshot_Json__c,
            'Current policy should be null for New operation'
        );

        // Verify JSON can be deserialized
        Map<String, Object> newPolicy = (Map<String, Object>) JSON.deserializeUntyped(
            updated.New_Policy_Snapshot_Json__c
        );
        System.assertNotEquals(
            null,
            newPolicy,
            'New policy JSON should be valid'
        );
    }

    @isTest
    static void testSaveOperationFormsData_Risk() {
        // Setup
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );
        Operation__c op = FormsTestDataFactory.createOperation(
            client.Id,
            policy.Id,
            '5'
        );

        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();

        // Execute
        Test.startTest();
        FormsController.saveOperationFormsData(
            op.Id,
            null,
            calcInput,
            calcResults,
            'Risk'
        );
        Test.stopTest();

        // Assert
        Operation__c updated = [
            SELECT Policy_Type__c, New_Policy_Snapshot_Json__c
            FROM Operation__c
            WHERE Id = :op.Id
        ];
        System.assertEquals(
            'Risk',
            updated.Policy_Type__c,
            'Policy type should be Risk'
        );
        System.assertNotEquals(
            null,
            updated.New_Policy_Snapshot_Json__c,
            'New policy JSON should be saved'
        );
    }

    @isTest
    static void testSaveOperationFormsData_ChangeOperation() {
        // Setup - Change operation (type '3')
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );
        Operation__c op = FormsTestDataFactory.createOperation(
            client.Id,
            policy.Id,
            '3'
        ); // Change type

        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();

        // Execute
        Test.startTest();
        FormsController.saveOperationFormsData(
            op.Id,
            calcInput,
            calcInput,
            calcResults,
            'Pension'
        );
        Test.stopTest();

        // Assert
        Operation__c updated = [
            SELECT
                New_Policy_Snapshot_Json__c,
                Existed_Policy_Snapshot_Json__c,
                Client_Json__c
            FROM Operation__c
            WHERE Id = :op.Id
        ];
        System.assertNotEquals(
            null,
            updated.New_Policy_Snapshot_Json__c,
            'New policy JSON should be saved'
        );
        System.assertNotEquals(
            null,
            updated.Existed_Policy_Snapshot_Json__c,
            'Current policy JSON should be saved for Change operation'
        );
        System.assertNotEquals(
            null,
            updated.Client_Json__c,
            'Client JSON should be saved'
        );

        // Verify both JSONs are valid
        Map<String, Object> currentPolicy = (Map<String, Object>) JSON.deserializeUntyped(
            updated.Existed_Policy_Snapshot_Json__c
        );
        Map<String, Object> newPolicy = (Map<String, Object>) JSON.deserializeUntyped(
            updated.New_Policy_Snapshot_Json__c
        );
        System.assertNotEquals(
            null,
            currentPolicy,
            'Current policy JSON should be valid'
        );
        System.assertNotEquals(
            null,
            newPolicy,
            'New policy JSON should be valid'
        );
    }

    @isTest
    static void testSaveOperationFormsData_InvalidOperation() {
        // Setup - Invalid operation ID
        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();
        Id fakeId = TestUtility.getFakeId(Operation__c.SObjectType);

        // Execute & Assert
        Test.startTest();
        try {
            FormsController.saveOperationFormsData(
                fakeId,
                null,
                calcInput,
                calcResults,
                'Pension'
            );
            System.assert(false, 'Should have thrown AuraHandledException');
        } catch (AuraHandledException e) {
            // Exception thrown as expected - any AuraHandledException is acceptable for invalid ID
            System.assertNotEquals(
                null,
                e.getMessage(),
                'Error message should be populated'
            );
        }
        Test.stopTest();
    }

    // ==================== createFormProcess TESTS ====================

    @isTest
    static void testCreateFormProcess_Success() {
        // Setup
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );
        Operation__c op = FormsTestDataFactory.createOperation(
            client.Id,
            policy.Id,
            '5'
        );

        // Save forms data first
        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();
        FormsController.saveOperationFormsData(
            op.Id,
            null,
            calcInput,
            calcResults,
            'Pension'
        );

        // Set mock HTTP response
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseSuccess());

        // Execute
        Test.startTest();
        String formProcessId = FormsController.createFormProcess(op.Id);
        Test.stopTest();

        // Assert - createFormProcess returns Form Process ID (not form URL)
        // The form URL is populated by async @future method
        System.assertNotEquals(
            null,
            formProcessId,
            'Should return Form Process ID'
        );

        // Verify Form Process record created and completed by async method
        List<Form_Process__c> processes = [
            SELECT Id, Status__c, Form_URL__c, Error_Message__c
            FROM Form_Process__c
            WHERE Operation__c = :op.Id
        ];
        System.assertEquals(
            1,
            processes.size(),
            'Should create 1 form process'
        );
        System.assertEquals(
            formProcessId,
            processes[0].Id,
            'Should return correct Form Process ID'
        );
        System.assertEquals(
            'Completed',
            processes[0].Status__c,
            'Status should be Completed'
        );
        System.assertEquals(
            'https://forms.2team.co.il/form/abc123',
            processes[0].Form_URL__c,
            'Should save form URL'
        );
        System.assertEquals(
            null,
            processes[0].Error_Message__c,
            'Error message should be null'
        );
    }

    @isTest
    static void testCreateFormProcess_MissingSnapshots() {
        // Setup - Operation without forms data
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );
        Operation__c op = FormsTestDataFactory.createOperation(
            client.Id,
            policy.Id,
            '5'
        );

        // Do NOT call saveOperationFormsData - snapshots will be null

        // Execute & Assert
        Test.startTest();
        try {
            FormsController.createFormProcess(op.Id);
            System.assert(false, 'Should have thrown AuraHandledException');
        } catch (AuraHandledException e) {
            // Exception thrown as expected - any AuraHandledException is acceptable
            System.assertNotEquals(
                null,
                e.getMessage(),
                'Error message should be populated'
            );
        }
        Test.stopTest();
    }

    @isTest
    static void testCreateFormProcess_ApiError() {
        // Setup
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );
        Operation__c op = FormsTestDataFactory.createOperation(
            client.Id,
            policy.Id,
            '5'
        );

        // Save forms data first
        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();
        FormsController.saveOperationFormsData(
            op.Id,
            null,
            calcInput,
            calcResults,
            'Pension'
        );

        // Set mock HTTP error response
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseError());

        // Execute
        // Note: createFormProcess does NOT throw exception on API error
        // because API call happens in async @future method
        Test.startTest();
        String formProcessId = FormsController.createFormProcess(op.Id);
        Test.stopTest();

        // Assert - Form Process should be created successfully
        System.assertNotEquals(
            null,
            formProcessId,
            'Should return Form Process ID'
        );

        // Verify Form Process record marked as Error by async method
        List<Form_Process__c> processes = [
            SELECT Id, Status__c, Error_Message__c
            FROM Form_Process__c
            WHERE Operation__c = :op.Id
        ];
        System.assertEquals(
            1,
            processes.size(),
            'Should create 1 form process'
        );
        System.assertEquals(
            'Error',
            processes[0].Status__c,
            'Status should be Error'
        );
        System.assertNotEquals(
            null,
            processes[0].Error_Message__c,
            'Error message should be populated'
        );
    }

    @isTest
    static void testCreateFormProcess_PollingSuccess() {
        // Setup
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );
        Operation__c op = FormsTestDataFactory.createOperation(
            client.Id,
            policy.Id,
            '5'
        );

        // Save forms data
        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();
        FormsController.saveOperationFormsData(
            op.Id,
            null,
            calcInput,
            calcResults,
            'Pension'
        );

        // Set mock to return pending then done
        Test.setMock(
            HttpCalloutMock.class,
            new MockHttpResponsePendingThenDone()
        );

        // Execute
        Test.startTest();
        String formProcessId = FormsController.createFormProcess(op.Id);
        Test.stopTest();

        // Assert
        System.assertNotEquals(
            null,
            formProcessId,
            'Should return Form Process ID'
        );

        // Verify Form Process completed with polling
        List<Form_Process__c> processes = [
            SELECT Id, Status__c, Form_URL__c
            FROM Form_Process__c
            WHERE Operation__c = :op.Id
        ];
        System.assertEquals(
            1,
            processes.size(),
            'Should create 1 form process'
        );
        System.assertEquals(
            'Completed',
            processes[0].Status__c,
            'Status should be Completed after polling'
        );
        System.assertEquals(
            'https://forms.2team.co.il/form/polling123',
            processes[0].Form_URL__c,
            'Should have form URL from polling'
        );
    }

    @isTest
    static void testCreateFormProcess_PollingTimeout() {
        // Setup
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );
        Operation__c op = FormsTestDataFactory.createOperation(
            client.Id,
            policy.Id,
            '5'
        );

        // Save forms data
        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();
        FormsController.saveOperationFormsData(
            op.Id,
            null,
            calcInput,
            calcResults,
            'Pension'
        );

        // Set mock to always return pending (timeout scenario)
        Test.setMock(
            HttpCalloutMock.class,
            new MockHttpResponseAlwaysPending()
        );

        // Execute
        Test.startTest();
        String formProcessId = FormsController.createFormProcess(op.Id);
        Test.stopTest();

        // Assert
        System.assertNotEquals(
            null,
            formProcessId,
            'Should return Form Process ID'
        );

        // Verify Form Process marked as Error due to timeout
        List<Form_Process__c> processes = [
            SELECT Id, Status__c, Error_Message__c
            FROM Form_Process__c
            WHERE Operation__c = :op.Id
        ];
        System.assertEquals(
            1,
            processes.size(),
            'Should create 1 form process'
        );
        System.assertEquals(
            'Error',
            processes[0].Status__c,
            'Status should be Error after timeout'
        );
        System.assert(
            processes[0].Error_Message__c.contains('timed out'),
            'Error message should mention timeout'
        );
    }

    @isTest
    static void testCreateFormProcess_PollingError() {
        // Setup
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );
        Operation__c op = FormsTestDataFactory.createOperation(
            client.Id,
            policy.Id,
            '5'
        );

        // Save forms data
        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();
        FormsController.saveOperationFormsData(
            op.Id,
            null,
            calcInput,
            calcResults,
            'Pension'
        );

        // Set mock to return error during polling
        Test.setMock(HttpCalloutMock.class, new MockHttpResponsePollingError());

        // Execute
        Test.startTest();
        String formProcessId = FormsController.createFormProcess(op.Id);
        Test.stopTest();

        // Assert
        System.assertNotEquals(
            null,
            formProcessId,
            'Should return Form Process ID'
        );

        // Verify Form Process marked as Error
        List<Form_Process__c> processes = [
            SELECT Id, Status__c, Error_Message__c
            FROM Form_Process__c
            WHERE Operation__c = :op.Id
        ];
        System.assertEquals(
            1,
            processes.size(),
            'Should create 1 form process'
        );
        System.assertEquals(
            'Error',
            processes[0].Status__c,
            'Status should be Error after polling error'
        );
        System.assertNotEquals(
            null,
            processes[0].Error_Message__c,
            'Error message should be populated'
        );
    }

    @isTest
    static void testCreateFormProcess_NoJobIdReturned() {
        // Setup
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );
        Operation__c op = FormsTestDataFactory.createOperation(
            client.Id,
            policy.Id,
            '5'
        );

        // Save forms data
        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();
        FormsController.saveOperationFormsData(
            op.Id,
            null,
            calcInput,
            calcResults,
            'Pension'
        );

        // Set mock to return no job_id or form_url
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseNoJobId());

        // Execute
        Test.startTest();
        String formProcessId = FormsController.createFormProcess(op.Id);
        Test.stopTest();

        // Assert
        System.assertNotEquals(
            null,
            formProcessId,
            'Should return Form Process ID'
        );

        // Verify Form Process marked as Error
        List<Form_Process__c> processes = [
            SELECT Id, Status__c, Error_Message__c
            FROM Form_Process__c
            WHERE Operation__c = :op.Id
        ];
        System.assertEquals(
            1,
            processes.size(),
            'Should create 1 form process'
        );
        System.assertEquals(
            'Error',
            processes[0].Status__c,
            'Status should be Error'
        );
        System.assert(
            processes[0].Error_Message__c.contains('no job_id'),
            'Error message should mention missing job_id'
        );
    }

    @isTest
    static void testCreateFormProcess_ImmediateUrlResponse() {
        // Setup
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );
        Operation__c op = FormsTestDataFactory.createOperation(
            client.Id,
            policy.Id,
            '5'
        );

        // Save forms data
        Map<String, Object> calcInput = FormsTestDataFactory.createMockNewPolicyForm();
        Map<String, Object> calcResults = FormsTestDataFactory.createMockCalculatorResults();
        FormsController.saveOperationFormsData(
            op.Id,
            null,
            calcInput,
            calcResults,
            'Pension'
        );

        // Set mock to return form URL immediately (HTTP 200)
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseImmediateUrl());

        // Execute
        Test.startTest();
        String formProcessId = FormsController.createFormProcess(op.Id);
        Test.stopTest();

        // Assert
        System.assertNotEquals(
            null,
            formProcessId,
            'Should return Form Process ID'
        );

        // Verify Form Process completed immediately
        List<Form_Process__c> processes = [
            SELECT Id, Status__c, Form_URL__c
            FROM Form_Process__c
            WHERE Operation__c = :op.Id
        ];
        System.assertEquals(
            1,
            processes.size(),
            'Should create 1 form process'
        );
        System.assertEquals(
            'Completed',
            processes[0].Status__c,
            'Status should be Completed'
        );
        System.assertEquals(
            'https://forms.2team.co.il/form/immediate123',
            processes[0].Form_URL__c,
            'Should have immediate form URL'
        );
    }

    // ==================== getFormProcesses TESTS ====================

    @isTest
    static void testGetFormProcesses_WithResults() {
        // Setup
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );
        Operation__c op = FormsTestDataFactory.createOperation(
            client.Id,
            policy.Id,
            '5'
        );

        // Create Form Process
        Form_Process__c fp = new Form_Process__c(
            Operation__c = op.Id,
            Insured_Person__c = client.Id,
            Status__c = 'New'
        );
        insert fp;

        // Execute
        Test.startTest();
        List<Form_Process__c> processes = FormsController.getFormProcesses(
            op.Id
        );
        Test.stopTest();

        // Assert
        System.assertEquals(
            1,
            processes.size(),
            'Should return 1 form process'
        );
        System.assertEquals(
            'New',
            processes[0].Status__c,
            'Status should be New'
        );
        System.assertEquals(
            client.Id,
            processes[0].Insured_Person__c,
            'Should return correct insured person'
        );
    }

    @isTest
    static void testGetFormProcesses_NoResults() {
        // Setup - Operation with no form processes
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );
        Operation__c op = FormsTestDataFactory.createOperation(
            client.Id,
            policy.Id,
            '5'
        );

        // Execute
        Test.startTest();
        List<Form_Process__c> processes = FormsController.getFormProcesses(
            op.Id
        );
        Test.stopTest();

        // Assert
        System.assertEquals(0, processes.size(), 'Should return empty list');
    }

    // ==================== deleteFormOperation TESTS ====================

    @isTest
    static void testDeleteFormOperation_Success() {
        // Setup
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );
        Operation__c op = FormsTestDataFactory.createOperation(
            client.Id,
            policy.Id,
            '5'
        );

        // Verify operation exists
        List<Operation__c> opsBefore = [
            SELECT Id
            FROM Operation__c
            WHERE Id = :op.Id
        ];
        System.assertEquals(
            1,
            opsBefore.size(),
            'Operation should exist before deletion'
        );

        // Execute
        Test.startTest();
        FormsController.deleteFormOperation(op.Id);
        Test.stopTest();

        // Assert
        List<Operation__c> opsAfter = [
            SELECT Id
            FROM Operation__c
            WHERE Id = :op.Id
        ];
        System.assertEquals(0, opsAfter.size(), 'Operation should be deleted');
    }

    @isTest
    static void testDeleteOperation_NullId() {
        // Execute & Assert
        Test.startTest();
        try {
            FormsController.deleteFormOperation(null);
            System.assert(false, 'Should have thrown AuraHandledException');
        } catch (AuraHandledException e) {
            // Exception thrown as expected - any AuraHandledException is acceptable
            System.assertNotEquals(
                null,
                e.getMessage(),
                'Error message should be populated'
            );
        }
        Test.stopTest();
    }

    @isTest
    static void testDeleteOperation_NotFound() {
        // Setup - Fake operation ID
        Id fakeId = TestUtility.getFakeId(Operation__c.SObjectType);

        // Execute & Assert
        Test.startTest();
        try {
            FormsController.deleteFormOperation(fakeId);
            System.assert(false, 'Should have thrown AuraHandledException');
        } catch (AuraHandledException e) {
            // Exception thrown as expected - any AuraHandledException is acceptable
            System.assertNotEquals(
                null,
                e.getMessage(),
                'Error message should be populated'
            );
        }
        Test.stopTest();
    }

    // ==================== getFormProcessStatus TESTS ====================

    @isTest
    static void testGetFormProcessStatus_Success() {
        // Setup
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );
        Operation__c op = FormsTestDataFactory.createOperation(
            client.Id,
            policy.Id,
            '5'
        );

        // Create Form Process
        Form_Process__c fp = new Form_Process__c(
            Operation__c = op.Id,
            Insured_Person__c = client.Id,
            Status__c = 'Completed',
            Form_URL__c = 'https://forms.2team.co.il/form/test123'
        );
        insert fp;

        // Execute
        Test.startTest();
        Form_Process__c result = FormsController.getFormProcessStatus(fp.Id);
        Test.stopTest();

        // Assert
        System.assertNotEquals(null, result, 'Should return form process');
        System.assertEquals(
            'Completed',
            result.Status__c,
            'Status should be Completed'
        );
        System.assertEquals(
            'https://forms.2team.co.il/form/test123',
            result.Form_URL__c,
            'Should return form URL'
        );
    }

    @isTest
    static void testGetFormProcessStatus_NotFound() {
        // Setup - Fake form process ID
        Id fakeId = TestUtility.getFakeId(Form_Process__c.SObjectType);

        // Execute & Assert
        Test.startTest();
        try {
            FormsController.getFormProcessStatus(fakeId);
            System.assert(false, 'Should have thrown AuraHandledException');
        } catch (AuraHandledException e) {
            System.assertNotEquals(
                null,
                e.getMessage(),
                'Error message should be populated'
            );
        }
        Test.stopTest();
    }

    // ==================== getFormProcessesForContact TESTS ====================

    @isTest
    static void testGetFormProcessesForContact_WithResults() {
        // Setup
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );
        Operation__c op = FormsTestDataFactory.createOperation(
            client.Id,
            policy.Id,
            '5'
        );

        // Create Form Processes
        Form_Process__c fp1 = new Form_Process__c(
            Operation__c = op.Id,
            Insured_Person__c = client.Id,
            Status__c = 'Completed'
        );
        Form_Process__c fp2 = new Form_Process__c(
            Operation__c = op.Id,
            Insured_Person__c = client.Id,
            Status__c = 'New'
        );
        insert new List<Form_Process__c>{ fp1, fp2 };

        // Execute
        Test.startTest();
        List<Form_Process__c> processes = FormsController.getFormProcessesForContact(
            client.Id
        );
        Test.stopTest();

        // Assert
        System.assertEquals(
            2,
            processes.size(),
            'Should return 2 form processes'
        );
    }

    @isTest
    static void testGetFormProcessesForContact_NoResults() {
        // Setup - Contact with no form processes
        Contact client = FormsTestDataFactory.createClientWithFamily();

        // Execute
        Test.startTest();
        List<Form_Process__c> processes = FormsController.getFormProcessesForContact(
            client.Id
        );
        Test.stopTest();

        // Assert
        System.assertEquals(0, processes.size(), 'Should return empty list');
    }

    @isTest
    static void testGetFormProcessesForContact_InvalidId() {
        // Setup - Fake contact ID (query will return empty list, not throw exception)
        Id fakeId = TestUtility.getFakeId(Contact.SObjectType);

        // Execute
        Test.startTest();
        List<Form_Process__c> processes = FormsController.getFormProcessesForContact(
            fakeId
        );
        Test.stopTest();

        // Assert - Should return empty list for non-existent contact
        System.assertNotEquals(null, processes, 'Should not return null');
        System.assertEquals(
            0,
            processes.size(),
            'Should return empty list for non-existent contact'
        );
    }

    // ==================== deleteFormProcess TESTS ====================

    @isTest
    static void testDeleteFormProcess_Success() {
        // Setup
        Contact client = FormsTestDataFactory.createClientWithFamily();
        Account carrier = FormsTestDataFactory.createCarrier();
        Life_Policy__c policy = FormsTestDataFactory.createPensionPolicy(
            client.Id,
            carrier.Id
        );
        Operation__c op = FormsTestDataFactory.createOperation(
            client.Id,
            policy.Id,
            '5'
        );

        Form_Process__c fp = new Form_Process__c(
            Operation__c = op.Id,
            Insured_Person__c = client.Id,
            Status__c = 'New'
        );
        insert fp;

        // Verify form process exists
        List<Form_Process__c> fpBefore = [
            SELECT Id
            FROM Form_Process__c
            WHERE Id = :fp.Id
        ];
        System.assertEquals(
            1,
            fpBefore.size(),
            'Form Process should exist before deletion'
        );

        // Execute
        Test.startTest();
        FormsController.deleteFormProcess(fp.Id);
        Test.stopTest();

        // Assert
        List<Form_Process__c> fpAfter = [
            SELECT Id
            FROM Form_Process__c
            WHERE Id = :fp.Id
        ];
        System.assertEquals(
            0,
            fpAfter.size(),
            'Form Process should be deleted'
        );
    }

    @isTest
    static void testDeleteFormProcess_NullId() {
        // Execute & Assert
        Test.startTest();
        try {
            FormsController.deleteFormProcess(null);
            System.assert(false, 'Should have thrown AuraHandledException');
        } catch (AuraHandledException e) {
            System.assertNotEquals(
                null,
                e.getMessage(),
                'Error message should be populated'
            );
        }
        Test.stopTest();
    }

    @isTest
    static void testDeleteFormProcess_NotFound() {
        // Setup - Fake form process ID
        Id fakeId = TestUtility.getFakeId(Form_Process__c.SObjectType);

        // Execute & Assert
        Test.startTest();
        try {
            FormsController.deleteFormProcess(fakeId);
            System.assert(false, 'Should have thrown AuraHandledException');
        } catch (AuraHandledException e) {
            System.assertNotEquals(
                null,
                e.getMessage(),
                'Error message should be populated'
            );
        }
        Test.stopTest();
    }
}