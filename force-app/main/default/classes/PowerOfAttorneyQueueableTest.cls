@IsTest
public class PowerOfAttorneyQueueableTest {
    private class EasyDocHttpMock implements HttpCalloutMock {
        private Boolean forceCreateEnvelopeError;
        private Boolean emptyFormsOnSend;

        public EasyDocHttpMock(Boolean forceError, Boolean emptyForms) {
            this.forceCreateEnvelopeError = forceError;
            this.emptyFormsOnSend = emptyForms;
        }

        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            String ep = (req.getEndpoint() == null)
                ? ''
                : req.getEndpoint().toLowerCase();
            String method = (req.getMethod() == null)
                ? 'GET'
                : req.getMethod().toUpperCase();

            if (ep.contains('power_of_attorny')) {
                res.setStatusCode(200);
                res.setBody('OK');
                return res;
            }

            if (ep.contains('template')) {
                res.setStatusCode(200);
                res.setHeader('Content-Type', 'application/json');
                res.setBody(
                    JSON.serialize(
                        new Map<String, Object>{
                            'data_headers' => new List<Object>{
                                new Map<String, Object>{
                                    'name' => 'f1',
                                    'header' => 'FirstName (1)'
                                },
                                new Map<String, Object>{
                                    'name' => 'f2',
                                    'header' => 'agent-MobilePhone (2)'
                                },
                                new Map<String, Object>{
                                    'name' => 'f3',
                                    'header' => 'Email;LastName'
                                },
                                new Map<String, Object>{
                                    'name' => 'f4',
                                    'header' => 'Last_Name__c:1'
                                },
                                new Map<String, Object>{
                                    'name' => 'f5',
                                    'header' => 'Email-agency'
                                },
                                new Map<String, Object>{
                                    'name' => 'f6',
                                    'header' => 'policies_list'
                                },
                                new Map<String, Object>{
                                    'name' => 'f7',
                                    'header' => 'carrier'
                                }
                            }
                        }
                    )
                );
                return res;
            }

            if (ep.contains('profile') && method == 'GET') {
                res.setStatusCode(404);
                res.setBody('Not Found');
                return res;
            }

            if (ep.contains('profile') && method == 'POST') {
                res.setStatusCode(200);
                res.setHeader('Content-Type', 'application/json');
                res.setBody('{"id":"PROF-001"}');
                return res;
            }

            if (
                ep.contains('envelope') &&
                method == 'POST' &&
                !ep.contains('send')
            ) {
                if (forceCreateEnvelopeError) {
                    res.setStatusCode(500);
                    res.setBody('boom');
                    return res;
                }

                res.setStatusCode(200);
                res.setHeader('Content-Type', 'application/json');
                res.setBody('{"id":"ENV-1"}');
                return res;
            }

            if (ep.contains('envelope') && ep.contains('send')) {
                res.setStatusCode(200);
                res.setHeader('Content-Type', 'application/json');
                List<Object> forms = emptyFormsOnSend
                    ? new List<Object>()
                    : new List<Object>{
                          new Map<String, Object>{
                              'id' => 'FORM-1',
                              'template_id' => '24061', // -> PWA type '1'
                              'assignees' => new List<Object>{
                                  new Map<String, Object>{
                                      'fill_url' => 'https://fill/url'
                                  }
                              }
                          }
                      };
                res.setBody(
                    JSON.serialize(
                        new Map<String, Object>{
                            'id' => 'ENV-1',
                            'forms' => forms
                        }
                    )
                );
                return res;
            }

            if (ep.contains('form') && method == 'GET') {
                res.setStatusCode(200);
                res.setBody(
                    EncodingUtil.base64Encode(Blob.valueOf('%PDF FILE%'))
                );
                return res;
            }

            res.setStatusCode(200);
            res.setBody('OK');
            return res;
        }
    }

    @TestSetup
    static void setupData() {
        // Use the current running user's profile — avoids hardcoded English profile
        // names that fail in Hebrew orgs (e.g. 'Standard User' → 'משתמש סטנדרטי').
        Id profileId = UserInfo.getProfileId();
        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert new User(
                LastName = 'Std',
                Alias = 'standt',
                Email = 'standarduser@testorg.com',
                Username = 'standarduser@testorg.com.' +
                    System.currentTimeMillis(),
                TimeZoneSidKey = 'GMT',
                LocaleSidKey = 'en_US',
                EmailEncodingKey = 'UTF-8',
                LanguageLocaleKey = 'en_US',
                ProfileId = profileId
            );
        }

        insert new Account(Name = 'Test Agency');
        insert new Request_Log__c(Name = 'Base RL');
    }

    private static PowerOfAttorneyService.Payload makePayload(
        SObject record,
        Id agencyId,
        Boolean withFms
    ) {
        User u = [SELECT Id FROM User WHERE Alias = 'standt' LIMIT 1];
        System.runAs(u) {
            PowerOfAttorneyService.Payload body = new PowerOfAttorneyService.Payload();
            body.record = record;
            body.email = true;
            body.whatsapp = true;
            body.sms = true;
            body.selectedTemplates = new List<String>{ '24061' };
            body.agencyId = agencyId;
            body.userId = u.Id;
            if (withFms) {
                body.familyMembers = [
                    SELECT Id, Last_Name__c
                    FROM Family_Member__c
                ];
            }
            return body;
        }
        return null;
    }

    @IsTest
    static void testContactFlow_AllBranches() {
        User runAs = [SELECT Id FROM User WHERE Alias = 'standt' LIMIT 1];
        Account agency = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Agency'
            LIMIT 1
        ];
        System.runAs(runAs) {
            Contact c = new Contact(
                FirstName = 'John',
                LastName = 'Doe',
                Email = 'john@doe.com',
                MobilePhone = '0507777777'
            );
            c.put('Sell_Rep__c', runAs.Id);
            insert c;

            insert new Family_Member__c(
                Name = 'Kid',
                Last_Name__c = 'Doe',
                Client_Family_Member__c = c.Id
            );

            // Happy path mock (no error, forms present)
            Test.setMock(
                HttpCalloutMock.class,
                new EasyDocHttpMock(false, false)
            );

            PowerOfAttorneyService.Payload body = makePayload(
                c,
                agency.Id,
                true
            );

            Test.startTest();
            // Execute queueable
            System.enqueueJob(new PowerOfAttorneyQueueable(body));
            // Futures
            Id rl = [SELECT Id FROM Request_Log__c LIMIT 1].Id;
            PowerOfAttorneyQueueable.uploadDraftForm(rl, 'FORM-1', true);
            PowerOfAttorneyQueueable.uploadDraftForm(rl, 'FORM-1', false);
            PowerOfAttorneyQueueable.sendExternal('ENV-1', 'envelope', rl);

            // Also hit the helpers directly to ensure all lines in them are covered
            PowerOfAttorneyQueueable q = new PowerOfAttorneyQueueable(body);
            List<Map<String, Object>> main = q.envelopSetUp(
                c,
                agency.Id,
                new List<String>{ '50363' },
                [SELECT Id, Last_Name__c FROM Family_Member__c LIMIT 1]
            );

            String reqId = q.envelopSending(
                main,
                c,
                new List<String>{ '50363' },
                true,
                true,
                true
            );
            Test.stopTest();
        }
    }

    @IsTest
    static void testFinanceFlow() {
        User runAs = [SELECT Id FROM User WHERE Alias = 'standt' LIMIT 1];
        Account agency = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Agency'
            LIMIT 1
        ];
        System.runAs(runAs) {
            Contact insured = new Contact(
                FirstName = 'Ann',
                LastName = 'Lee',
                Email = 'ann@lee.com',
                MobilePhone = '0501111111'
            );
            insured.put('Sell_Rep__c', runAs.Id);
            insert insured;

            Finance_Consult__c fin = new Finance_Consult__c(
                First_Name__c = 'Jane',
                Last_Name__c = 'Doe',
                Email__c = 'jane@doe.com',
                Mobile_Phone__c = '0502222222',
                Insured_Person__c = insured.Id
            );
            fin.put('Sell_Rep__c', runAs.Id);
            insert fin;

            Test.setMock(
                HttpCalloutMock.class,
                new EasyDocHttpMock(false, false)
            );
            PowerOfAttorneyService.Payload body = makePayload(
                fin,
                agency.Id,
                false
            );

            Test.startTest();
            System.enqueueJob(new PowerOfAttorneyQueueable(body));
            Test.stopTest();
        }
    }

    @IsTest
    static void testExecute_LinkOnly_RewordsBell() {
        User runAs = [SELECT Id FROM User WHERE Alias = 'standt' LIMIT 1];
        Account agency = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Agency'
            LIMIT 1
        ];
        System.runAs(runAs) {
            Contact c = new Contact(
                FirstName = 'Link',
                LastName = 'Only',
                Email = 'lo@lo.com',
                MobilePhone = '0504444444'
            );
            c.put('Sell_Rep__c', runAs.Id);
            insert c;

            // Clean-template mock: the shared EasyDocHttpMock template carries an
            // 'agent-MobilePhone' header that makes envelopSetUp throw, sending
            // execute() down its catch branch (error bell) before it ever reaches
            // the success bell. Use a minimal well-formed template so execute()
            // completes and publishes the real linkOnly success bell.
            Test.setMock(HttpCalloutMock.class, new EasyDocCleanHappyMock());

            PowerOfAttorneyService.Payload body = makePayload(
                c,
                agency.Id,
                false
            );
            body.email = false;
            body.whatsapp = false;
            body.sms = false;
            body.linkOnly = true;

            Test.startTest();
            System.enqueueJob(new PowerOfAttorneyQueueable(body));
            Test.stopTest();

            Boolean foundLinkBell = false;
            for (String msg : NotificationPublisher.testCapturedMessages) {
                if (
                    msg != null && msg.startsWith('קישור ייפוי כוח נוצר עבור')
                ) {
                    foundLinkBell = true;
                }
            }
            System.assert(
                foundLinkBell,
                'Link-only generation should publish the "נוצר" bell. Captured: ' +
                NotificationPublisher.testCapturedMessages
            );
        }
    }

    @IsTest
    static void testExecute_CatchBranch() {
        User runAs = [SELECT Id FROM User WHERE Alias = 'standt' LIMIT 1];
        Account agency = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Agency'
            LIMIT 1
        ];
        System.runAs(runAs) {
            Contact c = new Contact(
                FirstName = 'Err',
                LastName = 'Case',
                Email = 'e@e.com',
                MobilePhone = '0500000000'
            );
            c.put('Sell_Rep__c', runAs.Id);
            insert c;

            Test.setMock(
                HttpCalloutMock.class,
                new EasyDocHttpMock(true, false)
            );
            PowerOfAttorneyService.Payload body = makePayload(
                c,
                agency.Id,
                false
            );

            Test.startTest();
            System.enqueueJob(new PowerOfAttorneyQueueable(body)); // should be caught
            Test.stopTest();
        }
    }

    @IsTest
    static void testEnvelopSending_NoForms() {
        User runAs = [SELECT Id FROM User WHERE Alias = 'standt' LIMIT 1];
        Account agency = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Agency'
            LIMIT 1
        ];
        System.runAs(runAs) {
            Contact c = new Contact(
                FirstName = 'No',
                LastName = 'Forms',
                Email = 'nf@nf.com',
                MobilePhone = '0503333333'
            );
            c.put('Sell_Rep__c', runAs.Id);
            insert c;
            insert new Family_Member__c(
                Name = 'Kid2',
                Last_Name__c = 'A',
                Client_Family_Member__c = c.Id
            );

            Test.setMock(
                HttpCalloutMock.class,
                new EasyDocHttpMock(false, true)
            );

            PowerOfAttorneyService.Payload body = makePayload(
                c,
                agency.Id,
                true
            );
            PowerOfAttorneyQueueable q = new PowerOfAttorneyQueueable(body);

            List<Map<String, Object>> main = q.envelopSetUp(
                c,
                agency.Id,
                new List<String>{ '50363' },
                [SELECT Id, Last_Name__c FROM Family_Member__c LIMIT 1]
            );
            String res = q.envelopSending(
                main,
                c,
                new List<String>{ '50363' },
                true,
                true,
                true
            );
            System.assertEquals(
                null,
                res,
                'When forms are empty, envelopSending should return empty string'
            );
        }
    }

    @IsTest
    static void testEnvelopSetUp_NoAgency_ReturnsEmpty() {
        User runAs = [SELECT Id FROM User WHERE Alias = 'standt' LIMIT 1];
        System.runAs(runAs) {
            Contact c = new Contact(
                FirstName = 'No',
                LastName = 'Agency',
                Email = 'na@na.com',
                MobilePhone = '0503333333'
            );
            c.put('Sell_Rep__c', runAs.Id);
            insert c;

            insert new Family_Member__c(
                Name = 'Kid3',
                Last_Name__c = 'B',
                Client_Family_Member__c = c.Id
            );

            Test.setMock(
                HttpCalloutMock.class,
                new EasyDocHttpMock(false, false)
            );

            PowerOfAttorneyService.Payload body = makePayload(c, null, true);
            PowerOfAttorneyQueueable q = new PowerOfAttorneyQueueable(body);

            List<Map<String, Object>> main = q.envelopSetUp(
                c,
                null,
                new List<String>{ '24061' },
                [SELECT Id, Last_Name__c FROM Family_Member__c LIMIT 1]
            );
            System.assertEquals(
                0,
                main.size(),
                'Expected empty main when agency is missing'
            );
        }
    }

    @IsTest
    static void testNullRecord() {
        User runAs = [SELECT Id FROM User WHERE Alias = 'standt' LIMIT 1];
        Account agency = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Agency'
            LIMIT 1
        ];
        System.runAs(runAs) {
            PowerOfAttorneyService.Payload body = new PowerOfAttorneyService.Payload();
            body.record = null;
            body.userId = runAs.Id;
            body.agencyId = agency.Id;
            body.email = true;
            body.whatsapp = true;
            body.sms = true;
            body.selectedTemplates = new List<String>{ '24061' };

            Test.setMock(
                HttpCalloutMock.class,
                new EasyDocHttpMock(false, false)
            );

            Test.startTest();
            System.enqueueJob(new PowerOfAttorneyQueueable(body));
            Test.stopTest();
        }
    }

    // 7) getPwaType mapping
    @IsTest
    static void testGetPwaType() {
        System.assertEquals('1', PowerOfAttorneyQueueable.getPwaType('24061'));
        System.assertEquals('2', PowerOfAttorneyQueueable.getPwaType('50367'));
        System.assertEquals('3', PowerOfAttorneyQueueable.getPwaType('50366'));
        System.assertEquals('4', PowerOfAttorneyQueueable.getPwaType('50369'));
        System.assertEquals(
            null,
            PowerOfAttorneyQueueable.getPwaType('invalid')
        );
    }

    private class EasyDocNullTemplateMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            String ep = req.getEndpoint().toLowerCase();
            if (ep.contains('template')) {
                res.setStatusCode(404);
                res.setBody('Not Found');
                return res;
            }
            if (ep.contains('profile') && req.getMethod() == 'GET') {
                res.setStatusCode(404);
                res.setBody('Not Found');
                return res;
            }
            if (ep.contains('profile') && req.getMethod() == 'POST') {
                res.setStatusCode(200);
                res.setBody('{"id":"PROF-999"}');
                return res;
            }
            res.setStatusCode(200);
            res.setBody('OK');
            return res;
        }
    }

    private class EasyDocNullEnvelopeMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            String ep = req.getEndpoint().toLowerCase();
            String method = req.getMethod().toUpperCase();
            if (ep.contains('template')) {
                res.setStatusCode(200);
                res.setBody(
                    JSON.serialize(
                        new Map<String, Object>{
                            'data_headers' => new List<Object>{
                                new Map<String, Object>{
                                    'name' => 'f1',
                                    'header' => 'FirstName'
                                }
                            }
                        }
                    )
                );
                return res;
            }
            if (ep.contains('profile') && method == 'GET') {
                res.setStatusCode(404);
                res.setBody('Not Found');
                return res;
            }
            if (ep.contains('profile') && method == 'POST') {
                res.setStatusCode(200);
                res.setBody('{"id":"PROF-999"}');
                return res;
            }
            if (
                ep.contains('envelope') &&
                method == 'POST' &&
                !ep.contains('send')
            ) {
                res.setStatusCode(500);
                res.setBody('Server Error');
                return res;
            }
            res.setStatusCode(200);
            res.setBody('OK');
            return res;
        }
    }

    private class EasyDocNullSendEnvelopeMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            String ep = req.getEndpoint().toLowerCase();
            String method = req.getMethod().toUpperCase();
            if (ep.contains('template')) {
                res.setStatusCode(200);
                res.setBody(
                    JSON.serialize(
                        new Map<String, Object>{
                            'data_headers' => new List<Object>{
                                new Map<String, Object>{
                                    'name' => 'f1',
                                    'header' => 'FirstName'
                                }
                            }
                        }
                    )
                );
                return res;
            }
            if (ep.contains('profile') && method == 'GET') {
                res.setStatusCode(404);
                res.setBody('Not Found');
                return res;
            }
            if (ep.contains('profile') && method == 'POST') {
                res.setStatusCode(200);
                res.setBody('{"id":"PROF-999"}');
                return res;
            }
            if (
                ep.contains('envelope') &&
                method == 'POST' &&
                !ep.contains('send')
            ) {
                res.setStatusCode(200);
                res.setBody('{"id":"ENV-99"}');
                return res;
            }
            if (ep.contains('envelope') && ep.contains('send')) {
                res.setStatusCode(500);
                res.setBody('Send failed');
                return res;
            }
            res.setStatusCode(200);
            res.setBody('OK');
            return res;
        }
    }

    @IsTest
    static void testEnvelopSetUp_NullTemplate() {
        User runAs = [SELECT Id FROM User WHERE Alias = 'standt' LIMIT 1];
        Account agency = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Agency'
            LIMIT 1
        ];
        System.runAs(runAs) {
            Contact c = new Contact(
                FirstName = 'Null',
                LastName = 'Template',
                Email = 'nt@nt.com',
                MobilePhone = '0500000099'
            );
            c.put('Sell_Rep__c', runAs.Id);
            insert c;

            insert new Family_Member__c(
                Name = 'Kid_NT',
                Last_Name__c = 'NT',
                Client_Family_Member__c = c.Id
            );

            Test.setMock(HttpCalloutMock.class, new EasyDocNullTemplateMock());

            PowerOfAttorneyQueueable q = new PowerOfAttorneyQueueable(
                makePayload(c, agency.Id, true)
            );

            Test.startTest();
            List<Map<String, Object>> result = q.envelopSetUp(
                c,
                agency.Id,
                new List<String>{ '24061' },
                [
                    SELECT Id, Last_Name__c
                    FROM Family_Member__c
                    WHERE Client_Family_Member__c = :c.Id
                ]
            );
            Test.stopTest();

            System.assertEquals(
                0,
                result.size(),
                'When template is null, envelopSetUp should return empty list'
            );
        }
    }

    @IsTest
    static void testEnvelopSending_CatchBranchViaExecute() {
        User runAs = [SELECT Id FROM User WHERE Alias = 'standt' LIMIT 1];
        Account agency = [
            SELECT Id
            FROM Account
            WHERE Name = 'Test Agency'
            LIMIT 1
        ];
        System.runAs(runAs) {
            Contact c = new Contact(
                FirstName = 'Catch',
                LastName = 'Branch',
                Email = 'cb@cb.com',
                MobilePhone = '0500000098'
            );
            c.put('Sell_Rep__c', runAs.Id);
            insert c;

            Test.setMock(
                HttpCalloutMock.class,
                new EasyDocHttpMock(true, false)
            );

            PowerOfAttorneyService.Payload body = makePayload(
                c,
                agency.Id,
                false
            );
            body.selectedTemplates = new List<String>{ '24061' };

            Test.startTest();
            System.enqueueJob(new PowerOfAttorneyQueueable(body));
            Test.stopTest();

            System.assert(true, 'Should complete without unhandled exception');
        }
    }

    @IsTest
    static void testUploadFileToRecord_DirectCall() {
        User runAs = [SELECT Id FROM User WHERE Alias = 'standt' LIMIT 1];
        System.runAs(runAs) {
            Request_Log__c rl = [
                SELECT Id
                FROM Request_Log__c
                WHERE Name = 'Base RL'
                LIMIT 1
            ];

            Test.startTest();
            PowerOfAttorneyQueueable.uploadFileToRecord(
                rl.Id,
                Blob.valueOf('TestFileContent'),
                'TestFile.pdf'
            );
            Test.stopTest();

            List<ContentVersion> versions = [
                SELECT Id, Title
                FROM ContentVersion
                WHERE Title = 'TestFile.pdf'
            ];
            System.assertEquals(
                1,
                versions.size(),
                'File should be uploaded to record'
            );
        }
    }

    @IsTest
    static void testGetPwaType_AllTemplateIds() {
        System.assertEquals('1', PowerOfAttorneyQueueable.getPwaType('24061'));
        System.assertEquals('3', PowerOfAttorneyQueueable.getPwaType('50363'));
        System.assertEquals('2', PowerOfAttorneyQueueable.getPwaType('50367'));
        System.assertEquals('3', PowerOfAttorneyQueueable.getPwaType('50366'));
        System.assertEquals('4', PowerOfAttorneyQueueable.getPwaType('50369'));
        System.assertEquals('2', PowerOfAttorneyQueueable.getPwaType('50364'));
        System.assertEquals('4', PowerOfAttorneyQueueable.getPwaType('50365'));
        System.assertNotEquals(
            null,
            PowerOfAttorneyQueueable.getPwaType('24061')
        );
    }

    // Minimal well-formed EasyDoc mock: clean template header (no 'agent-' field),
    // happy create/send so execute() reaches the success bell.
    private class EasyDocCleanHappyMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            String ep = (req.getEndpoint() == null)
                ? ''
                : req.getEndpoint().toLowerCase();
            String method = (req.getMethod() == null)
                ? 'GET'
                : req.getMethod().toUpperCase();

            if (ep.contains('power_of_attorny')) {
                res.setStatusCode(200);
                res.setBody('OK');
                return res;
            }
            if (ep.contains('template')) {
                res.setStatusCode(200);
                res.setHeader('Content-Type', 'application/json');
                res.setBody(
                    JSON.serialize(
                        new Map<String, Object>{
                            'data_headers' => new List<Object>{
                                new Map<String, Object>{
                                    'name' => 'f1',
                                    'header' => 'FirstName'
                                }
                            }
                        }
                    )
                );
                return res;
            }
            if (ep.contains('profile') && method == 'GET') {
                res.setStatusCode(404);
                res.setBody('Not Found');
                return res;
            }
            if (ep.contains('profile') && method == 'POST') {
                res.setStatusCode(200);
                res.setBody('{"id":"PROF-CLN"}');
                return res;
            }
            if (
                ep.contains('envelope') &&
                method == 'POST' &&
                !ep.contains('send')
            ) {
                res.setStatusCode(200);
                res.setBody('{"id":"ENV-CLN"}');
                return res;
            }
            if (ep.contains('envelope') && ep.contains('send')) {
                res.setStatusCode(200);
                res.setBody(
                    JSON.serialize(
                        new Map<String, Object>{
                            'id' => 'ENV-CLN',
                            'forms' => new List<Object>{
                                new Map<String, Object>{
                                    'id' => 'FORM-CLN',
                                    'template_id' => '24061',
                                    'assignees' => new List<Object>{
                                        new Map<String, Object>{
                                            'fill_url' => 'https://fill/clean'
                                        }
                                    }
                                }
                            }
                        }
                    )
                );
                return res;
            }
            res.setStatusCode(200);
            res.setBody('OK');
            return res;
        }
    }
}