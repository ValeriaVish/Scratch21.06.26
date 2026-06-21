public class PowerOfAttorneyQueueable implements Queueable, Database.AllowsCallouts {
    private String userId;
    private PowerOfAttorneyService.Payload body;

    @TestVisible
    private static EasyDoc TEST_ED;

    @TestVisible
    private static NotificationPublisher TEST_PUB;

    @TestVisible
    static void injectForTest(EasyDoc ed, NotificationPublisher pub) {
        TEST_ED = ed;
        TEST_PUB = pub;
    }

    private EasyDoc ed = (Test.isRunningTest() && TEST_ED != null)
        ? TEST_ED
        : new EasyDoc();

    private NotificationPublisher pub = (Test.isRunningTest() &&
        TEST_PUB != null)
        ? TEST_PUB
        : new NotificationPublisher('Power_Of_Attorney');

    public PowerOfAttorneyQueueable(PowerOfAttorneyService.Payload body) {
        this.userId = body.userId;
        this.body = body;
    }

    public void execute(QueueableContext context) {
        try {
            SObject record = body.record;
            String agencyId = body.agencyId;
            Boolean sms = body.sms;
            Boolean email = body.email;
            Boolean whatsapp = body.whatsapp;
            List<Family_Member__c> familyMembers = body.familyMembers;

            if (record == null) {
                pub.publishNotification(
                    'שגיאה בשליחת מסמכים - רשומה לא קיימת',
                    userId,
                    null,
                    userId
                );
            }

            List<String> templateIds = body.selectedTemplates;

            List<Map<String, Object>> main = envelopSetUp(
                record,
                agencyId,
                templateIds,
                familyMembers
            );

            if (main.isEmpty()) {
                return;
            }

            String envelopeRequestLogId = envelopSending(
                main,
                record,
                templateIds,
                email,
                whatsapp,
                sms
            );

            if (envelopeRequestLogId != '') {
                Boolean linkOnly = body.linkOnly == true;
                String notificationTitle = linkOnly
                    ? 'קישור ייפוי כוח נוצר עבור ' + record.get('Name')
                    : 'מסמכי ייפויי כוח נשלחו עבור ' + record.get('Name');

                pub.publishNotification(
                    notificationTitle,
                    envelopeRequestLogId,
                    null,
                    userId
                );
            }
        } catch (Exception e) {
            pub.publishNotification(
                'שגיאה בשליחת מסמכים - שגיאה כללית - ' + e,
                userId,
                null,
                userId
            );
        }
    }

    private String setProfile(Sobject record) {
        String easydocProfileId;
        String email;
        Map<String, String> recordMap = new Map<String, String>();

        if (record instanceof Contact) {
            Contact contactRecord = (Contact) record;
            email = String.isNotBlank(contactRecord.Email)
                ? contactRecord.Email
                : 'default@test.com';

            recordMap.put('email', email);
            recordMap.put(
                'firstName',
                contactRecord.firstName != null ? contactRecord.firstName : ''
            );
            recordMap.put(
                'lastName',
                contactRecord.lastName != null ? contactRecord.lastName : ''
            );
            recordMap.put(
                'phone',
                contactRecord.MobilePhone != null
                    ? contactRecord.MobilePhone
                    : ''
            );
        } else if (record instanceof Finance_Consult__c) {
            Finance_Consult__c financeRecord = (Finance_Consult__c) record;
            email = String.isNotBlank(financeRecord.Email__c)
                ? financeRecord.Email__c
                : 'default@test.com';

            recordMap.put('email', email);
            recordMap.put(
                'firstName',
                financeRecord.First_Name__c != null
                    ? financeRecord.First_Name__c
                    : ''
            );
            recordMap.put(
                'lastName',
                financeRecord.Last_Name__c != null
                    ? financeRecord.Last_Name__c
                    : ''
            );
            recordMap.put(
                'phone',
                financeRecord.Mobile_Phone__c != null
                    ? financeRecord.Mobile_Phone__c
                    : ''
            );
        }

        easydocProfileId = ed.searchProfile(email);

        if (easydocProfileId == null) {
            easydocProfileId = ed.createProfile(
                recordMap.get('email'),
                recordMap.get('firstName'),
                recordMap.get('lastName'),
                recordMap.get('phone')
            );
        }

        return easydocProfileId;
    }

    @TestVisible
    private List<Map<String, Object>> envelopSetUp(
        SObject record,
        String agencyId,
        List<String> templatesIds,
        List<Family_Member__c> familyMembers
    ) {
        List<Map<String, Object>> main = new List<Map<String, Object>>();
        String fieldPattern = '( \\(\\d+\\))+$';
        AgentWrapper agentWrapper;

        if (record instanceof Contact) {
            agentWrapper = handleAgent(record, agencyId, true);
        } else {
            agentWrapper = handleAgent(record, agencyId, false);
        }

        if (agentWrapper == null) {
            return new List<Map<String, Object>>();
        }

        for (String templateId : templatesIds) {
            Map<String, Object> templateJson = new Map<String, Object>();
            templateJson.put('id', templateId);
            List<Map<String, Object>> prefillData = new List<Map<String, Object>>();

            Map<String, Object> template = ed.getTemplate(templateId);
            if (template == null) {
                return new List<Map<String, Object>>();
            }
            List<Object> dataHeaders = (List<Object>) template.get(
                'data_headers'
            );

            if (dataHeaders == null) {
                return new List<Map<String, Object>>();
            }

            for (Object obj : dataHeaders) {
                Map<String, Object> objMap = (Map<String, Object>) obj;
                Map<String, String> field = new Map<String, String>();

                for (String key : objMap.keySet()) {
                    Object value = objMap.get(key);
                    field.put(key, String.valueOf(value));
                }

                String fieldValue;
                String header = field.get('header')
                    .replaceAll(fieldPattern, '')
                    .trim();

                System.Debug('before header: ' + header);
                if (header.contains('agent')) {
                    header = header.replaceAll('-agent', '').trim();
                    fieldValue = (String) String.valueOf(
                        agentWrapper.agent.get(header)
                    );
                } else if (header.contains(';')) {
                    String[] parts = header.split(';');
                    for (Integer i = 0; i < parts.size(); i++) {
                        parts[i] = parts[i].trim();
                    }
                    if (parts.size() >= 2) {
                        header = parts[0] + ' ' + parts[1];
                        String firstVal = record.get(parts[0]) != null
                            ? String.valueOf(record.get(parts[0]))
                            : '';
                        String secondVal = record.get(parts[1]) != null
                            ? String.valueOf(record.get(parts[1]))
                            : '';
                        fieldValue = firstVal + ' ' + secondVal;
                    }
                } else if (header.contains(':')) {
                    String[] parts = header.split(':');
                    Integer fmIndex = Integer.valueOf(parts[1]);
                    if (
                        familyMembers != null &&
                        familyMembers.size() >= fmIndex
                    ) {
                        fieldValue = (String) String.valueOf(
                            familyMembers[fmIndex - 1].get(parts[0])
                        );
                    }
                } else if (header.contains('agency')) {
                    header = header.replaceAll('-agency', '').trim();
                    fieldValue = (String) String.valueOf(
                        agentWrapper.agency.get(header)
                    );
                } else if (
                    header.contains('policies_list') ||
                    header.contains('carrier')
                ) {
                    fieldValue = '';
                } else {
                    fieldValue = (String) String.valueOf(record.get(header));
                }
                if (fieldValue != null && fieldValue != '') {
                    prefillData.add(
                        new Map<String, Object>{
                            'name' => field.get('name'),
                            'read_only' => 'true',
                            'content_value' => fieldValue
                        }
                    );
                } else {
                    // Add prefill data with an empty value
                    prefillData.add(
                        new Map<String, Object>{
                            'name' => field.get('name'),
                            'read_only' => 'true',
                            'content_value' => ''
                        }
                    );
                }

                // Set the 'prefill_data' in the template_json map
                templateJson.put('prefill_data', prefillData);
            }

            main.add(templateJson);
        }

        return main;
    }

    @TestVisible
    private String envelopSending(
        List<Map<String, Object>> mainData,
        SObject record,
        List<String> templatesIds,
        Boolean email,
        Boolean whatsapp,
        Boolean sms
    ) {
        String requestLogId;
        Map<String, String> recordMap = new Map<String, String>();
        String title = 'מעטפה עבור ' + String.valueOf(record.get('Name'));

        Map<String, Object> envelope = ed.createEnvelope(templatesIds, title);

        if (envelope == null) {
            return null;
        }

        String notifyPlatform = (email) ? 'email' : '';
        Map<String, Object> clientData = new Map<String, Object>();
        if (record instanceof Contact) {
            Contact contactRecord = (Contact) record;
            clientData.put('id', contactRecord.Id);
            clientData.put('name', contactRecord.Name);
            clientData.put('phone', contactRecord.MobilePhone);
            clientData.put('email', contactRecord.Email);
        } else if (record instanceof Finance_Consult__c) {
            Finance_Consult__c financeRecord = (Finance_Consult__c) record;
            clientData.put('id', financeRecord.Id);
            clientData.put('name', financeRecord.Name);
            clientData.put('phone', financeRecord.Mobile_Phone__c);
            clientData.put('email', financeRecord.Email__c);
        }

        envelope = ed.sendEnvelope(
            String.valueOf(envelope.get('id')),
            clientData,
            notifyPlatform,
            mainData
        );

        if (envelope == null) {
            pub.publishNotification(
                'שגיאה בשליחת מסמכים - שליחת מעטפה נכשלה',
                userId,
                null,
                userId
            );
            return '';
        }

        String envelopeId = String.valueOf(envelope.get('id'));

        Id requestLogRecordTypeId = SObjectType.Request_Log__c.getRecordTypeInfosByDeveloperName()
            .get('Signing_Documents')
            .getRecordTypeId();

        Request_Log__c requestLog = new Request_Log__c();
        requestLog.OwnerId = userId;
        requestLog.RecordTypeId = requestLogRecordTypeId;
        requestLog.Signing_Document_Status__c = 'Pending Signature';
        requestLog.Envelope_ID__c = envelopeId;
        requestLog.Status__c = 'Pending Signature';
        requestLog.Power_Of_Attorney_Type__c = '5';
        requestLog.Document_Link__c =
            'https://app2.easydoc.co.il/envelope/' + envelopeId;
        requestLog.Send_via_Email__c = email;
        requestLog.Send_via_WhatsApp__c = whatsapp;
        requestLog.Send_via_SMS__c = sms;

        if (record instanceof Contact) {
            Contact contactRecord = (Contact) record;
            recordMap.put('id', contactRecord.Id);
            recordMap.put('name', contactRecord.Name);
            recordMap.put('phone', contactRecord.MobilePhone);
            recordMap.put('releted', contactRecord.Source_Lead_Of_Contact__c);
            contactRecord.Document_Link__c =
                'https://app2.easydoc.co.il/envelope/' + envelopeId;
            contactRecord.Document_Created_Date_Time__c = DateTime.now();
            requestLog.Potential_Policy__c = contactRecord.Source_Lead_Of_Contact__c;
            requestLog.Insured_Person__c = contactRecord.Id;
            update contactRecord;
        }

        if (record instanceof Finance_Consult__c) {
            Finance_Consult__c financeRecord = (Finance_Consult__c) record;
            recordMap.put('id', financeRecord.Id);
            recordMap.put('name', financeRecord.Name);
            recordMap.put('phone', financeRecord.Mobile_Phone__c);
            recordMap.put('releted', financeRecord.Insured_Person__c);
            requestLog.Potential_Policy__c = financeRecord.Id;
            requestLog.Insured_Person__c = financeRecord.Insured_Person__c;
            financeRecord.Document_Link__c =
                'https://app2.easydoc.co.il/envelope/' + envelopeId;
            financeRecord.Document_Created_Date_Time__c = DateTime.now();
            update financeRecord;
        }

        insert requestLog;

        sendExternal(envelopeId, 'envelope', requestLog.Id);

        List<User> users = [
            SELECT
                Id,
                Name,
                Virtual_Number__c,
                Company__c,
                White_Label__c,
                Whatsapp_URI__c,
                Make_Url__c
            FROM User
            WHERE Id = :userId
            LIMIT 1
        ];

        if (sms) {
            if (!users.isEmpty()) {
                User user = users[0];
                SmsService.sendSmsAsync(
                    user.Virtual_Number__c,
                    envelopeId,
                    recordMap.get('phone'),
                    recordMap.get('name'),
                    user.Name,
                    user.Company__c
                );
            }
        }

        if (whatsapp) {
            if (!users.isEmpty()) {
                User user = users[0];
                SmsService.sendWhatsappAsync(
                    user.Whatsapp_URI__c,
                    envelopeId,
                    recordMap.get('phone'),
                    recordMap.get('name'),
                    user.Make_Url__c,
                    user.Name,
                    user.Company__c
                );
            }
        }

        List<Request_Log__c> formLogs = new List<Request_Log__c>();
        List<Object> forms = (List<Object>) envelope.get('forms');

        if (forms.isEmpty()) {
            pub.publishNotification(
                'שגיאה בשליחת מסמכים - מסמכים לא הופקו',
                recordMap.get('id'),
                null,
                userId
            );
            return '';
        }

        for (Object formObj : forms) {
            Map<String, Object> form = (Map<String, Object>) formObj;
            List<Object> assignees = (List<Object>) form.get('assignees');
            Map<String, Object> assignee = (Map<String, Object>) assignees[0];
            String templateId = (String) String.valueOf(
                form.get('template_id')
            );
            String pwaType = getPwaType(templateId);
            String formId = String.valueOf(form.get('id'));
            String link = String.valueOf(assignee.get('fill_url'));
            Request_Log__c formRequestLog = new Request_Log__c();
            requestLog.OwnerId = userId;
            formRequestLog.RecordTypeId = requestLogRecordTypeId;
            formRequestLog.Signing_Document_Status__c = 'Pending Signature';
            formRequestLog.Signing_Document_ID__c = String.valueOf(
                form.get('id')
            );
            if (record instanceof Contact) {
                formRequestLog.Potential_Policy__c = recordMap.get('releted');
                formRequestLog.Insured_Person__c = recordMap.get('id');
            }
            if (record instanceof Finance_Consult__c) {
                formRequestLog.Potential_Policy__c = recordMap.get('id');
                formRequestLog.Insured_Person__c = recordMap.get('releted');
            }
            formRequestLog.Power_Of_Attorney_Type__c = pwaType;
            formRequestLog.Request_Log__c = requestLog.Id;
            formRequestLog.Document_Link__c = link;
            formLogs.add(formRequestLog);
            formRequestLog.Send_via_Email__c = email;
            formRequestLog.Send_via_WhatsApp__c = whatsapp;
            formRequestLog.Send_via_SMS__c = sms;
        }

        DataBase.insert(formLogs, false);

        for (Request_Log__c log : formLogs) {
            sendExternal(log.Signing_Document_ID__c, 'form', log.Id);
        }

        requestLogId = requestLog.Id;
        return requestLogId;
    }

    @TestVisible
    private static String getPwaType(String value) {
        // Create a map to store the cases
        Map<String, String> cases = new Map<String, String>{
            '24061' => '1',
            '50367' => '2', // nispah b - companies - client
            '50366' => '3', // nispah a - mis - client
            '50369' => '4', // nispah c - hb - client
            '50363' => '3', // nispah a - mis - lead
            '50364' => '2', // nispah b - companies - lead
            '50365' => '4' // nispah c - hb - lead
        };

        // Return the value from the map, or an empty string if not found
        return cases.get(value);
    }

    @TestVisible
    private class Payload {
        @TestVisible
        SObject record;
        @TestVisible
        Boolean email;
        @TestVisible
        Boolean link;
        @TestVisible
        Boolean whatsapp;
        @TestVisible
        Boolean sms;
        @TestVisible
        List<String> selectedTemplates;
        @TestVisible
        List<Family_Member__c> familyMembers = new List<Family_Member__c>();
    }

    @TestVisible
    private AgentWrapper handleAgent(
        SObject record,
        String agencyId,
        Boolean isContact
    ) {
        User agent;
        List<Agent_Number__c> agentNumbers;
        if (isContact) {
            Contact contactRecord = (Contact) record;
            List<User> agents = [
                SELECT
                    Id,
                    Name,
                    SenderEmail,
                    MobilePhone,
                    CompanyName,
                    UserRoleId,
                    ProfileId,
                    Alias,
                    Username
                FROM User
                WHERE Id = :contactRecord.Sell_Rep__c
                LIMIT 1
            ];

            if (!agents.isEmpty()) {
                agent = agents[0];
            }
        } else {
            Finance_Consult__c financeRecord = (Finance_Consult__c) record; // Cast to Contact
            List<User> agents = [
                SELECT
                    Id,
                    Name,
                    SenderEmail,
                    MobilePhone,
                    CompanyName,
                    UserRoleId,
                    ProfileId,
                    Alias,
                    Username
                FROM User
                WHERE Id = :financeRecord.Sell_Rep__c
                LIMIT 1
            ];
            if (!agents.isEmpty()) {
                agent = agents[0];
            }
        }

        List<Account> agencies = [
            SELECT Id, Name, Vat_Number__c, Phone, Email__c
            FROM Account
            WHERE Id = :agencyId
        ];

        if (agencies.isEmpty()) {
            pub.publishNotification(
                'שגיאה בשליחת מסמכים - לא נבחרה סוכנות',
                agent.Id,
                null,
                userId
            );
            return null;
        }

        Account agency = agencies[0];

        return new AgentWrapper(agent, agency, agentNumbers);
    }

    @TestVisible
    public class AgentWrapper {
        public User agent;
        public Account agency;
        public List<Agent_Number__c> agentNumbers;

        public AgentWrapper(
            User agent,
            Account agency,
            List<Agent_Number__c> agentNumbers
        ) {
            this.agent = agent;
            this.agency = agency;
            this.agentNumbers = agentNumbers;
        }
    }

    @TestVisible
    @future(callout=true)
    private static void sendExternal(
        String docId,
        String docType,
        String requestLogId
    ) {
        String endpoint = 'callout:ProFin__Easydoc_API_Getaway/power_of_attorny';
        String callbackUrl =
            URL.getOrgDomainUrl().toExternalForm() +
            '/services/apexrest/ProFin/EasyDocWebhookController';
        Map<String, Object> requestBody = new Map<String, Object>{
            'form_id' => docId,
            'type' => docType,
            'request_log_id' => requestLogId,
            'callback_url' => callbackUrl
        };

        // Serialize the Map to JSON
        String body = JSON.serialize(requestBody);

        // Create the HTTP request
        HttpRequest req = new HttpRequest();
        req.setEndpoint(endpoint);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setBody(body);
        // Make the HTTP callout
        Http http = new Http();
        HttpResponse res = http.send(req);
    }

    @TestVisible
    @future(callout=true)
    private static void uploadDraftForm(
        String requestLogId,
        String formId,
        Boolean draft
    ) {
        // Step 1: Get the draft form content (base64 encoded file content)
        EasyDoc ed = new EasyDoc();
        String base64FileContent;
        //String formId = requestLog.Signing_Document_ID__c;
        if (draft) {
            base64FileContent = ed.getDraftForm(formId);
        } else {
            base64FileContent = ed.getFormFile(formId);
        }
        if (base64FileContent == null) {
            return;
        }

        String fileName;

        // Step 2: Decode the Base64 content to Blob
        Blob fileContent = EncodingUtil.base64Decode(base64FileContent);

        // Step 3: Generate the file name (you can customize this as needed)
        if (draft) {
            fileName = 'DraftForm_' + formId + '.pdf'; // Assuming PDF format
        } else {
            fileName = 'SignedForm_' + formId + '.pdf'; // Assuming PDF format
        }

        // Step 4: Upload the file to Salesforce and link it to the record
        uploadFileToRecord(requestLogId, fileContent, fileName);
    }

    @TestVisible
    private static void uploadFileToRecord(
        Id recordId,
        Blob fileContent,
        String fileName
    ) {
        // Step 1: Create a ContentVersion record
        ContentVersion cv = new ContentVersion();
        cv.Title = fileName;
        cv.PathOnClient = fileName; // File name on the client
        cv.VersionData = fileContent; // The file content (Blob)
        cv.IsMajorVersion = true; // First major version
        insert cv; // Insert ContentVersion to upload the file

        ContentVersion insertedCv = [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
            LIMIT 1
        ];

        // Step 2: Create a ContentDocumentLink to associate the file with the record
        ContentDocumentLink cdl = new ContentDocumentLink();
        cdl.ContentDocumentId = insertedCv.ContentDocumentId; // Link to the file
        cdl.LinkedEntityId = recordId; // The record to associate the file with
        cdl.ShareType = 'V'; // Viewer permission for the file
        cdl.Visibility = 'AllUsers'; // Set visibility to all users
        insert cdl; // Insert ContentDocumentLink to associate the file with the record
    }
}