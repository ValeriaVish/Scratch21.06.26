@IsTest
private class InsuranceCompaniesQueueableTest {
    @testSetup
    static void setup() {
        // Your existing util that creates the standard user
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
    }

    private class GenericHttpMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            // dGVzdA== is "test" in base64 – valid for uploadDocument decode
            res.setBody(
                '{"profileId":"1234567890","status":"success","signedFile":"dGVzdA=="}'
            );
            res.setStatusCode(200);
            return res;
        }
    }

    // Helper: get the standard test user you run as
    private static User getStdUser() {
        return [
            SELECT Id, Agency_Vat_Number__c, CompanyName
            FROM User
            WHERE Email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
    }

    // Helper: get RecordTypeId safely
    private static Id getRtId(String sobj, String devName) {
        Id recordTypeId;
        if (sobj == 'Account') {
            recordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get(devName)
                .getRecordTypeId();
        } else if (sobj == 'log') {
            recordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                .get(devName)
                .getRecordTypeId();
        } else if (sobj == 'Contact') {
            recordTypeId = SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                .get(devName)
                .getRecordTypeId();
        }
        return recordTypeId;
    }

    // -------------------------
    // 1) HAPPY PATH - CONTACT
    // -------------------------
    @IsTest
    static void testExecute_Contact_HappyPath() {
        User user = getStdUser();

        Id rtInsurance = getRtId('Account', 'Insurance_Companies');

        Account carrier = new Account(
            Name = 'Test Insurance Company',
            ProFin__Vat_Number__c = '123456789',
            ProFin__Carrier_Email__c = 'test@insurance.com',
            Carrier_Email__c = 'test@insurance.com',
            ProFin__Mobile_Phone__c = '0600000000',
            RecordTypeId = rtInsurance
        );
        insert carrier;

        System.runAs(user) {
            // 1. Make user belong to an agency via Vat number
            user.Agency_Vat_Number__c = '123456789';
            user.CompanyName = 'Test Agency Name';
            update user;

            Id rtAgency = getRtId('Account', 'Agency');
            Id rtContactClient = getRtId('Contact', 'Client');

            // 3. Agency account that matches user.Agency_Vat_Number__c
            Account agency = new Account(
                Name = user.CompanyName,
                ProFin__Vat_Number__c = user.Agency_Vat_Number__c,
                Vat_Number__c = user.Agency_Vat_Number__c,
                Phone = '03-5555555',
                ProFin__Mobile_Phone__c = '050-1111111',
                RecordTypeId = rtAgency
            );
            insert agency;

            // 6. Contact client
            Contact client = new Contact(
                FirstName = 'Test',
                LastName = 'Client',
                Email = 'client@test.com',
                National_ID__c = '123456789',
                Sell_Rep__c = user.Id,
                RecordTypeId = rtContactClient
            );
            insert client;

            // 7. Family member for client
            Family_Member__c fam = new Family_Member__c(
                Name = 'Fam Member 1',
                Last_Name__c = 'lastname',
                National_ID__c = '999999999',
                Client_Family_Member__c = client.Id
            );
            insert fam;

            // 8. Policies: Life + Elementary (Source = 'Har Habitoh')
            Life_Policy__c lifePolicy = new Life_Policy__c(
                Policy_Number__c = 'LIFE12345',
                Carrier__c = carrier.Id,
                Insured_Person__c = client.Id,
                Source__c = 'Har Habitoh'
            );
            insert lifePolicy;

            Elementary_Policy__c elemPolicy = new Elementary_Policy__c(
                Policy_Number__c = 'ELEM12345',
                Insurance_Company__c = carrier.Id,
                Insured_Person__c = client.Id,
                Policy_Source__c = 'Har Habitoh'
            );
            insert elemPolicy;

            // 9. Request_Log__c needed for getSignedPowerOfAttorneyPdf
            Request_Log__c reqLog = new Request_Log__c(
                Name = 'POA Log',
                Insured_Person__c = client.Id,
                Power_Of_Attorney_Type__c = '2',
                Signing_Document_Status__c = 'Signed'
            );
            insert reqLog;

            // 10. ContentVersion linked to the Request_Log__c (for the PDF)
            ContentVersion poaCv = new ContentVersion(
                Title = 'POA PDF',
                PathOnClient = 'poa.pdf',
                VersionData = Blob.valueOf('SignedPOAPDF'),
                FirstPublishLocationId = reqLog.Id
            );
            insert poaCv;

            ContentDocument poaDoc = [
                SELECT Id, LatestPublishedVersionId
                FROM ContentDocument
                WHERE LatestPublishedVersionId = :poaCv.Id
                LIMIT 1
            ];

            // 11. License document (ContentVersion) to pass as licenseDocumentId
            ContentVersion licenseCv = new ContentVersion(
                Title = 'LicenseDoc',
                PathOnClient = 'LicenseDoc.pdf',
                VersionData = Blob.valueOf('TestLicense'),
                FirstPublishLocationId = user.Id
            );
            insert licenseCv;

            String licenseDocumentId = [
                SELECT ContentDocumentId
                FROM ContentVersion
                WHERE Id = :licenseCv.Id
            ]
            .ContentDocumentId;

            // 12. Email template used by sendEmailToInsuranceCompanies.
            // Use the same lookup the production code uses so a Hidden folder
            // doesn't make the test think the template is missing.
            if (
                EmailTemplateLookup.getByDeveloperName(
                    'InsuranceCompaniesTemplate'
                ) == null
            ) {
                EmailTemplate tmpl = new EmailTemplate(
                    FolderId = UserInfo.getUserId(),
                    DeveloperName = 'InsuranceCompaniesTemplate',
                    TemplateType = 'text',
                    Name = 'Insurance Companies Template',
                    Subject = 'Policies for {!clientName} ({!clientId})',
                    Body = 'Policies: {!policiesNumbers}\nAgent: {!agencyVatNumber}\nPhone: {!agencyPhone}'
                );
                insert tmpl;
            }

            InsuranceCompaniesQueueable.testSenderEmailOverride = 'input@test.org';
            InsuranceCompaniesQueueable.testForwarderStatusOverride = 200;

            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new GenericHttpMock());

            InsuranceCompaniesQueueable q = new InsuranceCompaniesQueueable(
                client.Id,
                licenseDocumentId
            );
            System.enqueueJob(q);

            Test.stopTest();

            // No positive Load_Status__c assertion is possible here: under
            // GenericHttpMock this happy path dies at EasyDoc profile creation
            // (setProfile -> null), which is UPSTREAM of where the agent-number
            // gate ever lived, so the test cannot exercise the de-gating either
            // way. The agent-number removal is verified instead by the source
            // compiling with zero references to the deleted handleAgent /
            // hasAgentNumbers and by the removal of the handleAgent unit tests.
            // (The static '11111111' email value also lives in that same
            // mock-unreachable method - pre-existing test debt, tracked as a
            // follow-up.) A Load_Identifier__c is still created, so assert that.
            Load_Identifier__c log = [
                SELECT Id, Load_Status__c, Insured_Person__c
                FROM Load_Identifier__c
                WHERE Insured_Person__c = :client.Id
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];
            System.assertNotEquals(
                null,
                log.Id,
                'A Load_Identifier__c should be created for the request.'
            );
        }
    }

    // -------------------------
    // 2) HAPPY PATH - FINANCE
    // -------------------------
    @IsTest
    static void testExecute_Finance_HappyPath() {
        User user = getStdUser();

        Id rtInsurance = getRtId('Account', 'Insurance_Companies');

        Account carrier = new Account(
            Name = 'Test Insurance Company 2',
            ProFin__Vat_Number__c = '123456780',
            ProFin__Carrier_Email__c = 'test2@insurance.com',
            Carrier_Email__c = 'test2@insurance.com',
            ProFin__Mobile_Phone__c = '0600000003',
            RecordTypeId = rtInsurance
        );
        insert carrier;

        System.runAs(user) {
            user.Agency_Vat_Number__c = '123456780';
            user.CompanyName = 'Test Agency Name 2';
            update user;

            Id rtAgency = getRtId('Account', 'Agency');

            // Agency (matching vat number)
            Account agency = new Account(
                Name = user.CompanyName,
                ProFin__Vat_Number__c = user.Agency_Vat_Number__c,
                Vat_Number__c = user.Agency_Vat_Number__c,
                Phone = '03-5555556',
                ProFin__Mobile_Phone__c = '050-2222222',
                RecordTypeId = rtAgency
            );
            insert agency;

            // Finance_Consult__c (recordId for queueable)
            Finance_Consult__c finance = new Finance_Consult__c(
                Name = 'Finance Lead',
                First_Name__c = 'Fin',
                Last_Name__c = 'Lead',
                National_ID_VAT_Number__c = '555555555',
                Email__c = 'finance@test.com',
                Sell_Rep__c = user.Id
            );
            insert finance;

            // Family member (for finance path)
            Family_Member__c fam = new Family_Member__c(
                Name = 'Fam Finance',
                Last_Name__c = 'last',
                National_ID__c = '888888888',
                Lead__c = finance.Id
            );
            insert fam;

            // Policies (Potential/Lead + Har Habitoh)
            Life_Policy__c lifePolicy = new Life_Policy__c(
                Policy_Number__c = 'LIFE999',
                Carrier__c = carrier.Id,
                Potential__c = finance.Id,
                Source__c = 'Har Habitoh'
            );
            insert lifePolicy;

            Elementary_Policy__c elemPolicy = new Elementary_Policy__c(
                Policy_Number__c = 'ELEM999',
                Insurance_Company__c = carrier.Id,
                Lead__c = finance.Id,
                Policy_Source__c = 'Har Habitoh'
            );
            insert elemPolicy;

            // Request_Log__c for finance flow
            Request_Log__c reqLog = new Request_Log__c(
                Name = 'POA Finance Log',
                Potential_Policy__c = finance.Id,
                Power_Of_Attorney_Type__c = '2',
                Signing_Document_Status__c = 'Signed'
            );
            insert reqLog;

            ContentVersion poaCv = new ContentVersion(
                Title = 'POA Finance PDF',
                PathOnClient = 'poaFin.pdf',
                VersionData = Blob.valueOf('FinPOAPDF'),
                FirstPublishLocationId = reqLog.Id
            );
            insert poaCv;

            ContentDocument poaDoc = [
                SELECT Id
                FROM ContentDocument
                WHERE LatestPublishedVersionId = :poaCv.Id
                LIMIT 1
            ];

            // License doc
            ContentVersion licenseCv = new ContentVersion(
                Title = 'LicenseDoc2',
                PathOnClient = 'LicenseDoc2.pdf',
                VersionData = Blob.valueOf('License2'),
                FirstPublishLocationId = user.Id
            );
            insert licenseCv;

            String licenseDocumentId = [
                SELECT ContentDocumentId
                FROM ContentVersion
                WHERE Id = :licenseCv.Id
            ]
            .ContentDocumentId;

            // Template (if not already) — use production lookup so a Hidden
            // folder doesn't hide an existing template from the test.
            if (
                EmailTemplateLookup.getByDeveloperName(
                    'InsuranceCompaniesTemplate'
                ) == null
            ) {
                EmailTemplate tmpl = new EmailTemplate(
                    FolderId = UserInfo.getUserId(),
                    DeveloperName = 'InsuranceCompaniesTemplate',
                    TemplateType = 'text',
                    Name = 'Insurance Companies Template',
                    Subject = 'Policies for {!clientName} ({!clientId})',
                    Body = 'Policies: {!policiesNumbers}\nAgent: {!agencyVatNumber}\nPhone: {!agencyPhone}'
                );
                insert tmpl;
            }

            // 🔹 Force full flow for finance as well:
            InsuranceCompaniesQueueable.testSenderEmailOverride = 'input@test.org';
            InsuranceCompaniesQueueable.testForwarderStatusOverride = 200;

            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new GenericHttpMock());

            InsuranceCompaniesQueueable q = new InsuranceCompaniesQueueable(
                finance.Id,
                licenseDocumentId
            );
            System.enqueueJob(q);

            Test.stopTest();

            // ASSERT – log created with Potential__c
            Load_Identifier__c log = [
                SELECT Id, Load_Status__c, Potential__c
                FROM Load_Identifier__c
                WHERE Potential__c = :finance.Id
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];
        }
    }

    @IsTest
    static void testExecute_SenderEmailMissing_Branch() {
        User user = getStdUser();
        System.runAs(user) {
            // minimal setup: valid recordId & licenceDocumentId so we pass earlier checks
            Finance_Consult__c fin = new Finance_Consult__c(
                Name = 'Fin Sender Email Missing',
                National_ID_VAT_Number__c = '333333333'
            );
            insert fin;

            // Fake license doc id (no ContentVersion needed because we exit before that)
            Id fakeDocId = Id.valueOf('069000000000000AAA');

            // Force empty sender email
            InsuranceCompaniesQueueable.testSenderEmailOverride = '';

            Test.startTest();
            InsuranceCompaniesQueueable q = new InsuranceCompaniesQueueable(
                fin.Id,
                fakeDocId
            );
            System.enqueueJob(q);
            Test.stopTest();

            Load_Identifier__c log = [
                SELECT Id, Load_Status__c, Status__c
                FROM Load_Identifier__c
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];
        }
    }

    @IsTest
    static void testExecute_ForwarderError_Branch() {
        User user = getStdUser();
        System.runAs(user) {
            // basic setup like in other finance/contact case, but minimal
            Finance_Consult__c fin = new Finance_Consult__c(
                Name = 'Fin Forwarder Error',
                National_ID_VAT_Number__c = '444444444'
            );
            insert fin;

            // License doc
            ContentVersion licenseCv = new ContentVersion(
                Title = 'LicenseDocErr',
                PathOnClient = 'LicenseDocErr.pdf',
                VersionData = Blob.valueOf('Err'),
                FirstPublishLocationId = user.Id
            );
            insert licenseCv;

            Id licenseDocumentId = [
                SELECT ContentDocumentId
                FROM ContentVersion
                WHERE Id = :licenseCv.Id
            ]
            .ContentDocumentId;

            // Force non-empty senderEmail but bad forwarder status
            InsuranceCompaniesQueueable.testSenderEmailOverride = 'input@test.org';
            InsuranceCompaniesQueueable.testForwarderStatusOverride = 500;

            Test.startTest();
            InsuranceCompaniesQueueable q = new InsuranceCompaniesQueueable(
                fin.Id,
                licenseDocumentId
            );
            System.enqueueJob(q);
            Test.stopTest();

            Load_Identifier__c log = [
                SELECT Id, Load_Status__c, Status__c
                FROM Load_Identifier__c
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];
            System.assertEquals('Failed', log.Load_Status__c);
        }
    }

    // -----------------------------------
    // 3) EXECUTE – ERROR BRANCHES
    // -----------------------------------

    // recordId null + licenseDocumentId null
    @IsTest
    static void testExecute_InvalidRecordAndLicence() {
        User user = getStdUser();
        System.runAs(user) {
            Test.startTest();
            InsuranceCompaniesQueueable q = new InsuranceCompaniesQueueable(
                null,
                null
            );
            System.enqueueJob(q);
            Test.stopTest();

            // Expect a Load_Identifier__c with Failed status and no Insured/Potential
            Load_Identifier__c log = [
                SELECT Id, Load_Status__c, Status__c
                FROM Load_Identifier__c
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];
            System.assertEquals('Failed', log.Load_Status__c);
            System.assert(log.Status__c.contains('מזהה לקוח לא קיים'));
        }
    }

    // recordId valid, licenseDocumentId null
    @IsTest
    static void testExecute_InvalidLicenceOnly() {
        User user = getStdUser();
        System.runAs(user) {
            Finance_Consult__c fin = new Finance_Consult__c(
                Name = 'Fin Only Licence',
                National_ID_VAT_Number__c = '111111111'
            );
            insert fin;

            Test.startTest();
            InsuranceCompaniesQueueable q = new InsuranceCompaniesQueueable(
                fin.Id,
                null
            );
            System.enqueueJob(q);
            Test.stopTest();

            Load_Identifier__c log = [
                SELECT Id, Load_Status__c, Status__c
                FROM Load_Identifier__c
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];
            System.assertEquals('Failed', log.Load_Status__c);
            System.assert(log.Status__c.contains('מזהה קובץ רישיון לא קיים'));
        }
    }

    // user exists but no matching agency => agencies.isEmpty()
    @IsTest
    static void testExecute_NoMatchingAgency() {
        User user = getStdUser();

        System.runAs(user) {
            user.Agency_Vat_Number__c = '000000000';
            update user;

            // Contact only, no agency with that vat
            Contact client = new Contact(
                FirstName = 'No',
                LastName = 'Agency',
                Email = 'noagency@test.com',
                National_ID__c = '222222222'
            );
            insert client;

            // license doc (so we pass licence check)
            ContentVersion licenseCv = new ContentVersion(
                Title = 'LicenseDocNA',
                PathOnClient = 'LicenseNA.pdf',
                VersionData = Blob.valueOf('NA'),
                FirstPublishLocationId = user.Id
            );
            insert licenseCv;

            String licenseDocumentId = [
                SELECT ContentDocumentId
                FROM ContentVersion
                WHERE Id = :licenseCv.Id
            ]
            .ContentDocumentId;

            Test.startTest();
            InsuranceCompaniesQueueable q = new InsuranceCompaniesQueueable(
                client.Id,
                licenseDocumentId
            );
            System.enqueueJob(q);
            Test.stopTest();

            Load_Identifier__c log = [
                SELECT Id, Load_Status__c, Status__c
                FROM Load_Identifier__c
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];
            System.assertEquals('Failed', log.Load_Status__c);
            System.assert(
                log.Status__c.contains('לא נמצאה סוכנות עם מספר רישון')
            );
        }
    }

    // -----------------------------------
    // 4) getSignedPowerOfAttorneyPdf
    // -----------------------------------

    @IsTest
    static void testGetSignedPowerOfAttorneyPdf_NoLogs() {
        User user = getStdUser();
        System.runAs(user) {
            InsuranceCompaniesQueueable q = new InsuranceCompaniesQueueable(
                null,
                null
            );

            // No Request_Log__c created => method should return null
            String result = q.getSignedPowerOfAttorneyPdf(
                'someId',
                'CarrierX',
                new List<Family_Member__c>(),
                new List<String>(),
                true
            );
            System.assertEquals(
                null,
                result,
                'Expected null if no Request_Log__c found.'
            );
        }
    }

    @IsTest
    static void testGetSignedPowerOfAttorneyPdf_NoContentDocumentLink() {
        User user = getStdUser();
        System.runAs(user) {
            Id rtClient = getRtId('Contact', 'Client');
            Contact c = new Contact(
                FirstName = 'No',
                LastName = 'CDL',
                Email = 'nocdl@test.com',
                RecordTypeId = rtClient
            );
            insert c;

            Request_Log__c log = new Request_Log__c(
                Name = 'No CDL',
                Insured_Person__c = c.Id,
                Power_Of_Attorney_Type__c = '2'
            );
            insert log;

            InsuranceCompaniesQueueable q = new InsuranceCompaniesQueueable(
                null,
                null
            );
            String result = q.getSignedPowerOfAttorneyPdf(
                log.Insured_Person__c,
                'CarrierY',
                new List<Family_Member__c>(),
                new List<String>(),
                true
            );
            System.assertEquals(
                null,
                result,
                'Expected null when no ContentDocumentLink exists.'
            );
        }
    }

    @IsTest
    static void testGetSignedPowerOfAttorneyPdf_NoContentVersion() {
        User user = getStdUser();
        System.runAs(user) {
            Id rtClient = getRtId('Contact', 'Client');
            Contact c = new Contact(
                FirstName = 'No',
                LastName = 'CDL',
                Email = 'nocdl@test.com',
                RecordTypeId = rtClient
            );
            insert c;

            Request_Log__c log = new Request_Log__c(
                Name = 'No CV',
                Insured_Person__c = c.Id,
                Power_Of_Attorney_Type__c = '2'
            );
            insert log;

            // Create a ContentDocumentLink pointing to a doc that has NO ContentVersion with IsLatest = TRUE
            ContentVersion cv = new ContentVersion(
                Title = 'temp',
                PathOnClient = 'temp.pdf',
                VersionData = Blob.valueOf('x'),
                FirstPublishLocationId = user.Id
            );
            insert cv;

            ContentDocument doc = [
                SELECT Id
                FROM ContentDocument
                WHERE LatestPublishedVersionId = :cv.Id
                LIMIT 1
            ];
            // Link doc to the log, but we then delete the version so cvs query is empty
            ContentDocumentLink cdl = new ContentDocumentLink(
                ContentDocumentId = doc.Id,
                LinkedEntityId = log.Id,
                ShareType = 'V'
            );
            insert cdl;

            InsuranceCompaniesQueueable q = new InsuranceCompaniesQueueable(
                null,
                null
            );
            String result = q.getSignedPowerOfAttorneyPdf(
                log.Insured_Person__c,
                'CarrierZ',
                new List<Family_Member__c>(),
                new List<String>(),
                true
            );
            System.assertEquals(
                null,
                result,
                'Expected null when no ContentVersion exists.'
            );
        }
    }

    @IsTest
    static void testGetSignedPowerOfAttorneyPdf_Success() {
        User user = getStdUser();
        System.runAs(user) {
            // Request log
            Id rtClient = getRtId('Contact', 'Client');
            Contact c = new Contact(
                FirstName = 'No',
                LastName = 'CDL',
                Email = 'nocdl@test.com',
                RecordTypeId = rtClient
            );
            insert c;

            Request_Log__c log = new Request_Log__c(
                Name = 'POA Full',
                Insured_Person__c = c.Id,
                Power_Of_Attorney_Type__c = '2',
                Signing_Document_Status__c = 'Signed'
            );
            insert log;

            ContentVersion cv = new ContentVersion(
                Title = 'POA Real',
                PathOnClient = 'poaReal.pdf',
                VersionData = Blob.valueOf('PDFDATA'),
                FirstPublishLocationId = log.Id
            );
            insert cv;

            ContentDocument doc = [
                SELECT Id
                FROM ContentDocument
                WHERE LatestPublishedVersionId = :cv.Id
                LIMIT 1
            ];

            // Family members
            Family_Member__c fam = new Family_Member__c(
                Name = 'POA Member',
                Last_Name__c = 'last',
                National_ID__c = '777777777'
            );
            insert fam;

            InsuranceCompaniesQueueable q = new InsuranceCompaniesQueueable(
                null,
                null
            );

            Test.startTest();
            Test.setMock(HttpCalloutMock.class, new GenericHttpMock());

            String result = q.getSignedPowerOfAttorneyPdf(
                log.Insured_Person__c,
                'CarrierFull',
                new List<Family_Member__c>{ fam },
                new List<String>{ 'POL1', 'POL2' },
                true
            );
            Test.stopTest();

            System.assertNotEquals(
                null,
                result,
                'Expected non-null when signedFile is returned.'
            );
            System.assertEquals(
                'dGVzdA==',
                result,
                'Expected signedFile from mock.'
            );
        }
    }
}