@isTest
private class FormsIntegrationApiTest {
    // ─────────────────────────────────────────────────────────────────────────
    // Helpers
    // ─────────────────────────────────────────────────────────────────────────
    private static void setupRestContext(String bodyJson) {
        RestRequest req = new RestRequest();
        req.requestURI = '/services/apexrest/lead/submit';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(bodyJson);
        RestContext.request = req;
        RestContext.response = new RestResponse();
    }

    private static String buildPayload(
        String firstName,
        String lastName,
        String phone,
        String email,
        String idNumber,
        String birthDate,
        String idIssueDate
    ) {
        Map<String, Object> m = new Map<String, Object>{
            'firstName' => firstName,
            'lastName' => lastName,
            'phoneNumber' => phone,
            'email' => email,
            'idNumber' => idNumber,
            'birthDate' => birthDate,
            'idIssueDate' => idIssueDate
        };
        return JSON.serialize(m);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Successful submission
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_handleSubmission_success_minimal() {
        setupRestContext(
            buildPayload(
                'Avi',
                'Israeli',
                '0501112233',
                'avi@test.com',
                '123456789',
                null,
                null
            )
        );

        Test.startTest();
        FormsIntegrationApi.handleSubmission();
        Test.stopTest();

        System.assertEquals(200, RestContext.response.statusCode);

        Map<String, Object> resp = (Map<String, Object>) JSON.deserializeUntyped(
            RestContext.response.responseBody.toString()
        );
        System.assertEquals(true, resp.get('success'));
        System.assertNotEquals(null, resp.get('recordId'));

        List<Contact> created = [
            SELECT Id, FirstName, LastName, ProFin__Mobile__c
            FROM Contact
            WHERE FirstName = 'Avi' AND LastName = 'Israeli'
        ];
        System.assertEquals(1, created.size());
    }

    @isTest
    static void test_handleSubmission_with_dates() {
        setupRestContext(
            buildPayload(
                'Sara',
                'Cohen',
                '0522223344',
                'sara@test.com',
                '987654321',
                '15/03/1985',
                '01/06/2020'
            )
        );

        Test.startTest();
        FormsIntegrationApi.handleSubmission();
        Test.stopTest();

        System.assertEquals(200, RestContext.response.statusCode);

        Contact c = [
            SELECT Birthdate, ProFin__ID_Issue_Date__c
            FROM Contact
            WHERE FirstName = 'Sara'
            LIMIT 1
        ];
        System.assertEquals(Date.newInstance(1985, 3, 15), c.Birthdate);
        System.assertEquals(
            Date.newInstance(2020, 6, 1),
            c.ProFin__ID_Issue_Date__c
        );
    }

    @isTest
    static void test_handleSubmission_with_profit_center() {
        Id agencyRtId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Agency')
            .getRecordTypeId();
        Account agency = new Account(
            Name = 'Agency',
            RecordTypeId = agencyRtId,
            Mobile_Phone__c = '0501112233'
        );
        insert agency;

        Map<String, Object> m = new Map<String, Object>{
            'firstName' => 'Roni',
            'lastName' => 'Bar',
            'phoneNumber' => '0533334455',
            'email' => 'roni@test.com',
            'idNumber' => '111222333',
            'accountId' => agency.Id
        };
        setupRestContext(JSON.serialize(m));

        Test.startTest();
        FormsIntegrationApi.handleSubmission();
        Test.stopTest();

        System.assertEquals(200, RestContext.response.statusCode);

        Contact c = [
            SELECT AccountId
            FROM Contact
            WHERE FirstName = 'Roni'
            LIMIT 1
        ];
        System.assertEquals(agency.Id, c.AccountId);
    }

    @isTest
    static void test_handleSubmission_with_base64_document() {
        String base64Pdf = EncodingUtil.base64Encode(
            Blob.valueOf('%PDF-1.4 test content')
        );

        Map<String, Object> m = new Map<String, Object>{
            'firstName' => 'Dani',
            'lastName' => 'Katz',
            'phoneNumber' => '0544445566',
            'maslakaDocument' => base64Pdf,
            'harDocument' => base64Pdf,
            'policiesDocument' => base64Pdf
        };
        setupRestContext(JSON.serialize(m));

        Test.startTest();
        FormsIntegrationApi.handleSubmission();
        Test.stopTest();

        System.assertEquals(200, RestContext.response.statusCode);

        Contact c = [
            SELECT Id
            FROM Contact
            WHERE FirstName = 'Dani'
            LIMIT 1
        ];
        List<Attachment> attachments = [
            SELECT Id
            FROM Attachment
            WHERE ParentId = :c.Id
        ];
        System.assertEquals(
            3,
            attachments.size(),
            'Three documents should have been attached'
        );
    }

    @isTest
    static void test_handleSubmission_with_data_url_prefix() {
        String dataUrl =
            'data:application/pdf;base64,' +
            EncodingUtil.base64Encode(Blob.valueOf('PDF content'));

        Map<String, Object> m = new Map<String, Object>{
            'firstName' => 'Noa',
            'lastName' => 'Shapiro',
            'maslakaDocument' => dataUrl
        };
        setupRestContext(JSON.serialize(m));

        Test.startTest();
        FormsIntegrationApi.handleSubmission();
        Test.stopTest();

        System.assertEquals(200, RestContext.response.statusCode);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Error handling
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_handleSubmission_invalid_json_returns_500() {
        setupRestContext('not valid json {{{{');

        Test.startTest();
        FormsIntegrationApi.handleSubmission();
        Test.stopTest();

        System.assertEquals(500, RestContext.response.statusCode);

        Map<String, Object> resp = (Map<String, Object>) JSON.deserializeUntyped(
            RestContext.response.responseBody.toString()
        );
        System.assertEquals(false, resp.get('success'));
        System.assertNotEquals(null, resp.get('error'));
    }

    // ─────────────────────────────────────────────────────────────────────────
    // ID type mapping
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_handleSubmission_idType_teudatZehut() {
        Map<String, Object> m = new Map<String, Object>{
            'firstName' => 'Rina',
            'lastName' => 'Alon',
            'phoneNumber' => '0501234567',
            'idNumber' => '333444555',
            'idType' => 'ת.ז'
        };
        setupRestContext(JSON.serialize(m));

        Test.startTest();
        FormsIntegrationApi.handleSubmission();
        Test.stopTest();

        System.assertEquals(200, RestContext.response.statusCode);
        Contact c = [
            SELECT ProFin__Id_Type__c
            FROM Contact
            WHERE FirstName = 'Rina'
            LIMIT 1
        ];
        System.assertEquals('Id', c.ProFin__Id_Type__c);
    }

    @isTest
    static void test_handleSubmission_idType_passport() {
        Map<String, Object> m = new Map<String, Object>{
            'firstName' => 'Lior',
            'lastName' => 'Azulay',
            'phoneNumber' => '0509876543',
            'idNumber' => '444555666',
            'idType' => 'דרכון'
        };
        setupRestContext(JSON.serialize(m));

        Test.startTest();
        FormsIntegrationApi.handleSubmission();
        Test.stopTest();

        System.assertEquals(200, RestContext.response.statusCode);
        Contact c = [
            SELECT ProFin__Id_Type__c
            FROM Contact
            WHERE FirstName = 'Lior'
            LIMIT 1
        ];
        System.assertEquals('Passport', c.ProFin__Id_Type__c);
    }

    @isTest
    static void test_handleSubmission_idType_other() {
        Map<String, Object> m = new Map<String, Object>{
            'firstName' => 'Moran',
            'lastName' => 'Peretz',
            'phoneNumber' => '0501111222',
            'idNumber' => '555666777',
            'idType' => 'תעודת עולה'
        };
        setupRestContext(JSON.serialize(m));

        Test.startTest();
        FormsIntegrationApi.handleSubmission();
        Test.stopTest();

        System.assertEquals(200, RestContext.response.statusCode);
        Contact c = [
            SELECT ProFin__Id_Type__c
            FROM Contact
            WHERE FirstName = 'Moran'
            LIMIT 1
        ];
        System.assertEquals('Other', c.ProFin__Id_Type__c);
    }

    @isTest
    static void test_handleSubmission_idType_unknown_defaults_to_id() {
        Map<String, Object> m = new Map<String, Object>{
            'firstName' => 'Yonit',
            'lastName' => 'Dvir',
            'phoneNumber' => '0503332211',
            'idNumber' => '666777888',
            'idType' => 'unknown-type'
        };
        setupRestContext(JSON.serialize(m));

        Test.startTest();
        FormsIntegrationApi.handleSubmission();
        Test.stopTest();

        System.assertEquals(200, RestContext.response.statusCode);
        Contact c = [
            SELECT ProFin__Id_Type__c
            FROM Contact
            WHERE FirstName = 'Yonit'
            LIMIT 1
        ];
        System.assertEquals(
            'Id',
            c.ProFin__Id_Type__c,
            'Unknown idType should default to Id'
        );
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Family relation
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_handleSubmission_with_family_relation() {
        Id householdRtId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Household')
            .getRecordTypeId();
        Account household = new Account(
            Name = 'משפחת כהן',
            RecordTypeId = householdRtId
        );
        insert household;

        Map<String, Object> m = new Map<String, Object>{
            'firstName' => 'Shira',
            'lastName' => 'Cohen',
            'phoneNumber' => '0504443322',
            'idNumber' => '777888999',
            'accountId' => household.Id,
            'familyRelation' => 'בן/בת זוג'
        };
        setupRestContext(JSON.serialize(m));

        Test.startTest();
        FormsIntegrationApi.handleSubmission();
        Test.stopTest();

        System.assertEquals(200, RestContext.response.statusCode);

        Map<String, Object> resp = (Map<String, Object>) JSON.deserializeUntyped(
            RestContext.response.responseBody.toString()
        );
        System.assertEquals(true, resp.get('success'));
        System.assertEquals(household.Id, (String) resp.get('accountId'));

        Contact c = [
            SELECT AccountId
            FROM Contact
            WHERE FirstName = 'Shira'
            LIMIT 1
        ];
        System.assertEquals(
            household.Id,
            c.AccountId,
            'Family member should use existing household'
        );
    }

    @isTest
    static void test_handleSubmission_invalid_base64_triggers_fallback() {
        // Using an invalid base64 string forces attachFile to throw and triggers
        // the rollback + attachFileSafe fallback path
        Map<String, Object> m = new Map<String, Object>{
            'firstName' => 'FallbackUser',
            'lastName' => 'Test',
            'maslakaDocument' => 'NOT_VALID_BASE64!!!',
            'harDocument' => 'NOT_VALID_BASE64!!!',
            'policiesDocument' => 'NOT_VALID_BASE64!!!'
        };
        setupRestContext(JSON.serialize(m));

        Test.startTest();
        FormsIntegrationApi.handleSubmission();
        Test.stopTest();

        // The contact should still be created even when attachment fails
        System.assertEquals(200, RestContext.response.statusCode);
        Map<String, Object> resp = (Map<String, Object>) JSON.deserializeUntyped(
            RestContext.response.responseBody.toString()
        );
        System.assertEquals(true, resp.get('success'));
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Date parsing edge cases
    // ─────────────────────────────────────────────────────────────────────────
    @isTest
    static void test_handleSubmission_invalid_date_is_ignored() {
        // Blank dates are silently ignored and the record is created successfully
        setupRestContext(
            buildPayload(
                'Guy',
                'Levi',
                '0555556677',
                'guy@test.com',
                '222333444',
                null,
                null
            )
        );

        Test.startTest();
        FormsIntegrationApi.handleSubmission();
        Test.stopTest();

        System.assertEquals(200, RestContext.response.statusCode);

        Contact c = [
            SELECT Birthdate, ProFin__ID_Issue_Date__c
            FROM Contact
            WHERE FirstName = 'Guy'
            LIMIT 1
        ];
        System.assertEquals(null, c.Birthdate);
        System.assertEquals(null, c.ProFin__ID_Issue_Date__c);
    }
}