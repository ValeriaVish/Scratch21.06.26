@isTest
private class ThirdPartyEmailLogControllerTest {
    @testSetup
    static void setupTestData() {
        Id insuranceCompanyRtId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Insurance_Companies')
            .getRecordTypeId();

        Account carrier1 = new Account(
            Name = 'Carrier Alpha',
            RecordTypeId = insuranceCompanyRtId,
            Logo_Static_Resource_Name__c = 'carrier_alpha_logo',
            Carrier_Email__c = 'alpha@carrier.com',
            Mobile_Phone__c = '0500000001',
            Vat_Number__c = '111111111'
        );
        Account carrier2 = new Account(
            Name = 'Carrier Beta',
            RecordTypeId = insuranceCompanyRtId,
            Carrier_Email__c = 'beta@carrier.com',
            Mobile_Phone__c = '0500000002',
            Vat_Number__c = '222222222'
        );
        insert new List<Account>{ carrier1, carrier2 };

        Id householdRtId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Household')
            .getRecordTypeId();
        Account household = new Account(
            Name = 'Test Household',
            RecordTypeId = householdRtId
        );
        insert household;

        Id clientRtId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
            .get('Client')
            .getRecordTypeId();
        Contact insuredPerson = new Contact(
            FirstName = 'John',
            LastName = 'Doe',
            RecordTypeId = clientRtId,
            Household__c = household.Id
        );
        insert insuredPerson;

        Finance_Consult__c potential = new Finance_Consult__c(
            First_Name__c = 'Jane',
            Last_Name__c = 'Smith',
            Client__c = household.Id,
            Insured_Person__c = insuredPerson.Id
        );
        insert potential;

        Finance_Consult__c standaloneFC = new Finance_Consult__c(
            First_Name__c = 'Bob',
            Last_Name__c = 'Jones',
            Client__c = household.Id
        );
        insert standaloneFC;

        Id loadInsuranceRtId = Schema.SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
            .get('Insurance_Companies')
            .getRecordTypeId();

        Load_Identifier__c load1 = new Load_Identifier__c(
            RecordTypeId = loadInsuranceRtId,
            Insured_Person__c = insuredPerson.Id,
            Load_Status__c = 'Waiting For Data',
            Mode__c = 'Automatic'
        );
        Load_Identifier__c load2 = new Load_Identifier__c(
            RecordTypeId = loadInsuranceRtId,
            Insured_Person__c = insuredPerson.Id,
            Load_Status__c = 'Partial Data Received',
            Mode__c = 'Automatic'
        );
        insert new List<Load_Identifier__c>{ load1, load2 };

        Id inputInsuranceRtId = Schema.SObjectType.Input_From_External_System__c.getRecordTypeInfosByDeveloperName()
            .get('Insurance_Companies')
            .getRecordTypeId();

        // Outbound (sent to carrier1, load1)
        Input_From_External_System__c outboundInput = new Input_From_External_System__c(
            Name = 'Outbound - Alpha Load1',
            RecordTypeId = inputInsuranceRtId,
            Insured_Person__c = insuredPerson.Id,
            Carrier__c = carrier1.Id,
            Carrier_Email__c = 'alpha@carrier.com',
            Direction__c = 'Outbound',
            Load_Identifier_Lookup__c = load1.Id
        );
        // Inbound with attachment (from carrier1, load1)
        Input_From_External_System__c inboundWithFile = new Input_From_External_System__c(
            Name = 'Inbound - Alpha Load1 With File',
            RecordTypeId = inputInsuranceRtId,
            Insured_Person__c = insuredPerson.Id,
            Carrier__c = carrier1.Id,
            Carrier_Email__c = 'alpha@carrier.com',
            Direction__c = 'Inbound',
            Load_Identifier_Lookup__c = load1.Id
        );
        // Inbound without attachment (from carrier2, load1 — link reply)
        Input_From_External_System__c inboundNoFile = new Input_From_External_System__c(
            Name = 'Inbound - Beta Load1 No File',
            RecordTypeId = inputInsuranceRtId,
            Insured_Person__c = insuredPerson.Id,
            Carrier__c = carrier2.Id,
            Carrier_Email__c = 'beta@carrier.com',
            Direction__c = 'Inbound',
            Load_Identifier_Lookup__c = load1.Id
        );
        // Outbound for load2 (different load)
        Input_From_External_System__c outboundLoad2 = new Input_From_External_System__c(
            Name = 'Outbound - Alpha Load2',
            RecordTypeId = inputInsuranceRtId,
            Insured_Person__c = insuredPerson.Id,
            Carrier__c = carrier1.Id,
            Carrier_Email__c = 'alpha@carrier.com',
            Direction__c = 'Outbound',
            Load_Identifier_Lookup__c = load2.Id
        );
        // Input for Finance_Consult__c
        Input_From_External_System__c fcInput = new Input_From_External_System__c(
            Name = 'Outbound - Alpha FC',
            RecordTypeId = inputInsuranceRtId,
            Potential__c = potential.Id,
            Carrier__c = carrier1.Id,
            Carrier_Email__c = 'alpha@carrier.com',
            Direction__c = 'Outbound',
            Load_Identifier_Lookup__c = load1.Id
        );
        // Input for standalone FC
        Input_From_External_System__c standaloneInput = new Input_From_External_System__c(
            Name = 'Outbound - Alpha Standalone',
            RecordTypeId = inputInsuranceRtId,
            Potential__c = standaloneFC.Id,
            Carrier__c = carrier1.Id,
            Carrier_Email__c = 'alpha@carrier.com',
            Direction__c = 'Outbound'
        );
        insert new List<Input_From_External_System__c>{
            outboundInput,
            inboundWithFile,
            inboundNoFile,
            outboundLoad2,
            fcInput,
            standaloneInput
        };

        // Attach tasks to inputs (mimicking InsuranceCompaniesQueueable/EmailService)
        Task outboundTask = new Task(
            TaskSubtype = 'Email',
            Subject = 'Request for policy copies - ID 123456789',
            Description = 'Sender: client@productivedev.co\nReceiver: alpha@carrier.com\n\nPlease provide policy copies.',
            Status = 'Completed',
            Priority = 'Normal',
            WhatId = outboundInput.Id
        );
        Task inboundTask = new Task(
            TaskSubtype = 'Email',
            Subject = 'RE: Request for policy copies - ID 123456789',
            Description = 'Sender: alpha@carrier.com\nReceiver: client@productivedev.co\n\nPlease find attached. Download also from https://carrier.com/docs/abc123',
            Status = 'Completed',
            Priority = 'Normal',
            WhatId = inboundWithFile.Id
        );
        Task inboundNoFileTask = new Task(
            TaskSubtype = 'Email',
            Subject = 'RE: Request - link only',
            Description = 'Sender: beta@carrier.com\nReceiver: client@productivedev.co\n\nDownload from https://beta.com/otp/xyz',
            Status = 'Completed',
            Priority = 'Normal',
            WhatId = inboundNoFile.Id
        );
        insert new List<Task>{ outboundTask, inboundTask, inboundNoFileTask };

        // Attach a file to inboundWithFile
        ContentVersion cv = new ContentVersion(
            Title = 'Policy Document Alpha',
            PathOnClient = 'alpha_policy.pdf',
            VersionData = Blob.valueOf('policy content'),
            IsMajorVersion = true
        );
        insert cv;

        ContentVersion insertedCv = [
            SELECT Id, ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
            LIMIT 1
        ];

        ContentDocumentLink cdl = new ContentDocumentLink(
            LinkedEntityId = inboundWithFile.Id,
            ContentDocumentId = insertedCv.ContentDocumentId,
            ShareType = 'V',
            Visibility = 'AllUsers'
        );
        insert cdl;
    }

    @isTest
    static void testGetEmailLog_Contact_ReturnsAllEntries() {
        Contact insuredPerson = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'Doe'
            LIMIT 1
        ];

        Test.startTest();
        List<ThirdPartyEmailLogController.EmailLogEntry> result = ThirdPartyEmailLogController.getEmailLog(
            insuredPerson.Id,
            null
        );
        Test.stopTest();

        // Should include entries from Contact + linked Finance_Consult__c
        // Contact: outboundInput (load1), inboundWithFile (load1), inboundNoFile (load1), outboundLoad2 (load2)
        // Linked FC: fcInput (load1)
        System.assert(
            result.size() >= 4,
            'Should return at least 4 entries across both loads. Actual: ' +
            result.size()
        );
    }

    @isTest
    static void testGetEmailLog_Contact_BothDirections() {
        Contact insuredPerson = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'Doe'
            LIMIT 1
        ];

        Test.startTest();
        List<ThirdPartyEmailLogController.EmailLogEntry> result = ThirdPartyEmailLogController.getEmailLog(
            insuredPerson.Id,
            null
        );
        Test.stopTest();

        Boolean hasOutbound = false;
        Boolean hasInbound = false;
        for (ThirdPartyEmailLogController.EmailLogEntry entry : result) {
            if (entry.direction == 'Outbound') {
                hasOutbound = true;
            }
            if (entry.direction == 'Inbound') {
                hasInbound = true;
            }
        }
        System.assert(hasOutbound, 'Should include Outbound entries');
        System.assert(hasInbound, 'Should include Inbound entries');
    }

    @isTest
    static void testGetEmailLog_WithLoadFilter_ReturnsOnlyThatLoad() {
        Contact insuredPerson = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'Doe'
            LIMIT 1
        ];
        Load_Identifier__c load2 = [
            SELECT Id
            FROM Load_Identifier__c
            WHERE Load_Status__c = 'Partial Data Received'
            LIMIT 1
        ];

        Test.startTest();
        List<ThirdPartyEmailLogController.EmailLogEntry> result = ThirdPartyEmailLogController.getEmailLog(
            insuredPerson.Id,
            load2.Id
        );
        Test.stopTest();

        // Only outboundLoad2 belongs to load2
        System.assertEquals(
            1,
            result.size(),
            'Should return 1 entry for load2. Actual: ' + result.size()
        );
        System.assertEquals(
            'Outbound',
            result[0].direction,
            'Entry should be Outbound'
        );
    }

    @isTest
    static void testGetEmailLog_SubjectAndBodyParsed() {
        Contact insuredPerson = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'Doe'
            LIMIT 1
        ];
        Load_Identifier__c load1 = [
            SELECT Id
            FROM Load_Identifier__c
            WHERE Load_Status__c = 'Waiting For Data'
            LIMIT 1
        ];

        Test.startTest();
        List<ThirdPartyEmailLogController.EmailLogEntry> result = ThirdPartyEmailLogController.getEmailLog(
            insuredPerson.Id,
            load1.Id
        );
        Test.stopTest();

        // Find the outbound entry for carrier alpha
        ThirdPartyEmailLogController.EmailLogEntry outboundEntry;
        for (ThirdPartyEmailLogController.EmailLogEntry entry : result) {
            if (
                entry.direction == 'Outbound' &&
                entry.carrierName == 'Carrier Alpha'
            ) {
                outboundEntry = entry;
                break;
            }
        }

        System.assertNotEquals(
            null,
            outboundEntry,
            'Should find outbound Carrier Alpha entry'
        );
        System.assertEquals(
            'Request for policy copies - ID 123456789',
            outboundEntry.subject,
            'Subject should be parsed correctly'
        );
        System.assertEquals(
            'client@productivedev.co',
            outboundEntry.senderEmail,
            'Sender should be parsed correctly'
        );
        System.assertEquals(
            'alpha@carrier.com',
            outboundEntry.receiverEmail,
            'Receiver should be parsed correctly'
        );
        System.assert(
            outboundEntry.body.contains('Please provide policy copies'),
            'Body should be parsed correctly'
        );
    }

    @isTest
    static void testGetEmailLog_HasAttachment_DetectedCorrectly() {
        Contact insuredPerson = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'Doe'
            LIMIT 1
        ];
        Load_Identifier__c load1 = [
            SELECT Id
            FROM Load_Identifier__c
            WHERE Load_Status__c = 'Waiting For Data'
            LIMIT 1
        ];

        Test.startTest();
        List<ThirdPartyEmailLogController.EmailLogEntry> result = ThirdPartyEmailLogController.getEmailLog(
            insuredPerson.Id,
            load1.Id
        );
        Test.stopTest();

        ThirdPartyEmailLogController.EmailLogEntry inboundWithFile;
        ThirdPartyEmailLogController.EmailLogEntry inboundNoFile;
        for (ThirdPartyEmailLogController.EmailLogEntry entry : result) {
            if (
                entry.direction == 'Inbound' &&
                entry.carrierName == 'Carrier Alpha'
            ) {
                inboundWithFile = entry;
            }
            if (
                entry.direction == 'Inbound' &&
                entry.carrierName == 'Carrier Beta'
            ) {
                inboundNoFile = entry;
            }
        }

        System.assertNotEquals(
            null,
            inboundWithFile,
            'Should find Carrier Alpha inbound entry'
        );
        System.assertEquals(
            true,
            inboundWithFile.hasAttachment,
            'Carrier Alpha inbound should have attachment'
        );
        System.assertNotEquals(
            null,
            inboundWithFile.contentDocumentId,
            'Carrier Alpha inbound should have contentDocumentId populated'
        );
        System.assertNotEquals(
            null,
            inboundWithFile.carrierId,
            'Carrier Alpha inbound should have carrierId populated'
        );
        System.assertNotEquals(
            null,
            inboundWithFile.loadId,
            'Carrier Alpha inbound should have loadId populated'
        );

        System.assertNotEquals(
            null,
            inboundNoFile,
            'Should find Carrier Beta inbound entry'
        );
        System.assertEquals(
            false,
            inboundNoFile.hasAttachment,
            'Carrier Beta inbound should have no attachment'
        );
        System.assertEquals(
            null,
            inboundNoFile.contentDocumentId,
            'Carrier Beta inbound with no attachment should have null contentDocumentId'
        );
        System.assertNotEquals(
            null,
            inboundNoFile.carrierId,
            'Carrier Beta inbound should have carrierId populated'
        );
    }

    @isTest
    static void testGetEmailLog_FinanceConsult_ResolvesContact() {
        Contact insuredPerson = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'Doe'
            LIMIT 1
        ];
        Finance_Consult__c potential = [
            SELECT Id
            FROM Finance_Consult__c
            WHERE Insured_Person__c = :insuredPerson.Id
            LIMIT 1
        ];

        Test.startTest();
        List<ThirdPartyEmailLogController.EmailLogEntry> result = ThirdPartyEmailLogController.getEmailLog(
            potential.Id,
            null
        );
        Test.stopTest();

        System.assert(
            result.size() >= 4,
            'Finance_Consult__c should resolve linked Contact data. Got: ' +
            result.size()
        );
    }

    @isTest
    static void testGetEmailLog_StandaloneFC_ReturnsOnlyOwnEntries() {
        Finance_Consult__c standaloneFC = [
            SELECT Id
            FROM Finance_Consult__c
            WHERE Last_Name__c = 'Jones'
            LIMIT 1
        ];

        Test.startTest();
        List<ThirdPartyEmailLogController.EmailLogEntry> result = ThirdPartyEmailLogController.getEmailLog(
            standaloneFC.Id,
            null
        );
        Test.stopTest();

        System.assertEquals(
            1,
            result.size(),
            'Standalone FC should return only its own entry. Got: ' +
            result.size()
        );
    }

    @isTest
    static void testGetEmailLog_EmptyResult() {
        Id clientRtId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
            .get('Client')
            .getRecordTypeId();
        Contact emptyContact = new Contact(
            FirstName = 'Empty',
            LastName = 'Person',
            RecordTypeId = clientRtId
        );
        insert emptyContact;

        Test.startTest();
        List<ThirdPartyEmailLogController.EmailLogEntry> result = ThirdPartyEmailLogController.getEmailLog(
            emptyContact.Id,
            null
        );
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertEquals(0, result.size(), 'Should return empty list');
    }

    @isTest
    static void testGetEmailLog_NullRecordId_ThrowsException() {
        Boolean exceptionThrown = false;
        String exceptionMessage = '';

        Test.startTest();
        try {
            ThirdPartyEmailLogController.getEmailLog(null, null);
        } catch (AuraHandledException e) {
            exceptionThrown = true;
            exceptionMessage = e.getMessage();
        } catch (Exception e) {
            exceptionThrown = true;
            exceptionMessage = e.getMessage();
        }
        Test.stopTest();

        System.assertEquals(
            true,
            exceptionThrown,
            'Should have thrown an exception'
        );
        System.assert(
            exceptionMessage.contains('Record ID is required'),
            'Exception should mention Record ID. Actual: ' + exceptionMessage
        );
    }

    @isTest
    static void testGetEmailLog_UnsupportedObject_ThrowsException() {
        Account acc = new Account(Name = 'Test Account');
        insert acc;

        Boolean exceptionThrown = false;

        Test.startTest();
        try {
            ThirdPartyEmailLogController.getEmailLog(acc.Id, null);
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        } catch (Exception e) {
            exceptionThrown = true;
        }
        Test.stopTest();

        System.assertEquals(
            true,
            exceptionThrown,
            'Should throw for unsupported object type'
        );
    }

    @isTest
    static void testGetLoadOptions_Contact_ReturnsLoads() {
        Contact insuredPerson = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'Doe'
            LIMIT 1
        ];

        Test.startTest();
        List<ThirdPartyEmailLogController.LoadOption> result = ThirdPartyEmailLogController.getLoadOptions(
            insuredPerson.Id
        );
        Test.stopTest();

        System.assertEquals(
            2,
            result.size(),
            'Should return 2 load options. Got: ' + result.size()
        );
        for (ThirdPartyEmailLogController.LoadOption option : result) {
            System.assertNotEquals(
                null,
                option.loadId,
                'Load option should have Id'
            );
            System.assertNotEquals(
                null,
                option.label,
                'Load option should have label'
            );
            System.assertNotEquals(
                null,
                option.status,
                'Load option should have status'
            );
        }
    }

    @isTest
    static void testGetLoadOptions_NullRecordId_ThrowsException() {
        Boolean exceptionThrown = false;
        String exceptionMessage = '';

        Test.startTest();
        try {
            ThirdPartyEmailLogController.getLoadOptions(null);
        } catch (AuraHandledException e) {
            exceptionThrown = true;
            exceptionMessage = e.getMessage();
        } catch (Exception e) {
            exceptionThrown = true;
            exceptionMessage = e.getMessage();
        }
        Test.stopTest();

        System.assertEquals(
            true,
            exceptionThrown,
            'Should have thrown an exception'
        );
        System.assert(
            exceptionMessage.contains('Record ID is required'),
            'Exception should mention Record ID. Actual: ' + exceptionMessage
        );
    }

    @isTest
    static void testGetLoadOptions_EmptyResult() {
        Id clientRtId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
            .get('Client')
            .getRecordTypeId();
        Contact emptyContact = new Contact(
            FirstName = 'Empty2',
            LastName = 'Person2',
            RecordTypeId = clientRtId
        );
        insert emptyContact;

        Test.startTest();
        List<ThirdPartyEmailLogController.LoadOption> result = ThirdPartyEmailLogController.getLoadOptions(
            emptyContact.Id
        );
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertEquals(0, result.size(), 'Should return empty list');
    }
}