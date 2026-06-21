@isTest
private class ThirdPartyReceivedPoliciesControllerTest {
    @testSetup
    static void setupTestData() {
        // Create Insurance Companies (Carriers)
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
            Logo_Static_Resource_Name__c = 'carrier_beta_logo',
            Carrier_Email__c = 'beta@carrier.com',
            Mobile_Phone__c = '0500000002',
            Vat_Number__c = '222222222'
        );
        Account carrier3 = new Account(
            Name = 'Carrier Gamma',
            RecordTypeId = insuranceCompanyRtId,
            Carrier_Email__c = 'gamma@carrier.com',
            Mobile_Phone__c = '0500000003',
            Vat_Number__c = '333333333'
        );
        insert new List<Account>{ carrier1, carrier2, carrier3 };

        // Create Household Account
        Id householdRtId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Household')
            .getRecordTypeId();
        Account household = new Account(
            Name = 'Test Household',
            RecordTypeId = householdRtId
        );
        insert household;

        // Create Contact (Insured Person)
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

        // Create Finance Consult (Potential) linked to Contact
        Finance_Consult__c potential = new Finance_Consult__c(
            First_Name__c = 'Jane',
            Last_Name__c = 'Smith',
            Client__c = household.Id,
            Insured_Person__c = insuredPerson.Id
        );
        insert potential;

        // Create another Finance Consult without linked Contact
        Finance_Consult__c standaloneFC = new Finance_Consult__c(
            First_Name__c = 'Bob',
            Last_Name__c = 'Jones',
            Client__c = household.Id
        );
        insert standaloneFC;

        // Get Insurance_Companies record type for Input_From_External_System__c
        Id inputInsuranceRtId = Schema.SObjectType.Input_From_External_System__c.getRecordTypeInfosByDeveloperName()
            .get('Insurance_Companies')
            .getRecordTypeId();

        // Create Input_From_External_System__c records for Contact
        Input_From_External_System__c input1 = new Input_From_External_System__c(
            Name = 'Input 1 - Contact',
            RecordTypeId = inputInsuranceRtId,
            Insured_Person__c = insuredPerson.Id,
            Carrier__c = carrier1.Id,
            Direction__c = 'Inbound'
        );
        Input_From_External_System__c input2 = new Input_From_External_System__c(
            Name = 'Input 2 - Contact',
            RecordTypeId = inputInsuranceRtId,
            Insured_Person__c = insuredPerson.Id,
            Carrier__c = carrier2.Id,
            Direction__c = 'Inbound'
        );
        // Input without carrier (should be excluded)
        Input_From_External_System__c input3 = new Input_From_External_System__c(
            Name = 'Input 3 - Contact No Carrier',
            RecordTypeId = inputInsuranceRtId,
            Insured_Person__c = insuredPerson.Id,
            Direction__c = 'Inbound'
        );
        // Input with Outbound direction (should be excluded)
        Input_From_External_System__c input4 = new Input_From_External_System__c(
            Name = 'Input 4 - Contact Outbound',
            RecordTypeId = inputInsuranceRtId,
            Insured_Person__c = insuredPerson.Id,
            Carrier__c = carrier3.Id,
            Direction__c = 'Outbound'
        );

        // Create Input_From_External_System__c records for Finance_Consult__c
        Input_From_External_System__c input5 = new Input_From_External_System__c(
            Name = 'Input 5 - Potential',
            RecordTypeId = inputInsuranceRtId,
            Potential__c = potential.Id,
            Carrier__c = carrier1.Id,
            Direction__c = 'Inbound'
        );
        Input_From_External_System__c input6 = new Input_From_External_System__c(
            Name = 'Input 6 - Potential',
            RecordTypeId = inputInsuranceRtId,
            Potential__c = potential.Id,
            Carrier__c = carrier3.Id,
            Direction__c = 'Inbound'
        );

        // Create Input for standalone Finance_Consult__c
        Input_From_External_System__c input7 = new Input_From_External_System__c(
            Name = 'Input 7 - Standalone FC',
            RecordTypeId = inputInsuranceRtId,
            Potential__c = standaloneFC.Id,
            Carrier__c = carrier2.Id,
            Direction__c = 'Inbound'
        );

        insert new List<Input_From_External_System__c>{
            input1,
            input2,
            input3,
            input4,
            input5,
            input6,
            input7
        };

        // Create ContentVersions and attach files to inputs
        ContentVersion cv1 = new ContentVersion(
            Title = 'Policy Document 1',
            PathOnClient = 'policy1.pdf',
            VersionData = Blob.valueOf('Sample policy document 1 content'),
            IsMajorVersion = true
        );
        ContentVersion cv2 = new ContentVersion(
            Title = 'Policy Document 2',
            PathOnClient = 'policy2.pdf',
            VersionData = Blob.valueOf('Sample policy document 2 content'),
            IsMajorVersion = true
        );
        ContentVersion cv3 = new ContentVersion(
            Title = 'Policy Document 3',
            PathOnClient = 'policy3.pdf',
            VersionData = Blob.valueOf('Sample policy document 3 content'),
            IsMajorVersion = true
        );
        ContentVersion cv4 = new ContentVersion(
            Title = 'Policy Document 4',
            PathOnClient = 'policy4.xlsx',
            VersionData = Blob.valueOf('Sample policy document 4 content'),
            IsMajorVersion = true
        );
        ContentVersion cv5 = new ContentVersion(
            Title = 'Policy Document 5',
            PathOnClient = 'policy5.pdf',
            VersionData = Blob.valueOf('Sample policy document 5 content'),
            IsMajorVersion = true
        );
        ContentVersion cv6 = new ContentVersion(
            Title = 'Policy Document 6',
            PathOnClient = 'policy6.pdf',
            VersionData = Blob.valueOf('Sample policy document 6 content'),
            IsMajorVersion = true
        );
        insert new List<ContentVersion>{ cv1, cv2, cv3, cv4, cv5, cv6 };

        // Query to get ContentDocumentIds
        List<ContentVersion> insertedVersions = [
            SELECT Id, ContentDocumentId
            FROM ContentVersion
            WHERE
                Id IN :new List<Id>{
                    cv1.Id,
                    cv2.Id,
                    cv3.Id,
                    cv4.Id,
                    cv5.Id,
                    cv6.Id
                }
        ];

        Map<Id, Id> versionToDocMap = new Map<Id, Id>();
        for (ContentVersion cv : insertedVersions) {
            versionToDocMap.put(cv.Id, cv.ContentDocumentId);
        }

        // Link files to Input records
        // input1 (Carrier1) - 2 files
        ContentDocumentLink cdl1 = new ContentDocumentLink(
            LinkedEntityId = input1.Id,
            ContentDocumentId = versionToDocMap.get(cv1.Id),
            ShareType = 'V',
            Visibility = 'AllUsers'
        );
        ContentDocumentLink cdl2 = new ContentDocumentLink(
            LinkedEntityId = input1.Id,
            ContentDocumentId = versionToDocMap.get(cv2.Id),
            ShareType = 'V',
            Visibility = 'AllUsers'
        );
        // input2 (Carrier2) - 1 file
        ContentDocumentLink cdl3 = new ContentDocumentLink(
            LinkedEntityId = input2.Id,
            ContentDocumentId = versionToDocMap.get(cv3.Id),
            ShareType = 'V',
            Visibility = 'AllUsers'
        );
        // input3 (no carrier) - 1 file (should be excluded)
        ContentDocumentLink cdl4 = new ContentDocumentLink(
            LinkedEntityId = input3.Id,
            ContentDocumentId = versionToDocMap.get(cv4.Id),
            ShareType = 'V',
            Visibility = 'AllUsers'
        );
        // input5 (Carrier1 for Potential) - use cv5
        ContentDocumentLink cdl5 = new ContentDocumentLink(
            LinkedEntityId = input5.Id,
            ContentDocumentId = versionToDocMap.get(cv5.Id),
            ShareType = 'V',
            Visibility = 'AllUsers'
        );
        // input6 (Carrier3 for Potential) - use cv6
        ContentDocumentLink cdl6 = new ContentDocumentLink(
            LinkedEntityId = input6.Id,
            ContentDocumentId = versionToDocMap.get(cv6.Id),
            ShareType = 'V',
            Visibility = 'AllUsers'
        );
        // input7 (Carrier2 for standalone FC) - use cv2
        ContentDocumentLink cdl7 = new ContentDocumentLink(
            LinkedEntityId = input7.Id,
            ContentDocumentId = versionToDocMap.get(cv2.Id),
            ShareType = 'V',
            Visibility = 'AllUsers'
        );

        insert new List<ContentDocumentLink>{
            cdl1,
            cdl2,
            cdl3,
            cdl4,
            cdl5,
            cdl6,
            cdl7
        };
    }

    @isTest
    static void testGetCarriersWithFiles_Contact_Success() {
        // Get the test contact
        Contact insuredPerson = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'Doe'
            LIMIT 1
        ];

        Test.startTest();
        List<ThirdPartyReceivedPoliciesController.CarrierWrapper> result = ThirdPartyReceivedPoliciesController.getCarriersWithFiles(
            insuredPerson.Id
        );
        Test.stopTest();

        // NEW BEHAVIOR: Should return merged files from Contact + linked Finance_Consult__c
        // Contact has: Carrier Alpha (2 files), Carrier Beta (1 file)
        // Linked FC has: Carrier Alpha (1 file), Carrier Gamma (1 file)
        // Merged result: Carrier Alpha (3 files), Carrier Beta (1 file), Carrier Gamma (1 file)
        System.assertEquals(
            3,
            result.size(),
            'Should return 3 carriers with merged files from Contact and linked Finance_Consult__c'
        );

        // Check sorting (alphabetically by carrier name)
        System.assertEquals(
            'Carrier Alpha',
            result[0].carrierName,
            'First carrier should be Alpha'
        );
        System.assertEquals(
            'Carrier Beta',
            result[1].carrierName,
            'Second carrier should be Beta'
        );
        System.assertEquals(
            'Carrier Gamma',
            result[2].carrierName,
            'Third carrier should be Gamma'
        );

        // Check Carrier Alpha details - should have files from both Contact and FC
        System.assertEquals(
            'carrier_alpha_logo',
            result[0].logoResourceName,
            'Carrier Alpha should have logo resource'
        );
        System.assertEquals(
            3,
            result[0].files.size(),
            'Carrier Alpha should have 3 files (2 from Contact + 1 from FC)'
        );

        // Check Carrier Beta details
        System.assertEquals(
            'carrier_beta_logo',
            result[1].logoResourceName,
            'Carrier Beta should have logo resource'
        );
        System.assertEquals(
            1,
            result[1].files.size(),
            'Carrier Beta should have 1 file from Contact'
        );

        // Check Carrier Gamma details - new carrier from linked FC
        System.assertEquals(
            1,
            result[2].files.size(),
            'Carrier Gamma should have 1 file from linked Finance_Consult__c'
        );

        // Verify file details for first file
        ThirdPartyReceivedPoliciesController.FileWrapper file1 = result[0]
            .files[0];
        System.assertNotEquals(
            null,
            file1.contentDocumentId,
            'File should have content document ID'
        );
        System.assertNotEquals(null, file1.title, 'File should have title');
        System.assertNotEquals(
            null,
            file1.fileExtension,
            'File should have extension'
        );
        System.assertNotEquals(
            null,
            file1.createdDate,
            'File should have created date'
        );
        System.assertNotEquals(null, file1.fileSize, 'File should have size');
    }

    @isTest
    static void testGetCarriersWithFiles_FinanceConsult_Success() {
        // Get the Contact first
        Contact insuredPerson = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'Doe'
            LIMIT 1
        ];

        // Get the test finance consult (linked to this Contact)
        Finance_Consult__c potential = [
            SELECT Id
            FROM Finance_Consult__c
            WHERE Insured_Person__c = :insuredPerson.Id
            LIMIT 1
        ];

        Test.startTest();
        List<ThirdPartyReceivedPoliciesController.CarrierWrapper> result = ThirdPartyReceivedPoliciesController.getCarriersWithFiles(
            potential.Id
        );
        Test.stopTest();

        // NEW BEHAVIOR: Should return merged files from linked Contact + all related Finance_Consult__c
        // Same result as Contact test since they're linked
        // Contact has: Carrier Alpha (2 files), Carrier Beta (1 file)
        // FC has: Carrier Alpha (1 file), Carrier Gamma (1 file)
        // Merged: Carrier Alpha (3 files), Carrier Beta (1 file), Carrier Gamma (1 file)
        System.assertEquals(
            3,
            result.size(),
            'Should return 3 carriers with merged files'
        );
        System.assertEquals(
            'Carrier Alpha',
            result[0].carrierName,
            'First carrier should be Alpha'
        );
        System.assertEquals(
            3,
            result[0].files.size(),
            'Carrier Alpha should have 3 files (2 from Contact + 1 from FC)'
        );
    }

    @isTest
    static void testGetCarriersWithFiles_StandaloneFinanceConsult() {
        // Get the standalone finance consult (no linked Contact)
        Finance_Consult__c standaloneFC = [
            SELECT Id
            FROM Finance_Consult__c
            WHERE Last_Name__c = 'Jones'
            LIMIT 1
        ];

        Test.startTest();
        List<ThirdPartyReceivedPoliciesController.CarrierWrapper> result = ThirdPartyReceivedPoliciesController.getCarriersWithFiles(
            standaloneFC.Id
        );
        Test.stopTest();

        // Should only return files for this standalone FC
        System.assertEquals(
            1,
            result.size(),
            'Should return 1 carrier for standalone Finance_Consult__c'
        );
        System.assertEquals(
            'Carrier Beta',
            result[0].carrierName,
            'Should return Carrier Beta'
        );
        System.assertEquals(
            1,
            result[0].files.size(),
            'Carrier should have 1 file'
        );
    }

    @isTest
    static void testGetCarriersWithFiles_NoFiles_EmptyList() {
        // Create a new contact without any inputs
        Id clientRtId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
            .get('Client')
            .getRecordTypeId();
        Contact newContact = new Contact(
            FirstName = 'New',
            LastName = 'Contact',
            RecordTypeId = clientRtId
        );
        insert newContact;

        Test.startTest();
        List<ThirdPartyReceivedPoliciesController.CarrierWrapper> result = ThirdPartyReceivedPoliciesController.getCarriersWithFiles(
            newContact.Id
        );
        Test.stopTest();

        // Should return empty list, not null
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertEquals(0, result.size(), 'Should return empty list');
    }

    @isTest
    static void testGetCarriersWithFiles_NullRecordId_ThrowsException() {
        Boolean exceptionThrown = false;
        String exceptionMessage = '';

        Test.startTest();
        try {
            ThirdPartyReceivedPoliciesController.getCarriersWithFiles(null);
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
            'Should have thrown an exception for null record ID'
        );
        System.assert(
            exceptionMessage.contains('Record ID is required'),
            'Exception message should indicate record ID is required. Actual: ' +
            exceptionMessage
        );
    }

    @isTest
    static void testGetCarriersWithFiles_UnsupportedObject_ThrowsException() {
        // Create an Account (unsupported object type)
        Account acc = new Account(Name = 'Test Account');
        insert acc;

        Boolean exceptionThrown = false;
        String exceptionMessage = '';

        Test.startTest();
        try {
            ThirdPartyReceivedPoliciesController.getCarriersWithFiles(acc.Id);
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
            'Should have thrown an exception for unsupported object'
        );
        System.assert(
            exceptionMessage.contains('Unsupported object type'),
            'Exception message should indicate unsupported object type. Actual: ' +
            exceptionMessage
        );
    }

    @isTest
    static void testGetCarriersWithFiles_ExcludesInputsWithoutCarrier() {
        // This test verifies that inputs without carriers are excluded
        // NOTE: With the new merged behavior, Carrier Gamma now appears because
        // it's linked to the Finance_Consult__c (input6) which is linked to the Contact
        Contact insuredPerson = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'Doe'
            LIMIT 1
        ];

        Test.startTest();
        List<ThirdPartyReceivedPoliciesController.CarrierWrapper> result = ThirdPartyReceivedPoliciesController.getCarriersWithFiles(
            insuredPerson.Id
        );
        Test.stopTest();

        // Verify that an input without a carrier (input3) is excluded
        // Result should have Alpha, Beta, and Gamma (from merged data)
        System.assertEquals(3, result.size(), 'Should have 3 carriers');

        // Verify none of the carriers have 0 files (which would indicate the no-carrier input was included)
        for (
            ThirdPartyReceivedPoliciesController.CarrierWrapper wrapper : result
        ) {
            System.assert(
                wrapper.files.size() > 0,
                'All carriers should have at least 1 file'
            );
        }
    }

    @isTest
    static void testGetCarriersWithFiles_ExcludesOutboundInputs() {
        // input4 is Outbound and should be excluded
        Contact insuredPerson = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'Doe'
            LIMIT 1
        ];

        Test.startTest();
        List<ThirdPartyReceivedPoliciesController.CarrierWrapper> result = ThirdPartyReceivedPoliciesController.getCarriersWithFiles(
            insuredPerson.Id
        );
        Test.stopTest();

        // Should only have 3 carriers (Alpha, Beta, Gamma), not more
        System.assertEquals(
            3,
            result.size(),
            'Should return exactly 3 carriers'
        );
    }

    @isTest
    static void testGetCarriersWithFiles_ExcludesInputsWithoutFiles() {
        // Create a new input without files
        Contact insuredPerson = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'Doe'
            LIMIT 1
        ];

        Id inputInsuranceRtId = Schema.SObjectType.Input_From_External_System__c.getRecordTypeInfosByDeveloperName()
            .get('Insurance_Companies')
            .getRecordTypeId();

        Account newCarrier = new Account(Name = 'Carrier Delta');
        insert newCarrier;

        Input_From_External_System__c inputNoFiles = new Input_From_External_System__c(
            Name = 'Input No Files',
            RecordTypeId = inputInsuranceRtId,
            Insured_Person__c = insuredPerson.Id,
            Carrier__c = newCarrier.Id,
            Direction__c = 'Inbound'
        );
        insert inputNoFiles;

        Test.startTest();
        List<ThirdPartyReceivedPoliciesController.CarrierWrapper> result = ThirdPartyReceivedPoliciesController.getCarriersWithFiles(
            insuredPerson.Id
        );
        Test.stopTest();

        // Verify that new carrier without files is not in results
        Boolean foundCarrierDelta = false;
        for (
            ThirdPartyReceivedPoliciesController.CarrierWrapper wrapper : result
        ) {
            if (wrapper.carrierName == 'Carrier Delta') {
                foundCarrierDelta = true;
            }
        }
        System.assertEquals(
            false,
            foundCarrierDelta,
            'Carrier Delta without files should not be in results'
        );
    }

    @isTest
    static void testCarrierWrapper_CompareTo() {
        // Test the Comparable implementation
        ThirdPartyReceivedPoliciesController.CarrierWrapper wrapper1 = new ThirdPartyReceivedPoliciesController.CarrierWrapper();
        wrapper1.carrierName = 'Alpha';

        ThirdPartyReceivedPoliciesController.CarrierWrapper wrapper2 = new ThirdPartyReceivedPoliciesController.CarrierWrapper();
        wrapper2.carrierName = 'Beta';

        ThirdPartyReceivedPoliciesController.CarrierWrapper wrapper3 = new ThirdPartyReceivedPoliciesController.CarrierWrapper();
        wrapper3.carrierName = 'Alpha';

        Test.startTest();
        // Alpha < Beta
        System.assertEquals(
            -1,
            wrapper1.compareTo(wrapper2),
            'Alpha should be less than Beta'
        );
        // Beta > Alpha
        System.assertEquals(
            1,
            wrapper2.compareTo(wrapper1),
            'Beta should be greater than Alpha'
        );
        // Alpha == Alpha
        System.assertEquals(
            0,
            wrapper1.compareTo(wrapper3),
            'Alpha should equal Alpha'
        );
        Test.stopTest();
    }

    @isTest
    static void testGetCarriersWithFiles_BulkData() {
        // Test with multiple inputs for the same carrier
        Contact insuredPerson = [
            SELECT Id
            FROM Contact
            WHERE LastName = 'Doe'
            LIMIT 1
        ];

        Account carrier1 = [
            SELECT Id
            FROM Account
            WHERE Name = 'Carrier Alpha'
            LIMIT 1
        ];

        Id inputInsuranceRtId = Schema.SObjectType.Input_From_External_System__c.getRecordTypeInfosByDeveloperName()
            .get('Insurance_Companies')
            .getRecordTypeId();

        // Create additional inputs for the same carrier
        List<Input_From_External_System__c> additionalInputs = new List<Input_From_External_System__c>();
        for (Integer i = 0; i < 5; i++) {
            additionalInputs.add(
                new Input_From_External_System__c(
                    Name = 'Bulk Input ' + i,
                    RecordTypeId = inputInsuranceRtId,
                    Insured_Person__c = insuredPerson.Id,
                    Carrier__c = carrier1.Id,
                    Direction__c = 'Inbound'
                )
            );
        }
        insert additionalInputs;

        // Add files to these inputs
        List<ContentVersion> bulkVersions = new List<ContentVersion>();
        for (Integer i = 0; i < 5; i++) {
            bulkVersions.add(
                new ContentVersion(
                    Title = 'Bulk Document ' + i,
                    PathOnClient = 'bulk' + i + '.pdf',
                    VersionData = Blob.valueOf('Bulk content ' + i),
                    IsMajorVersion = true
                )
            );
        }
        insert bulkVersions;

        List<ContentVersion> insertedBulkVersions = [
            SELECT Id, ContentDocumentId
            FROM ContentVersion
            WHERE Id IN :bulkVersions
        ];

        List<ContentDocumentLink> bulkLinks = new List<ContentDocumentLink>();
        for (Integer i = 0; i < 5; i++) {
            bulkLinks.add(
                new ContentDocumentLink(
                    LinkedEntityId = additionalInputs[i].Id,
                    ContentDocumentId = insertedBulkVersions[i]
                        .ContentDocumentId,
                    ShareType = 'V',
                    Visibility = 'AllUsers'
                )
            );
        }
        insert bulkLinks;

        Test.startTest();
        List<ThirdPartyReceivedPoliciesController.CarrierWrapper> result = ThirdPartyReceivedPoliciesController.getCarriersWithFiles(
            insuredPerson.Id
        );
        Test.stopTest();

        // Find Carrier Alpha in results
        ThirdPartyReceivedPoliciesController.CarrierWrapper carrierAlpha;
        for (
            ThirdPartyReceivedPoliciesController.CarrierWrapper wrapper : result
        ) {
            if (wrapper.carrierName == 'Carrier Alpha') {
                carrierAlpha = wrapper;
                break;
            }
        }

        System.assertNotEquals(
            null,
            carrierAlpha,
            'Carrier Alpha should be in results'
        );
        // Should have 2 original files from Contact + 1 from linked FC + 5 new files = 8 total
        System.assertEquals(
            8,
            carrierAlpha.files.size(),
            'Carrier Alpha should have 8 files total (2 Contact + 1 FC + 5 new)'
        );
    }
}