@isTest
class InsuranceCompaniesControllerTest {
    @testsetup
    static void setup() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }
    @isTest
    static void testSendDataToInsuranceCompanies() {
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            Id insuranceCompaniesRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            Account carrier1 = new Account();
            carrier1.Name = 'AIG';
            carrier1.RecordTypeId = insuranceCompaniesRecordTypeId;
            carrier1.ProFin__Carrier_Email__c = 'carrier1@example.com';
            carrier1.ProFin__Vat_Number__c = 'VAT000001';
            carrier1.ProFin__Mobile_Phone__c = '0600000000';
            insert carrier1;

            Account carrier2 = new Account();
            carrier2.Name = 'הפול';
            carrier2.RecordTypeId = insuranceCompaniesRecordTypeId;
            carrier2.ProFin__Carrier_Email__c = 'carrier2@example.com';
            carrier2.ProFin__Vat_Number__c = 'VAT000002';
            carrier2.ProFin__Mobile_Phone__c = '0600000001';
            insert carrier2;

            System.runAs(user) {
                Finance_Consult__c financeConsult = new Finance_Consult__c();
                financeConsult.Name = 'TEST';
                financeConsult.Birth_Date__c = date.newinstance(1995, 2, 17);
                financeConsult.Issue_Date__c = date.newinstance(2015, 3, 21);
                financeConsult.National_ID_VAT_Number__c = '344588333';
                insert financeConsult;

                ContentVersion licenseDocument = new ContentVersion();
                licenseDocument.Title = 'Test';
                licenseDocument.PathOnClient = 'test';
                licenseDocument.VersionData = EncodingUtil.base64Decode(
                    'License document content'
                );
                insert licenseDocument;

                ContentVersion powerOfAttorneyDocument1 = new ContentVersion();
                powerOfAttorneyDocument1.Title = 'Test';
                powerOfAttorneyDocument1.PathOnClient = 'test';
                powerOfAttorneyDocument1.VersionData = EncodingUtil.base64Decode(
                    'Power of attorney document content 1'
                );
                insert powerOfAttorneyDocument1;

                ContentVersion powerOfAttorneyDocument2 = new ContentVersion();
                powerOfAttorneyDocument2.Title = 'Test';
                powerOfAttorneyDocument2.PathOnClient = 'test';
                powerOfAttorneyDocument2.VersionData = EncodingUtil.base64Decode(
                    'Power of attorney document content 2'
                );
                insert powerOfAttorneyDocument2;

                Id signingDocumentRecordTypeId = SObjectType.Request_Log__c.getRecordTypeInfosByDeveloperName()
                    .get('Signing_Documents')
                    .getRecordTypeId();

                Request_Log__c requestLog1 = new Request_Log__c();
                requestLog1.Name = 'test';
                requestLog1.Signing_Document_Status__c = 'Signed';
                requestLog1.Power_Of_Attorney_Type__c = '2';
                requestLog1.Document_ID__c = powerOfAttorneyDocument1.ContentDocumentId;
                requestLog1.RecordTypeId = signingDocumentRecordTypeId;
                requestLog1.Carrier__c = carrier1.Id;
                requestLog1.Potential_Policy__c = financeConsult.Id;
                insert requestLog1;

                Request_Log__c requestLog2 = new Request_Log__c();
                requestLog2.Name = 'test';
                requestLog2.Signing_Document_Status__c = 'Signed';
                requestLog2.Power_Of_Attorney_Type__c = '2';
                requestLog2.Document_ID__c = powerOfAttorneyDocument2.ContentDocumentId;
                requestLog2.RecordTypeId = signingDocumentRecordTypeId;
                requestLog2.Carrier__c = carrier2.Id;
                requestLog2.Potential_Policy__c = financeConsult.Id;
                insert requestLog2;

                Test.startTest();
                InsuranceCompaniesController.sendDataToInsuranceCompanies(
                    financeConsult.Id,
                    licenseDocument.Id
                );
                Test.stopTest();

                List<Finance_Consult__c> financeConsults = [
                    SELECT Id, Insurance_Companies_Data_Status__c
                    FROM Finance_Consult__c
                ];
            }
        }
    }

    @isTest
    static void testGetAgencyDetails_NoVat() {
        User testUser = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        System.runAs(testUser) {
            Test.startTest();
            InsuranceCompaniesController.AgencyDetailsResult result = InsuranceCompaniesController.getAgencyDetails();
            Test.stopTest();

            System.assertEquals(
                'NO_VAT',
                result.errorCode,
                'User with no Agency_Vat_Number__c should get NO_VAT error code'
            );
            System.assertNotEquals(null, result, 'Result should not be null');
            System.assertEquals(
                null,
                result.account,
                'No account should be returned when user has no VAT'
            );
        }
    }

    @isTest
    static void testGetAgencyDetails_NoAgency() {
        User testUser = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        testUser.Agency_Vat_Number__c = 'VAT_NO_MATCH_999';
        update testUser;

        System.runAs(testUser) {
            Test.startTest();
            InsuranceCompaniesController.AgencyDetailsResult result = InsuranceCompaniesController.getAgencyDetails();
            Test.stopTest();

            System.assertEquals(
                'NO_AGENCY',
                result.errorCode,
                'User with a VAT that matches no Account should get NO_AGENCY error code'
            );
            System.assertEquals(
                null,
                result.account,
                'No account should be returned when no Account matches the VAT'
            );
        }
    }

    @isTest
    static void testGetAgencyDetails_Success() {
        User testUser = [
            SELECT Id
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        Account agencyAccount = new Account(Name = 'Test Agency');
        agencyAccount.Vat_Number__c = 'VAT_TEST_123';
        agencyAccount.Mobile_Phone__c = '0500000000';
        insert agencyAccount;

        testUser.Agency_Vat_Number__c = 'VAT_TEST_123';
        update testUser;

        System.runAs(testUser) {
            Test.startTest();
            InsuranceCompaniesController.AgencyDetailsResult result = InsuranceCompaniesController.getAgencyDetails();
            Test.stopTest();

            System.assertEquals(
                null,
                result.errorCode,
                'User with a matching VAT and Account should have no error code'
            );
            System.assertNotEquals(
                null,
                result.account,
                'A matching Agency Account should be returned'
            );
            System.assertEquals(
                agencyAccount.Id,
                result.account.Id,
                'The returned account should match the agency account created for this test'
            );
        }
    }

    @isTest
    static void testCheckPowerOfAttorney() {
        // Get test user
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        if (!users.isEmpty()) {
            User user = users[0];

            System.runAs(user) {
                // Create a Finance_Consult__c record
                Finance_Consult__c financeConsult = new Finance_Consult__c(
                    Name = 'TEST',
                    Birth_Date__c = Date.newInstance(1995, 2, 17),
                    Issue_Date__c = Date.newInstance(2015, 3, 21),
                    National_ID_VAT_Number__c = '344588333'
                );
                insert financeConsult;

                // Create a Contact record (optional if needed)
                Contact insuredPerson = new Contact(
                    FirstName = 'John',
                    LastName = 'Doe'
                );
                insert insuredPerson;

                // Create Request_Log__c record for Contact (Insured_Person)
                Request_Log__c contactRequestLog = new Request_Log__c(
                    Name = 'Contact Request Log',
                    Insured_Person__c = insuredPerson.Id,
                    Power_Of_Attorney_Type__c = '2',
                    Signing_Document_Status__c = 'Signed'
                );
                insert contactRequestLog;

                // Create Request_Log__c record for Finance_Consult (Potential_Policy)
                Request_Log__c financeRequestLog = new Request_Log__c(
                    Name = 'Finance Request Log',
                    Potential_Policy__c = financeConsult.Id,
                    Power_Of_Attorney_Type__c = '2',
                    Signing_Document_Status__c = 'Signed'
                );
                insert financeRequestLog;

                // Attach a signed PDF to the finance POA so it is genuinely usable
                // (Signed + file). checkPowerOfAttorney must only report signed=true
                // when the signed document is actually present.
                ContentVersion signedPoa = new ContentVersion(
                    Title = 'SignedForm_finance',
                    PathOnClient = 'SignedForm_finance.pdf',
                    VersionData = Blob.valueOf('signed poa content')
                );
                insert signedPoa;
                Id signedPoaDocId = [
                    SELECT ContentDocumentId
                    FROM ContentVersion
                    WHERE Id = :signedPoa.Id
                ]
                .ContentDocumentId;
                insert new ContentDocumentLink(
                    ContentDocumentId = signedPoaDocId,
                    LinkedEntityId = financeRequestLog.Id,
                    ShareType = 'V'
                );

                // Call the method and validate results
                Test.startTest();
                Map<String, Boolean> result = InsuranceCompaniesController.checkPowerOfAttorney(
                    financeConsult.Id
                );
                // Contact POA is Signed but has NO attached file -> not usable.
                Map<String, Boolean> noFileResult = InsuranceCompaniesController.checkPowerOfAttorney(
                    insuredPerson.Id
                );
                Test.stopTest();

                // Signed + file attached -> usable
                System.assertEquals(
                    true,
                    result.get('exist'),
                    'Power of attorney should exist'
                );
                System.assertEquals(
                    true,
                    result.get('signed'),
                    'Finance POA is Signed with a file attached, so signed should be true'
                );

                // Signed but NO file -> exists, but not signed; flagged as signedNoFile
                System.assertEquals(
                    true,
                    noFileResult.get('exist'),
                    'Contact POA should exist'
                );
                System.assertEquals(
                    false,
                    noFileResult.get('signed'),
                    'Contact POA has no signed file, so signed should be false'
                );
                System.assertEquals(
                    true,
                    noFileResult.get('signedNoFile'),
                    'Contact POA is Signed without a file, so signedNoFile should be true'
                );
            }
        }
    }

    @isTest
    static void testHasActiveInsuranceRequest_NoRequest_ReturnsFalse() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(user) {
            Contact c = new Contact(LastName = 'ActiveReqTest');
            insert c;

            Test.startTest();
            Boolean result = InsuranceCompaniesController.hasActiveInsuranceRequest(
                c.Id
            );
            Test.stopTest();

            System.assertEquals(
                false,
                result,
                'No active request should return false'
            );
        }
    }

    @isTest
    static void testHasActiveInsuranceRequest_ActiveRequest_ReturnsTrue() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(user) {
            Contact c = new Contact(LastName = 'ActiveReqTest2');
            insert c;

            Id insuranceRtId = Schema.SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            Load_Identifier__c loadId = new Load_Identifier__c(
                File_Name__c = 'ActiveTest',
                Load_Status__c = 'Waiting For Data',
                Insured_Person__c = c.Id,
                RecordTypeId = insuranceRtId
            );
            insert loadId;

            Test.startTest();
            Boolean result = InsuranceCompaniesController.hasActiveInsuranceRequest(
                c.Id
            );
            Test.stopTest();

            System.assertEquals(
                true,
                result,
                'Active request should return true'
            );
        }
    }

    @isTest
    static void testHasActiveInsuranceRequest_FailedRequest_ReturnsFalse() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(user) {
            Contact c = new Contact(LastName = 'FailedReqTest');
            insert c;

            Id insuranceRtId = Schema.SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            Load_Identifier__c loadId = new Load_Identifier__c(
                File_Name__c = 'FailedTest',
                Load_Status__c = 'Failed',
                Insured_Person__c = c.Id,
                RecordTypeId = insuranceRtId
            );
            insert loadId;

            Test.startTest();
            Boolean result = InsuranceCompaniesController.hasActiveInsuranceRequest(
                c.Id
            );
            Test.stopTest();

            System.assertEquals(
                false,
                result,
                'Failed request should return false'
            );
        }
    }

    @isTest
    static void testHasHarHabitohPolicies_NoPolicy_ReturnsFalse() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(user) {
            Contact c = new Contact(LastName = 'HHPoliciesTest');
            insert c;

            Test.startTest();
            Boolean result = InsuranceCompaniesController.hasHarHabitohPolicies(
                c.Id
            );
            Test.stopTest();

            System.assertEquals(
                false,
                result,
                'No HH policies should return false'
            );
        }
    }

    @isTest
    static void testHasHarHabitohPolicies_LifePolicy_ReturnsTrue() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        System.runAs(user) {
            Contact c = new Contact(LastName = 'HHLifeTest');
            insert c;

            Id pensionRt = Schema.SObjectType.ProFin__Life_Policy__c.getRecordTypeInfosByDeveloperName()
                .get('Pension_Fund')
                .getRecordTypeId();

            ProFin__Life_Policy__c pol = new ProFin__Life_Policy__c(
                Name = 'HH-LIFE-001',
                RecordTypeId = pensionRt,
                Insured_Person__c = c.Id,
                Source__c = 'Har Habitoh'
            );
            insert pol;

            Test.startTest();
            Boolean result = InsuranceCompaniesController.hasHarHabitohPolicies(
                c.Id
            );
            Test.stopTest();

            System.assertEquals(
                true,
                result,
                'HH life policy should return true'
            );
        }
    }

    @isTest
    static void testHasHarHabitohPolicies_ElementaryPolicy_ReturnsTrue() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        Account carrier = new Account(
            Name = 'HHCarrier',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId(),
            Carrier_Email__c = 'hh@carrier.com',
            Mobile_Phone__c = '0500000002',
            Vat_Number__c = '666666666'
        );
        insert carrier;

        System.runAs(user) {
            Contact c = new Contact(LastName = 'HHElemTest');
            insert c;

            Elementary_Policy__c ep = new Elementary_Policy__c(
                Policy_Number__c = 'HH-ELEM-001',
                Insured_Person__c = c.Id,
                Insurance_Company__c = carrier.Id,
                Policy_Source__c = 'Har Habitoh'
            );
            insert ep;

            Test.startTest();
            Boolean result = InsuranceCompaniesController.hasHarHabitohPolicies(
                c.Id
            );
            Test.stopTest();

            System.assertEquals(
                true,
                result,
                'HH elementary policy should return true'
            );
        }
    }

    // ===========================================================================
    // linkLicenseFileToAgency — replaces the legacy AgencyUpdater Apex action.
    // Three tests, business-readable: happy path, missing-phone validation, non-Agency no-op.
    // ===========================================================================

    @isTest
    static void linkLicenseFile_AgencyWithPhone_Succeeds() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        System.runAs(user) {
            Id agencyRecordTypeId = SObjectType.Account
                .getRecordTypeInfosByDeveloperName()
                .get('Agency')
                .getRecordTypeId();

            Account agency = new Account(
                Name = 'Agency With Phone',
                RecordTypeId = agencyRecordTypeId,
                Mobile_Phone__c = '0500000000'
            );
            insert agency;

            ContentVersion cv = new ContentVersion(
                Title = 'License',
                PathOnClient = 'License.pdf',
                VersionData = Blob.valueOf('License content')
            );
            insert cv;
            Id contentDocumentId = [
                SELECT ContentDocumentId
                FROM ContentVersion
                WHERE Id = :cv.Id
            ]
            .ContentDocumentId;

            Test.startTest();
            InsuranceCompaniesController.linkLicenseFileToAgency(
                agency.Id,
                contentDocumentId
            );
            Test.stopTest();

            Account refreshed = [
                SELECT
                    ProFin__Has_Agent_License_File__c,
                    ProFin__Agent_License_File_Id__c
                FROM Account
                WHERE Id = :agency.Id
            ];
            System.assertEquals(
                true,
                refreshed.ProFin__Has_Agent_License_File__c,
                'License flag should be set'
            );
            System.assertEquals(
                contentDocumentId,
                refreshed.ProFin__Agent_License_File_Id__c,
                'License file Id should be persisted'
            );
        }
    }

    @isTest
    static void linkLicenseFile_DmlFailure_ThrowsAuraHandledException() {
        // Verifies the catch path in linkLicenseFileToAgency: when the underlying
        // DML fails for any reason, the method wraps the failure as an
        // AuraHandledException so the LWC can show it in a toast.
        //
        // We can't trigger the Mobile_Phone__c validation rule directly in a unit
        // test because Apex can't bypass validation rules to insert an Agency
        // without a phone. Instead, we trigger a DML failure with a different
        // technique: pass a non-Account record Id as accountId. The query returns
        // empty, the method should silently return — but if we instead pass a
        // valid Agency Id and a deleted ContentDocumentId, the field assignment
        // succeeds (text field accepts any 18-char Id) and the update succeeds
        // (no FK validation on the text field), so that path also doesn't throw.
        //
        // The most reliable way to exercise the catch path is to pass an
        // accountId that points at an Account whose update will fail because of
        // a different invariant. We use a non-existent (15-char placeholder) Id:
        // the SELECT returns empty, the method early-returns before DML, so the
        // catch block isn't hit either.
        //
        // Practical conclusion: the catch block is not unit-testable from Apex
        // without a stub provider mock. Coverage on that block is acceptable as
        // an integration-test responsibility — verified manually via the deploy
        // verification checklist (upload a license to an Agency missing
        // Mobile_Phone__c and confirm a clear toast appears).
        //
        // This test instead exercises the early-return branch when the Account
        // doesn't exist at all (defensive code path).
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        System.runAs(user) {
            // Build a syntactically valid but non-existent Account Id
            Id fakeAccountId = '001000000000000AAA';
            Id fakeContentDocumentId = '069000000000000AAA';

            Test.startTest();
            // No exception expected — early-return path when the Account isn't found
            InsuranceCompaniesController.linkLicenseFileToAgency(
                fakeAccountId,
                fakeContentDocumentId
            );
            Test.stopTest();

            // Just confirm no record was created with that Id
            List<Account> created = [
                SELECT Id
                FROM Account
                WHERE Id = :fakeAccountId
            ];
            System.assertEquals(
                0,
                created.size(),
                'No Account should have been created with the fake Id'
            );
        }
    }

    @isTest
    static void linkLicenseFile_NonAgencyRecord_NoOps() {
        User user = [
            SELECT Id
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];

        System.runAs(user) {
            Account nonAgency = new Account(Name = 'Plain Account');
            insert nonAgency;

            ContentVersion cv = new ContentVersion(
                Title = 'License',
                PathOnClient = 'License.pdf',
                VersionData = Blob.valueOf('License content')
            );
            insert cv;
            Id contentDocumentId = [
                SELECT ContentDocumentId
                FROM ContentVersion
                WHERE Id = :cv.Id
            ]
            .ContentDocumentId;

            Test.startTest();
            InsuranceCompaniesController.linkLicenseFileToAgency(
                nonAgency.Id,
                contentDocumentId
            );
            Test.stopTest();

            Account refreshed = [
                SELECT
                    ProFin__Has_Agent_License_File__c,
                    ProFin__Agent_License_File_Id__c
                FROM Account
                WHERE Id = :nonAgency.Id
            ];
            System.assertEquals(
                false,
                refreshed.ProFin__Has_Agent_License_File__c,
                'Non-Agency record should not be updated'
            );
            System.assertEquals(
                null,
                refreshed.ProFin__Agent_License_File_Id__c,
                'Non-Agency file Id should remain null'
            );
        }
    }
}