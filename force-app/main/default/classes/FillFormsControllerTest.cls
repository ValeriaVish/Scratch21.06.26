/**
 * @deprecated Test class for deprecated FillFormsController.
 * This test class is maintained for backward compatibility only.
 *
 * For new Forms feature tests, see:
 * - FormsControllerTest
 * - FormsApiServiceTest
 * - FormsSnapshotServiceTest
 *
 * Planned removal: Version 2.0.0
 */
@isTest
public class FillFormsControllerTest {
    @testSetup
    static void setupTestData() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                RecordType clientRecordType = [
                    SELECT Id
                    FROM RecordType
                    WHERE SObjectType = 'Contact' AND DeveloperName = 'Client'
                    LIMIT 1
                ];

                RecordType GeneralRecordType = [
                    SELECT Id
                    FROM RecordType
                    WHERE
                        SObjectType = 'ProFin__Finance_Consult__c'
                        AND DeveloperName = 'General'
                    LIMIT 1
                ];

                Contact client = new Contact(
                    FirstName = 'Test',
                    LastName = 'Client',
                    RecordTypeId = clientRecordType.Id
                );
                insert client;

                ProFin__Finance_Consult__c financeConsult = new ProFin__Finance_Consult__c(
                    ProFin__First_Name__c = 'Test',
                    ProFin__Last_Name__c = 'Consult',
                    ProFin__Insured_Person__c = client.Id,
                    RecordTypeId = GeneralRecordType.Id
                );
                insert financeConsult;

                RecordType pensionPolicyRecordType = [
                    SELECT Id, Name
                    FROM RecordType
                    WHERE
                        SObjectType = 'ProFin__Life_Policy__c'
                        AND DeveloperName = 'Pension_Fund'
                    LIMIT 1
                ];

                ProFin__Life_Policy__c policy = new ProFin__Life_Policy__c(
                    Name = 'Life Policy',
                    ProFin__Insured_Person__c = client.Id,
                    RecordTypeId = pensionPolicyRecordType.Id
                );
                insert policy;

                Operation__c op = new Operation__c(
                    Name = 'Test Operation',
                    Insured_Person__c = client.Id,
                    Finance_Consult__c = financeConsult.Id,
                    Life_Policy__c = policy.Id,
                    Operation_Type__c = '3',
                    Status__c = 'New'
                );
                insert op;
            }
        }
    }

    // --- Mock for pollFormsJob() happy path (status=done) ---
    private class PollJobMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"job_id":"xyz","status":"done"}');
            return res;
        }
    }

    // --- Mock for pollFormsJob() error (non-200) ---
    private class PollJobErrorMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(500);
            res.setBody('boom');
            return res;
        }
    }

    // --- Mock for submitFormJob() 202 accepted (used together with polling) ---
    public class CalculateJob_Mock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            if (req.getEndpoint().contains('/forms/jobs')) {
                // Polling endpoint
                res.setStatusCode(200);
                res.setBody('{"job_id":"abc123","status":"done"}');
            } else {
                // Initial submit endpoint
                res.setStatusCode(202);
                res.setBody('{"job_id":"abc123","status":"pending"}');
            }
            return res;
        }
    }

    // --- Mock for submitFormJob() 422 validation error ---
    private class Submit422Mock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(422);
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"error":"validation failed"}');
            return res;
        }
    }

    // --- Mock for submitFormJob() generic server error ---
    private class SubmitErrorMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(500);
            res.setBody('server error');
            return res;
        }
    }

    // 1) Happy path: submit returns 202 and poll returns done
    @isTest
    static void testSubmitAndPollCalculateJob() {
        Test.setMock(HttpCalloutMock.class, new CalculateJob_Mock());

        Map<String, Object> formData = new Map<String, Object>{
            'FamilyState' => '1',
            'SalaryCode' => '1',
            'Salary' => 10000,
            'Gender' => '1'
        };
        String userId = UserInfo.getUserId();

        Test.startTest();
        Map<String, Object> submitResult = FillFormsController.submitFormJob(
            formData,
            userId
        );
        // Call pollFormsJob with the job_id returned from submit
        String jobId = (String) submitResult.get('job_id');
        Map<String, Object> pollResult = FillFormsController.pollFormsJob(
            jobId
        );
        Test.stopTest();

        System.assertEquals(true, (Boolean) submitResult.get('pending'));
        System.assertEquals('abc123', jobId);

        System.assertEquals('done', (String) pollResult.get('status'));
        System.assertEquals(true, (Boolean) pollResult.get('done'));
    }

    // 2) submitFormJob: 422 validation branch
    @isTest
    static void testSubmitFormJob_422Validation() {
        Test.setMock(HttpCalloutMock.class, new Submit422Mock());

        Map<String, Object> formData = new Map<String, Object>{
            'FamilyState' => '1'
        };
        String userId = UserInfo.getUserId();

        Test.startTest();
        Map<String, Object> result = FillFormsController.submitFormJob(
            formData,
            userId
        );
        Test.stopTest();

        System.assertEquals('Validation (422)', (String) result.get('error'));
        System.assertNotEquals(null, result.get('body'));
    }

    // 3) submitFormJob: generic error (non-202, non-422)
    @isTest
    static void testSubmitFormJob_Error() {
        Test.setMock(HttpCalloutMock.class, new SubmitErrorMock());

        Map<String, Object> formData = new Map<String, Object>{
            'Salary' => 5000
        };
        String userId = UserInfo.getUserId();

        Test.startTest();
        Map<String, Object> result = FillFormsController.submitFormJob(
            formData,
            userId
        );
        Test.stopTest();

        System.assertEquals('server error', (String) result.get('error'));
    }

    // 4) pollFormsJob: 200 status=done (direct happy-path test)
    @isTest
    static void testPollFormsJob_Done() {
        Test.setMock(HttpCalloutMock.class, new PollJobMock());

        Test.startTest();
        Map<String, Object> result = FillFormsController.pollFormsJob('xyz');
        Test.stopTest();

        System.assertEquals('done', (String) result.get('status'));
        System.assertEquals(true, (Boolean) result.get('done'));
    }

    // 5) pollFormsJob: non-200 error branch
    @isTest
    static void testPollFormsJob_Error() {
        Test.setMock(HttpCalloutMock.class, new PollJobErrorMock());

        Test.startTest();
        Map<String, Object> result = FillFormsController.pollFormsJob('any');
        Test.stopTest();

        System.assertEquals('boom', (String) result.get('error'));
        System.assertEquals(false, (Boolean) result.get('isError'));
    }

    @isTest
    static void testGetOperationData_existing() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Operation__c op = [SELECT Id FROM Operation__c LIMIT 1];

                Test.startTest();
                Map<String, Object> result = FillFormsController.getOperationData(
                    op.Id
                );
                Test.stopTest();

                System.assertNotEquals(
                    null,
                    result,
                    'Result map should not be null for existing record'
                );
            }
        }
    }

    @isTest
    static void testGetOperationData_notFound() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (!users.isEmpty()) {
            User user = users[0];
            System.runAs(user) {
                Id fakeId = Id.valueOf('006000000000000AAA');

                Test.startTest();
                Map<String, Object> result = FillFormsController.getOperationData(
                    fakeId
                );
                Test.stopTest();

                System.assertEquals(
                    null,
                    result,
                    'Result should be null when no operation found'
                );
            }
        }
    }
}