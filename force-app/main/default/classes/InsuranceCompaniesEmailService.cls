public with sharing class InsuranceCompaniesEmailService implements Messaging.InboundEmailHandler {
    private static final String CONTACT_EMAIL_PREFIX = 'c';
    private static final String FINANCE_CONSULT_EMAIL_PREFIX = 'fc';

    private Boolean isContactEmail(String email) {
        if (String.isBlank(email) || !email.contains('@')) {
            return false;
        }
        String localPart = email.substringBefore('@');
        return localPart.startsWith(CONTACT_EMAIL_PREFIX);
    }
    public Messaging.InboundEmailResult handleInboundEmail(
        Messaging.InboundEmail email,
        Messaging.InboundEnvelope envelope
    ) {
        NotificationPublisher pub = new NotificationPublisher('Productive_B2B');
        try {
            Messaging.InboundEmailResult result = new Messaging.InboundEmailresult();

            // Ensure attachments lists are not null
            List<Messaging.InboundEmail.TextAttachment> textAttachments = email.textAttachments !=
                null
                ? email.textAttachments
                : new List<Messaging.InboundEmail.TextAttachment>();
            List<Messaging.InboundEmail.BinaryAttachment> binaryAttachments = email.binaryAttachments !=
                null
                ? email.binaryAttachments
                : new List<Messaging.InboundEmail.BinaryAttachment>();

            String emailBody = email.plainTextBody; // Get the email body
            String emailSubject = email.subject; // Get the email subject

            Map<String, String> clientData = new Map<String, String>();
            List<ContentVersion> contentVersions = new List<ContentVersion>();

            // Extract sender and receiver email
            String senderEmail = String.isNotBlank(email.fromAddress)
                ? email.fromAddress
                : envelope.fromAddress;
            String receiverEmail = (email.toAddresses != null &&
                !email.toAddresses.isEmpty())
                ? email.toAddresses[0]
                : null; // Take first recipient

            Boolean isContact = isContactEmail(receiverEmail);

            if (String.isEmpty(senderEmail)) {
                pub.publishNotification(
                    'אימייל התקבל למערכת ללא מען' + senderEmail,
                    UserInfo.getUserId(),
                    null,
                    UserInfo.getUserId()
                );
                return null;
            }

            if (String.isEmpty(receiverEmail)) {
                pub.publishNotification(
                    'אימייל התקבל למערכת ללא נמען' + receiverEmail,
                    UserInfo.getUserId(),
                    null,
                    UserInfo.getUserId()
                );
                return null;
            }

            String senderDomain = '';
            if (senderEmail.contains('@')) {
                senderDomain = '%@' + senderEmail.substringAfter('@');
            }

            List<Account> carriers = [
                SELECT Id, Name, Carrier_Email__c, Carrier_Receiving_Email__c
                FROM Account
                WHERE
                    Carrier_Email__c LIKE :senderDomain
                    OR Carrier_Receiving_Email__c LIKE :senderDomain
                LIMIT 1
            ];

            if (carriers.isEmpty()) {
                pub.publishNotification(
                    'לא נמצאה חברה עם האימייל של המען: ' + senderEmail,
                    UserInfo.getUserId(),
                    null,
                    UserInfo.getUserId()
                );
                return null;
            }

            Account carrier = carriers[0];

            if (isContact) {
                List<Contact> contacts = [
                    SELECT Id, NAME, National_ID__c, cPanel_Email__c
                    FROM Contact
                    WHERE cPanel_Email__c = :receiverEmail
                    LIMIT 1
                ];

                if (contacts.isEmpty()) {
                    pub.publishNotification(
                        'לא נמצא איש קשר במערכת עם אימייל תואם: ' +
                        receiverEmail,
                        UserInfo.getUserId(),
                        null,
                        UserInfo.getUserId()
                    );
                    return null;
                }

                clientData.put('Id', contacts[0].Id);
                clientData.put('Name', contacts[0].Name);
            } else {
                List<Finance_Consult__c> finances = [
                    SELECT Id, Name, National_ID_VAT_Number__c, cPanel_Email__c
                    FROM Finance_Consult__c
                    WHERE cPanel_Email__c = :receiverEmail
                    LIMIT 1
                ];

                if (finances.isEmpty()) {
                    pub.publishNotification(
                        'לא נמצא ייעוץ פיננסי במערכת עם אימייל תואם: ' +
                        receiverEmail,
                        UserInfo.getUserId(),
                        null,
                        UserInfo.getUserId()
                    );
                    return null;
                }

                clientData.put('Id', finances[0].Id);
                clientData.put('Name', finances[0].Name);
            }

            Id logRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            Id inputRecordTypeId = SObjectType.Input_From_External_System__c.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            List<Load_Identifier__c> loadIdentifiers = [
                SELECT
                    Id,
                    Name,
                    Potential__c,
                    Insured_Person__c,
                    RecordTypeId,
                    CreatedDate,
                    Load_Status__c
                FROM Load_Identifier__c
                WHERE
                    RecordTypeId = :logRecordTypeId
                    AND (Load_Status__c = 'Processing'
                    OR Load_Status__c = 'Waiting For Data'
                    OR Load_Status__c = 'Partial Data Received'
                    OR Load_Status__c = 'All Carriers Responded (More May Arrive)')
                    AND (Potential__c = :clientData.get('Id')
                    OR Insured_Person__c = :clientData.get('Id'))
                ORDER BY CreatedDate ASC
                LIMIT 1
            ];

            if (loadIdentifiers.isEmpty()) {
                pub.publishNotification(
                    'לא נמצאה בקשה בתהליך ללקוח: ' + senderEmail,
                    UserInfo.getUserId(),
                    null,
                    UserInfo.getUserId()
                );
                return null;
            }

            Load_Identifier__c loadIdentifier = loadIdentifiers[0];

            // Insert Input Record
            Input_From_External_System__c input = new Input_From_External_System__c();
            input.Carrier__c = carrier.Id;
            input.Direction__c = 'Inbound';
            input.RecordTypeId = inputRecordTypeId;
            input.Carrier_Email__c = carrier.Carrier_Email__c;
            if (isContact) {
                input.Insured_Person__c = clientData.get('Id');
            } else {
                input.Potential__c = clientData.get('Id');
            }
            input.Load_Identifier_Lookup__c = loadIdentifier.Id;

            Database.insert(input); // Ensure input is inserted before using its Id

            // Publish platform event immediately so the email log LWC refreshes
            // for ALL inbound emails, including those with no file attachments.
            // (When files are present, ContentDocumentLinkTriggerHandler will also
            // publish -- the duplicate is harmless since refreshApex is idempotent.)
            publishEmailReceivedEvents(
                isContact,
                clientData.get('Id'),
                carrier.Id
            );

            // Create Task Records
            Task emailTask = new Task();
            emailTask.TaskSubtype = 'Email';
            emailTask.Subject = emailSubject;
            emailTask.Description =
                'Sender: ' +
                senderEmail +
                '\n' +
                'Receiver: ' +
                receiverEmail +
                '\n\n' +
                emailBody;
            emailTask.Status = 'Completed';
            emailTask.Priority = 'Normal';
            emailTask.WhatId = loadIdentifier.Id;
            emailTask.OwnerId = UserInfo.getUserId();

            Task inputTask = emailTask.clone();
            inputTask.WhatId = input.Id;

            Database.insert(new List<Task>{ emailTask, inputTask });

            // Process text attachments
            for (
                Messaging.InboundEmail.TextAttachment txtAttachment : textAttachments
            ) {
                if (
                    txtAttachment.body != null &&
                    !String.isEmpty(txtAttachment.body)
                ) {
                    // ✅ Check VersionData is not null
                    contentVersions.add(
                        new ContentVersion(
                            Title = txtAttachment.fileName != null
                                ? txtAttachment.fileName
                                : 'Untitled.txt', // ✅ Ensure title
                            PathOnClient = txtAttachment.fileName != null
                                ? txtAttachment.fileName
                                : 'Untitled.txt',
                            VersionData = Blob.valueOf(txtAttachment.body),
                            FirstPublishLocationId = input.Id
                        )
                    );
                }
            }

            // Process binary attachments (PDFs, etc.) - Skip images
            for (
                Messaging.InboundEmail.BinaryAttachment binAttachment : binaryAttachments
            ) {
                if (
                    binAttachment.body != null &&
                    binAttachment.body.size() > 0
                ) {
                    String fileName = binAttachment.fileName != null
                        ? binAttachment.fileName.toLowerCase()
                        : '';
                    Boolean isImage =
                        fileName.endsWith('.png') ||
                        fileName.endsWith('.jpg') ||
                        fileName.endsWith('.jpeg') ||
                        fileName.endsWith('.gif') ||
                        fileName.endsWith('.bmp') ||
                        fileName.endsWith('.svg') ||
                        fileName.endsWith('.webp') ||
                        fileName.endsWith('.ico');

                    if (isImage) {
                        continue;
                    }

                    contentVersions.add(
                        new ContentVersion(
                            Title = binAttachment.fileName != null
                                ? binAttachment.fileName
                                : 'Untitled.bin',
                            PathOnClient = binAttachment.fileName != null
                                ? binAttachment.fileName
                                : 'Untitled.bin',
                            VersionData = binAttachment.body,
                            FirstPublishLocationId = input.Id
                        )
                    );
                }
            }

            // Insert Content Versions & Link to Record
            if (!contentVersions.isEmpty()) {
                // FirstPublishLocationId automatically creates ContentDocumentLink
                // which will trigger the ContentDocumentLinkTrigger and publish platform event
                Database.insert(contentVersions);
            }
            // Query Inbound and Outbound Input records for this Load Identifier
            // Get unique carriers that have sent files (inbound with attachments)
            List<Input_From_External_System__c> inboundInputs = [
                SELECT
                    Id,
                    Carrier__c,
                    (SELECT Id FROM ContentDocumentLinks LIMIT 1)
                FROM Input_From_External_System__c
                WHERE
                    Load_Identifier_Lookup__c = :loadIdentifier.Id
                    AND Direction__c = 'Inbound'
            ];

            // Track unique carriers that have responded with at least one file
            Set<Id> carriersWithFilesReceived = new Set<Id>();
            for (Input_From_External_System__c inbound : inboundInputs) {
                if (
                    !inbound.ContentDocumentLinks.isEmpty() &&
                    inbound.Carrier__c != null
                ) {
                    carriersWithFilesReceived.add(inbound.Carrier__c);
                }
            }

            // Get unique carriers we sent requests to (outbound)
            List<AggregateResult> outboundCarriers = [
                SELECT Carrier__c
                FROM Input_From_External_System__c
                WHERE
                    Load_Identifier_Lookup__c = :loadIdentifier.Id
                    AND Direction__c = 'Outbound'
                    AND Carrier__c != NULL
                GROUP BY Carrier__c
            ];

            Integer expectedCarriersCount = outboundCarriers.size();
            Integer respondedCarriersCount = carriersWithFilesReceived.size();

            pub.publishNotification(
                'מייל עובד בהצלחה מכתובת ' +
                    senderEmail +
                    'לכתובת' +
                    receiverEmail,
                UserInfo.getUserId(),
                null,
                UserInfo.getUserId()
            );

            // Update status based on unique carriers that responded with files
            if (respondedCarriersCount == 0) {
                // No carriers have sent files yet - keep current status
                // (could be 'Waiting For Data' or 'Processing')
            } else if (respondedCarriersCount < expectedCarriersCount) {
                // At least one carrier responded with files, but not all
                loadIdentifier.Load_Status__c = 'Partial Data Received';
                Database.update(loadIdentifier);
            } else if (respondedCarriersCount >= expectedCarriersCount) {
                // All expected carriers have sent at least one file
                // They can continue sending more files - status reflects this
                loadIdentifier.Load_Status__c = 'All Carriers Responded (More May Arrive)';
                Database.update(loadIdentifier);
            }
            return result;
        } catch (Exception e) {
            pub.publishNotification(
                'שגיאה בקבלת מייל ' + e.getMessage(),
                UserInfo.getUserId(),
                null,
                UserInfo.getUserId()
            );
            return null;
        }
    }

    // Publishes Insurance_Files_Received__e for the person record and all
    // cross-resolved related records (Contact <-> Finance_Consult__c) so the
    // email log LWC refreshes on whichever record page is currently open.
    private void publishEmailReceivedEvents(
        Boolean isContact,
        String personRecordId,
        String carrierId
    ) {
        Map<String, Insurance_Files_Received__e> events = new Map<String, Insurance_Files_Received__e>();

        Insurance_Files_Received__e primaryEvent = new Insurance_Files_Received__e();
        primaryEvent.Record_Id__c = personRecordId;
        primaryEvent.Carrier_Id__c = carrierId;
        events.put(personRecordId, primaryEvent);

        if (isContact) {
            // Also publish for all related Finance_Consult__c records
            for (Finance_Consult__c fc : [
                SELECT Id
                FROM Finance_Consult__c
                WHERE Insured_Person__c = :personRecordId
            ]) {
                if (!events.containsKey(fc.Id)) {
                    Insurance_Files_Received__e fcEvent = new Insurance_Files_Received__e();
                    fcEvent.Record_Id__c = fc.Id;
                    fcEvent.Carrier_Id__c = carrierId;
                    events.put(fc.Id, fcEvent);
                }
            }
        } else {
            // personRecordId is a Finance_Consult__c — also publish for its Contact
            List<Finance_Consult__c> fcs = [
                SELECT Id, Insured_Person__c
                FROM Finance_Consult__c
                WHERE Id = :personRecordId AND Insured_Person__c != NULL
                LIMIT 1
            ];
            if (!fcs.isEmpty() && fcs[0].Insured_Person__c != null) {
                String contactId = fcs[0].Insured_Person__c;
                if (!events.containsKey(contactId)) {
                    Insurance_Files_Received__e contactEvent = new Insurance_Files_Received__e();
                    contactEvent.Record_Id__c = contactId;
                    contactEvent.Carrier_Id__c = carrierId;
                    events.put(contactId, contactEvent);
                }
                // Also publish for sibling Finance_Consult__c records
                for (Finance_Consult__c sibling : [
                    SELECT Id
                    FROM Finance_Consult__c
                    WHERE Insured_Person__c = :contactId
                ]) {
                    if (!events.containsKey(sibling.Id)) {
                        Insurance_Files_Received__e siblingEvent = new Insurance_Files_Received__e();
                        siblingEvent.Record_Id__c = sibling.Id;
                        siblingEvent.Carrier_Id__c = carrierId;
                        events.put(sibling.Id, siblingEvent);
                    }
                }
            }
        }

        if (!events.isEmpty()) {
            EventBus.publish(events.values());
        }
    }
}