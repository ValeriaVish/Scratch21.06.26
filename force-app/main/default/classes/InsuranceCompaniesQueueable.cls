public with sharing class InsuranceCompaniesQueueable implements Queueable, Database.AllowsCallouts {
    private static final String CONTACT_EMAIL_PREFIX = 'c';
    private static final String FINANCE_CONSULT_EMAIL_PREFIX = 'fc';
    private static final String EMAIL_DOMAIN = 'productivedev.co';
    private static final String CONTACT_ID_PREFIX = '003';

    // Business decision (2026-06-08): the Order Third Party feature no longer
    // validates or uses real agent numbers. A static placeholder is sent in the
    // carrier email body. Agent_Number__c stays in use by other features
    // (Offers, Life Policy, Update_Sell_Agent flow) — do not remove the object/field.
    private static final String STATIC_AGENT_NUMBER = '11111111';

    Id recordId;
    String licenseDocumentId;
    NotificationPublisher pub = new NotificationPublisher('Productive_B2B');
    EasyDoc ed;
    CpanelEmailService cp;

    @TestVisible
    static String testSenderEmailOverride;

    @TestVisible
    static Integer testForwarderStatusOverride;

    public InsuranceCompaniesQueueable(Id recordId, String licenseDocumentId) {
        this.recordId = recordId;
        this.licenseDocumentId = licenseDocumentId;
        this.ed = new EasyDoc();
        this.cp = new CpanelEmailService();
    }

    private Boolean isContactRecord(Id recordId) {
        return String.valueOf(recordId).startsWith(CONTACT_ID_PREFIX);
    }

    private String getEmailPrefix(Boolean isContact) {
        return isContact ? CONTACT_EMAIL_PREFIX : FINANCE_CONSULT_EMAIL_PREFIX;
    }

    @suppresswarnings('pmd.CognitiveComplexity')
    public void execute(QueueableContext context) {
        Load_Identifier__c log = new Load_Identifier__c();
        try {
            Id userId = UserInfo.getUserId();

            Id logRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            Id agencyRecordTypeId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Agency')
                .getRecordTypeId();

            log.RecordTypeId = logRecordTypeId;
            log.Load_Status__c = 'Processing';
            log.Mode__c = 'Automatic';

            // Validate recordId FIRST - before any operations that might throw exceptions
            if (recordId == null || String.isBlank(recordId)) {
                log.Load_Status__c = 'Failed';
                log.Status__c =
                    'שגיאה בשליחת העתקי מוצר ! מזהה לקוח לא קיים - ' + recordId;

                Database.insert(log);
                pub.publishNotification(
                    'שגיאה בשליחת העתקי מוצר ! מזהה לקוח לא קיים - ' + recordId,
                    log.Id,
                    null,
                    userId
                );
                return;
            }

            if (
                licenseDocumentId == null || String.isBlank(licenseDocumentId)
            ) {
                log.Load_Status__c = 'Failed';
                log.Status__c =
                    'שגיאה בשליחת העתקי מוצר ! מזהה קובץ רישיון לא קיים - ' +
                    licenseDocumentId;
                Database.insert(log);
                pub.publishNotification(
                    'שגיאה בשליחת העתקי מוצר ! מזהה קובץ רישיון לא קיים - ' +
                    licenseDocumentId,
                    log.Id,
                    null,
                    userId
                );
                return;
            }

            // Now safe to call isContactRecord after validation
            Boolean isContact = isContactRecord(this.recordId);
            String profileId;
            String clientcPanelEmail;
            Integer cpanelStatus;
            Contact contact;
            Finance_Consult__c finance;
            List<Family_Member__c> familyMembers = new List<Family_Member__c>();
            Map<String, String> clientData = new Map<String, String>();

            List<User> users = [
                SELECT Id, Agency_Vat_Number__c, CompanyName
                FROM User
                WHERE Id = :userId
                WITH SYSTEM_MODE
            ];

            if (users.isEmpty()) {
                log.Load_Status__c = 'Failed';
                log.Status__c =
                    'שגיאה בשליחת העתקי מוצר ! משתמש לא קיים - ' +
                    UserInfo.getUserId();
                Database.insert(log);
                pub.publishNotification(
                    'שגיאה בשליחת העתקי מוצר ! משתמש לא קיים - ' + userId,
                    log.Id,
                    null,
                    userId
                );
                return;
            }

            User user = users[0];

            List<Account> agencies = [
                SELECT Id, Name, Mobile_Phone__c, Phone, Vat_Number__c
                FROM Account
                WHERE
                    RecordTypeId = :agencyRecordTypeId
                    AND (Vat_Number__c = :user.Agency_Vat_Number__c
                    OR Name = :user.CompanyName)
            ];

            if (agencies.isEmpty()) {
                log.Load_Status__c = 'Failed';
                log.Status__c =
                    'שגיאה בשליחת העתקי מוצר ! לא נמצאה סוכנות עם מספר רישון תואם למשתמש - ' +
                    user.Agency_Vat_Number__c;
                Database.insert(log);

                pub.publishNotification(
                    'שגיאה בשליחת העתקי מוצר ! לא נמצאה סוכנות עם מספר רישון תואם למשתמש - ' +
                    user.Agency_Vat_Number__c,
                    log.Id,
                    null,
                    userId
                );
                return;
            }

            Account agency = agencies[0];

            if (isContact) {
                List<Contact> contacts = [
                    SELECT
                        Id,
                        Name,
                        National_ID__c,
                        Email,
                        Agent__c,
                        Sell_Rep__c
                    FROM Contact
                    WHERE Id = :recordId
                    LIMIT 1
                ];

                if (contacts.isEmpty()) {
                    log.Load_Status__c = 'Failed';
                    log.Status__c =
                        'שגיאה בשליחת העתקי מוצר ! איש קשר לא נמצא - ' +
                        recordId;
                    Database.insert(log);
                    pub.publishNotification(
                        'שגיאה בשליחת העתקי מוצר ! איש קשר לא נמצא - ' +
                        recordId,
                        log.Id,
                        null,
                        userId
                    );
                    return;
                }

                contact = contacts[0];
                clientData.put('Id', contact.Id);
                clientData.put('Name', contact.Name);
                clientData.put(
                    'ProFin__National_ID__c',
                    contact.National_ID__c
                );
                clientData.put('Email', contact.Email);
                clientData.put('Agent__c', contact.Agent__c);
                clientData.put('Sell_Rep__c', userId);

                familyMembers = [
                    SELECT ID, Name, National_ID__c
                    FROM Family_Member__c
                    WHERE Client_Family_Member__c = :contact.Id
                ];

                String emailUsername =
                    getEmailPrefix(isContact) + contact.National_ID__c;
                cpanelStatus = this.cp.createEmail(
                    emailUsername,
                    contact.National_ID__c
                );
                if (cpanelStatus > 201) {
                    log.Load_Status__c = 'Failed';
                    log.Status__c =
                        'שגיאה בשליחת העתקי מוצר ! יצירת מייל ללקוח נכשלה - ' +
                        cpanelStatus;
                    Database.insert(log);
                    pub.publishNotification(
                        'שגיאה בשליחת העתקי מוצר ! יצירת מייל ללקוח נכשלה - ' +
                        cpanelStatus,
                        log.Id,
                        null,
                        userId
                    );
                    return;
                }

                clientcPanelEmail = emailUsername + '@' + EMAIL_DOMAIN;
                contact.cPanel_Email__c = clientcPanelEmail;
                clientData.put('clientcPanelEmail', clientcPanelEmail);
                clientData.put(
                    'clientcPanelEmailPassword',
                    'Productive' + contact.National_ID__c
                );
            } else {
                List<Finance_Consult__c> finances = [
                    SELECT
                        Id,
                        Name,
                        First_Name__c,
                        Last_Name__c,
                        National_ID_VAT_Number__c,
                        Email__c,
                        Agent__c,
                        Sell_Rep__c
                    FROM Finance_Consult__c
                    WHERE Id = :recordId
                    LIMIT 1
                ];

                if (finances.isEmpty()) {
                    log.Load_Status__c = 'Failed';
                    log.Status__c =
                        'שגיאה בשליחת העתקי מוצר ! ייעוץ פיננסי לא נמצא - ' +
                        recordId;
                    Database.insert(log);
                    pub.publishNotification(
                        'שגיאה בשליחת העתקי מוצר ! ייעוץ פיננסי לא נמצא - ' +
                        recordId,
                        log.Id,
                        null,
                        userId
                    );
                    return;
                }

                finance = finances[0];
                clientData.put('Id', finance.Id);
                clientData.put('Name', finance.Name);
                clientData.put(
                    'ProFin__National_ID_VAT_Number__c',
                    finance.National_ID_VAT_Number__c
                );
                clientData.put('Email__c', finance.Email__c);
                clientData.put('Agent__c', finance.Agent__c);
                clientData.put('Sell_Rep__c', userId);

                familyMembers = [
                    SELECT ID, Name, National_ID__c
                    FROM Family_Member__c
                    WHERE Lead__c = :finance.Id
                ];

                String emailUsername =
                    getEmailPrefix(isContact) +
                    finance.National_ID_VAT_Number__c;
                clientcPanelEmail = emailUsername + '@' + EMAIL_DOMAIN;
                cpanelStatus = this.cp.createEmail(
                    emailUsername,
                    finance.National_ID_VAT_Number__c
                );

                if (cpanelStatus > 201) {
                    log.Load_Status__c = 'Failed';
                    log.Status__c =
                        'שגיאה בשליחת העתקי מוצר ! יצירת מייל ללקוח נכשלה - ' +
                        cpanelStatus;
                    Database.insert(log);
                    pub.publishNotification(
                        'שגיאה בשליחת העתקי מוצר ! יצירת מייל ללקוח נכשלה - ' +
                        cpanelStatus,
                        log.Id,
                        null,
                        userId
                    );
                    return;
                }

                finance.cPanel_Email__c = clientcPanelEmail;
                clientData.put('clientcPanelEmail', clientcPanelEmail);
                clientData.put(
                    'clientcPanelEmailPassword',
                    'Productive' + finance.National_ID_VAT_Number__c
                );
            }

            if (isContact) {
                log.Insured_Person__c = clientData.get('Id');
            } else {
                log.Potential__c = clientData.get('Id');
            }

            log.Agent__c = clientData.get('Agent__c');

            Map<Id, CarrierPoliciesWrapper> policiesByCarrier = setCarriresData(
                user,
                agency,
                clientData,
                isContact,
                log,
                familyMembers
            );

            profileId = setProfile(
                clientData.get('Email'),
                clientData.get('Name')
            );

            if (profileId == null) {
                log.Load_Status__c = 'Failed';
                log.Status__c =
                    ' שגיאה בשליחת מסמכים לחברות ביטוח - יצירת פרופיל במערכת מסמכים נכשלה' +
                    profileId;
                Database.insert(log);

                pub.publishNotification(
                    ' שגיאה בשליחת מסמכים לחברות ביטוח - יצירת פרופיל במערכת מסמכים נכשלה',
                    log.Id,
                    null,
                    UserInfo.getUserId()
                );
                return;
            }

            clientData.put('profileId', profileId);

            String senderEmail;

            if (Test.isRunningTest() && testSenderEmailOverride != null) {
                senderEmail = testSenderEmailOverride;
            } else {
                senderEmail = EmailServiceUtils.getEmailServiceAddress('input');
            }

            if (String.isEmpty(senderEmail)) {
                log.Load_Status__c = 'Failed';
                log.Status__c =
                    'שגיאה בשליחת העתקי מוצר ! כתובת שירות המייל במערכת לא נמצא - ' +
                    senderEmail;
                Database.insert(log);

                pub.publishNotification(
                    'שגיאה בשליחת העתקי מוצר ! כתובת שירות המייל במערכת לא נמצא - ' +
                    senderEmail,
                    log.Id,
                    null,
                    UserInfo.getUserId()
                );
                return;
            }

            Integer forwarderStatus;
            if (Test.isRunningTest() && testForwarderStatusOverride != null) {
                forwarderStatus = testForwarderStatusOverride;
            } else {
                forwarderStatus = this.cp.attachForwarderEmail(
                    clientcPanelEmail,
                    senderEmail
                );
            }

            if (forwarderStatus > 201) {
                log.Load_Status__c = 'Failed';
                log.Status__c =
                    'שגיאה בשליחת העתקי מוצר ! חיבור מייל הלקוח למייל המערכת נכשלה - ' +
                    forwarderStatus;
                Database.insert(log);

                pub.publishNotification(
                    'שגיאה בשליחת העתקי מוצר ! חיבור מייל הלקוח למייל המערכת נכשלה - ' +
                    forwarderStatus,
                    UserInfo.getUserId(),
                    null,
                    UserInfo.getUserId()
                );
                return;
            }

            Map<String, String> formContentsByCarrier = new Map<String, String>();
            System.debug('policiesByCarrierSize: ' + policiesByCarrier);
            for (Id carrierId : policiesByCarrier.keySet()) {
                //String policiesNumbers = '';
                List<String> policiesNumbers = new List<String>();
                CarrierPoliciesWrapper carrierWrapper = policiesByCarrier.get(
                    carrierId
                );
                Account carrier = carrierWrapper.carrier;

                for (SObject record : carrierWrapper.policies) {
                    if (record instanceof Life_Policy__c) {
                        Life_Policy__c policy = (Life_Policy__c) record;
                        //policiesNumbers += policy.Policy_Number__c + ',';
                        policiesNumbers.add(policy.Policy_Number__c);
                    } else if (record instanceof Elementary_Policy__c) {
                        Elementary_Policy__c policy = (Elementary_Policy__c) record;
                        policiesNumbers.add(policy.Policy_Number__c);
                        //policiesNumbers += policy.Policy_Number__c + ',';
                    }
                }

                String docContent = getSignedPowerOfAttorneyPdf(
                    recordId,
                    carrier.Name,
                    familyMembers,
                    policiesNumbers,
                    isContact
                );
                System.Debug(
                    'here!!!!!! docContent:' +
                        docContent +
                        'carrierId' +
                        carrier.Id
                );
                formContentsByCarrier.put(carrier.Id, docContent);
            }
            System.Debug(
                'size of formsrByCarrier:' + formContentsByCarrier.size()
            );
            if (contact != null) {
                Database.update(contact);
            }

            if (finance != null) {
                Database.update(finance);
            }

            Database.insert(log);

            List<ContentVersion> licenseDocumentContentVersions = [
                SELECT Id, title, FileExtension, VersionData, ContentDocumentId
                FROM contentversion
                WHERE ContentDocumentId = :licenseDocumentId
            ];

            if (licenseDocumentContentVersions.isEmpty()) {
                log.Load_Status__c = 'Failed';
                log.Status__c =
                    'שגיאה בשליחת העתקי מוצר! קובץ רישיון לא נמצא במערכת - ' +
                    licenseDocumentId;
                Database.update(log);

                pub.publishNotification(
                    'שגיאה בשליחת העתקי מוצר! קובץ רישיון לא נמצא במערכת - ' +
                    licenseDocumentId,
                    UserInfo.getUserId(),
                    null,
                    UserInfo.getUserId()
                );
                return;
            }

            ContentVersion licenseDocumentContentVersion = licenseDocumentContentVersions[0];
            ContentDocumentLink licenseDocumentExistingLink;
            String licenseDocumentpublicUrl;

            List<ContentDocumentLink> licenseDocumentExistingLinks = [
                SELECT Id, ContentDocumentId, LinkedEntityId
                FROM ContentDocumentLink
                WHERE
                    ContentDocumentId = :licenseDocumentContentVersion.ContentDocumentId
                LIMIT 1
            ];

            if (!licenseDocumentExistingLinks.isEmpty()) {
                // Use existing public link
                licenseDocumentExistingLink = licenseDocumentExistingLinks[0];
            } else {
                try {
                    // Create a new public link
                    ContentDocumentLink cdl = new ContentDocumentLink(
                        ContentDocumentId = licenseDocumentContentVersion.ContentDocumentId,
                        LinkedEntityId = user.Id
                    );

                    if (!Test.isRunningTest()) {
                        insert as user cdl;
                    } else {
                        insert cdl;
                    }
                } catch (Exception e) {
                    licenseDocumentpublicUrl = null;
                }
            }

            ContentDocumentLink licenseDocumentnewLink = new ContentDocumentLink(
                ContentDocumentId = licenseDocumentContentVersion.ContentDocumentId,
                LinkedEntityId = user.Id,
                ShareType = 'I' // Internal sharing (adjust as needed)
            );

            // Generate public link
            ContentDistribution licenseDocumentCd = new ContentDistribution();
            licenseDocumentCd.Name = licenseDocumentContentVersion.Title;
            licenseDocumentCd.ContentVersionId = licenseDocumentContentVersion.Id;

            if (!Test.isRunningTest()) {
                insert as user licenseDocumentCd;
            } else {
                insert licenseDocumentCd;
            }

            // Query the ContentDistribution record again
            ContentDistribution licenseCd;

            List<ContentDistribution> licenseDocumentCds = [
                SELECT Id, ContentDownloadUrl
                FROM ContentDistribution
                WHERE Id = :licenseDocumentCd.Id
                LIMIT 1
            ];

            if (licenseDocumentCds.isEmpty()) {
                log.Load_Status__c = 'Failed';
                log.Status__c =
                    'שגיאה בשליחת העתקי מוצר ! יצירת לינק ציבורי לקובץ רישיון נכשל - ' +
                    licenseDocumentCds;
                Database.update(log);

                pub.publishNotification(
                    'שגיאה בשליחת העתקי מוצר ! יצירת לינק ציבורי לקובץ רישיון נכשל - ' +
                    licenseDocumentCds,
                    log.Id,
                    null,
                    UserInfo.getUserId()
                );
                return;
            }

            licenseCd = licenseDocumentCds[0];

            licenseDocumentpublicUrl = licenseCd.ContentDownloadUrl;

            // Double-check if URL is still empty
            if (String.isEmpty(licenseDocumentpublicUrl)) {
                log.Load_Status__c = 'Failed';
                log.Status__c =
                    'שגיאה בשליחת העתקי מוצר ! יצירת לינק ציבורי לקובץ רישיון נכשל - ' +
                    licenseDocumentpublicUrl;
                Database.update(log);

                pub.publishNotification(
                    'שגיאה בשליחת העתקי מוצר ! יצירת לינק ציבורי לקובץ רישיון נכשל - ' +
                    licenseDocumentpublicUrl,
                    log.Id,
                    null,
                    UserInfo.getUserId()
                );
                return;
            }

            List<String> cdIds = new List<String>();
            List<ContentDocumentLink> powerOfAttorneyDocumentLinks;
            for (String carrierId : formContentsByCarrier.keySet()) {
                system.debug('carrierId:' + carrierId);
                system.debug('content:' + formContentsByCarrier.get(carrierId));
            }

            for (String carrierId : formContentsByCarrier.keySet()) {
                String content = formContentsByCarrier.get(carrierId);
                String filename = carrierId + '.pdf';
                Id cdId = uploadDocument(filename, 'pdf', content, log.Id);
                // Skip carriers whose signed POA PDF could not be built/uploaded
                // (e.g. POA marked Signed with no attached document). Adding a null
                // Id here would let the all-null list slip past the isEmpty() guard
                // below and then throw the cryptic ContentDocumentLink "Implementation
                // restriction" on the IN-bind query at the powerOfAttorney link lookup.
                if (cdId != null) {
                    cdIds.add(cdId);
                }
            }

            if (cdIds.isEmpty()) {
                log.Load_Status__c = 'Failed';
                log.Status__c = 'שגיאה בשליחת העתקי מוצר ! לא נמצא מסמך ייפוי כוח חתום (נספח ב\') לאף חברת ביטוח. יש להחתים את ייפוי הכוח דיגיטלית או להעלות עותק חתום לפני הזמנת העתקי מוצר.';
                Database.update(log);

                pub.publishNotification(
                    'שגיאה בשליחת העתקי מוצר ! לא נמצא מסמך ייפוי כוח חתום (נספח ב\') לאף חברת ביטוח. יש להחתים את ייפוי הכוח דיגיטלית או להעלות עותק חתום לפני הזמנת העתקי מוצר.',
                    log.Id,
                    null,
                    UserInfo.getUserId()
                );
                return;
            }

            List<ContentVersion> powerOfAttorneyDocumentContentVersions = [
                SELECT Id, title, FileExtension, VersionData, ContentDocumentId
                FROM contentversion
                WHERE ContentDocumentId IN :cdIds
            ];

            List<ContentDocumentLink> powerOfAttorneyDocumentExistingLinks = [
                SELECT Id, ContentDocumentId, LinkedEntityId
                FROM ContentDocumentLink
                WHERE ContentDocumentId IN :cdIds
            ];

            if (powerOfAttorneyDocumentExistingLinks.isEmpty()) {
                for (
                    ContentVersion poaCv : powerOfAttorneyDocumentContentVersions
                ) {
                    // Create a new public link
                    ContentDocumentLink cdl = new ContentDocumentLink(
                        ContentDocumentId = poaCv.ContentDocumentId,
                        LinkedEntityId = user.Id,
                        ShareType = 'I'
                    );
                    powerOfAttorneyDocumentLinks.add(cdl);
                }
                if (!Test.isRunningTest()) {
                    insert as user powerOfAttorneyDocumentLinks;
                } else {
                    insert powerOfAttorneyDocumentLinks;
                }
            } else {
                powerOfAttorneyDocumentLinks = powerOfAttorneyDocumentExistingLinks;
            }

            if (powerOfAttorneyDocumentLinks.isEmpty()) {
                log.Load_Status__c = 'Failed';
                log.Status__c =
                    'שגיאה בשליחת העתקי מוצר ! יצירת לינקים לקבמי ייפוי כוח נכשלה  - ' +
                    powerOfAttorneyDocumentLinks;
                Database.update(log);

                pub.publishNotification(
                    'שגיאה בשליחת העתקי מוצר ! יצירת לינקים לקבמי ייפוי כוח נכשלה  - ' +
                    powerOfAttorneyDocumentLinks,
                    log.Id,
                    null,
                    UserInfo.getUserId()
                );
                return;
            }

            List<String> cdsInsertedIds = new List<String>();

            List<ContentDistribution> cdsToInsert = new List<ContentDistribution>();

            for (ContentVersion cv : powerOfAttorneyDocumentContentVersions) {
                ContentDistribution cds = new ContentDistribution();
                cds.Name = cv.Title;
                cds.ContentVersionId = cv.Id;
                cdsToInsert.add(cds);
            }

            if (!Test.isRunningTest()) {
                insert as user cdsToInsert;
            } else {
                insert cdsToInsert;
            }

            if (cdsToInsert.isEmpty()) {
                log.Load_Status__c = 'Failed';
                log.Status__c =
                    'שגיאה בשליחת העתקי מוצר ! יצירה/פתיחה של הקבצים נכשלה - ' +
                    cdsToInsert;
                Database.update(log);

                pub.publishNotification(
                    'שגיאה בשליחת העתקי מוצר ! יצירה/פתיחה של הקבצים נכשלה - ' +
                    cdsToInsert,
                    log.Id,
                    null,
                    UserInfo.getUserId()
                );
                return;
            }

            for (ContentDistribution cdsInserted : cdsToInsert) {
                cdsInsertedIds.add(cdsInserted.Id);
            }

            List<ContentDistribution> cdis = [
                SELECT Name, Id, ContentDownloadUrl
                FROM ContentDistribution
                WHERE Id IN :cdsInsertedIds
            ];

            if (cdis.isEmpty()) {
                log.Load_Status__c = 'Failed';
                log.Status__c =
                    'שגיאה בשליחת העתקי מוצר ! הקבצים לא נמשכו לאחר היצירה שלהן - ' +
                    cdis;
                Database.update(log);

                pub.publishNotification(
                    'שגיאה בשליחת העתקי מוצר ! הקבצים לא נמשכו לאחר היצירה שלהן - ' +
                    cdis,
                    log.Id,
                    null,
                    UserInfo.getUserId()
                );
                return;
            }

            // Generate Public Links
            Map<String, String> attachmentsByCarrier = new Map<String, String>();

            // Store Public Links in Map
            for (ContentDistribution dist : cdis) {
                System.debug('ContentDistribution: ' + dist);
                attachmentsByCarrier.put(dist.Name, dist.ContentDownloadUrl);
            }

            Boolean emailsSent = sendEmailToInsuranceCompanies(
                user,
                agency,
                clientData,
                policiesByCarrier,
                attachmentsByCarrier,
                licenseDocumentpublicUrl,
                log,
                isContact
            );

            if (emailsSent) {
                log.Load_Status__c = 'Waiting For Data';
                Database.update(log);
            }
        } catch (Exception e) {
            String errorMsg =
                'שגיאה בשליחת העתקי מוצר - ' +
                e.getMessage() +
                ' ' +
                e.getStackTraceString();

            if (log.Id != null) {
                log.Load_Status__c = 'Failed';
                log.Status__c = errorMsg;
                Database.update(log);
            }

            pub.publishNotification(
                errorMsg,
                log.Id != null ? log.Id : recordId,
                null,
                UserInfo.getUserId()
            );
            return;
        }
    }

    private String setProfile(String email, String name) {
        String easydocProfileId;

        email = String.isNotBlank(email) ? email : 'default@test.com';

        easydocProfileId = ed.searchProfile(email);
        System.Debug('found profile: ' + easydocProfileId);
        if (easydocProfileId == null) {
            easydocProfileId = ed.createProfile(email, name, '', '');
        }

        return easydocProfileId;
    }

    private Boolean sendEmailToInsuranceCompanies(
        User user,
        Account agency,
        Map<String, String> clientData,
        Map<Id, CarrierPoliciesWrapper> policiesByCarrier,
        Map<String, String> attachmentsByCarriers,
        String licenseDocumentpublicUrl,
        Load_Identifier__c log,
        Boolean isContact
    ) {
        try {
            Id inputPoliciesRecordTypeId = Schema.SObjectType.Input_From_External_System__c.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            String clientNationalId = isContact
                ? clientData.get('ProFin__National_ID__c')
                : clientData.get('ProFin__National_ID_VAT_Number__c');

            EmailTemplate emailTemplate = EmailTemplateLookup.getByDeveloperName(
                'InsuranceCompaniesTemplate'
            );

            if (emailTemplate == null) {
                log.Load_Status__c = 'Failed';
                log.Status__c = 'שגיאה בשליחת העתקי מוצר ! תבנית האימייל לחברות הביטוח לא נמצאה במערכת';
                Database.update(log);
                pub.publishNotification(
                    'שגיאה בשליחת העתקי מוצר ! תבנית האימייל לחברות הביטוח לא נמצאה במערכת',
                    log.Id,
                    null,
                    UserInfo.getUserId()
                );
                return false;
            }

            List<Task> emailTasks = new List<Task>();
            List<Task> inputsTasks = new List<Task>();

            List<String> failedEmails = new List<String>(); // Track failed emails
            List<Input_From_External_System__c> inputList = new List<Input_From_External_System__c>();

            Map<String, Task> taskForInput = new Map<String, Task>();

            List<String> carrierEmails = new List<String>();
            List<String> subjects = new List<String>();
            List<String> emailBodies = new List<String>();
            Map<String, List<String>> attachmentsList = new Map<String, List<String>>();

            for (Id carrierId : policiesByCarrier.keySet()) {
                Task emailTask = new Task();
                Input_From_External_System__c input = new Input_From_External_System__c();
                input.RecordTypeId = inputPoliciesRecordTypeId;
                input.Direction__c = 'Outbound';

                CarrierPoliciesWrapper carrierWrapper = policiesByCarrier.get(
                    carrierId
                );

                Account carrier = carrierWrapper.carrier;

                input.Carrier__c = carrier.Id;
                List<SObject> policies = carrierWrapper.policies;

                String carrierEmail = carrier.Carrier_Email__c;
                String carrierName = carrier.Name;
                String key = carrierId + '.pdf';

                String poaLink = attachmentsByCarriers.get(key);

                input.Carrier_Email__c = carrierEmail;

                if (isContact) {
                    input.Insured_Person__c = clientData.get('Id');
                } else {
                    input.Potential__c = clientData.get('Id');
                }
                input.Load_Identifier_Lookup__c = log.Id;

                if (poaLink == null) {
                    input.Failed__c = true;
                    inputList.add(input);
                    failedEmails.add(
                        carrierName + ' (Missing POA file or email)'
                    );
                    continue;
                }

                List<String> emailFileAttachmentsLinks = new List<String>();

                // ✅ Only add attachments for this specific carrier
                if (poaLink != null) {
                    emailFileAttachmentsLinks.add(poaLink);
                }

                // Add the license document public URL
                emailFileAttachmentsLinks.add(licenseDocumentpublicUrl);

                String emailSubject = emailTemplate.Subject
                    .replace('{!clientName}', clientData.get('Name'))
                    .replace('{!clientId}', clientNationalId);

                String policyNumbers = '';
                for (SObject policy : policies) {
                    System.debug('policy: ' + policy);
                    if (policy instanceof Life_Policy__c) {
                        Life_Policy__c p = (Life_Policy__c) policy;
                        policyNumbers += p.Policy_Number__c + ',';
                    } else if (policy instanceof Elementary_Policy__c) {
                        Elementary_Policy__c p = (Elementary_Policy__c) policy;
                        policyNumbers += p.Policy_Number__c + ',';
                    }
                }

                String emailBody = emailTemplate.Body
                    .replace(
                        '{!policiesNumbers}',
                        (policyNumbers != null) ? policyNumbers : ''
                    )
                    .replace('{!agencyVatNumber}', STATIC_AGENT_NUMBER)
                    .replace(
                        '{!agencyPhone}',
                        (agency.ProFin__Mobile_Phone__c != null)
                            ? agency.ProFin__Mobile_Phone__c
                            : agency.Phone
                    );

                carrierEmails.add(carrierEmail);
                subjects.add(emailSubject);
                emailBodies.add(emailBody);
                attachmentsList.put(carrierEmail, emailFileAttachmentsLinks);

                emailTask.TaskSubtype = 'Email';
                emailTask.Subject = emailSubject;
                emailTask.Description =
                    'Sender: ' +
                    clientData.get('clientcPanelEmail') +
                    '\n' +
                    'Receiver: ' +
                    carrierEmail +
                    '\n\n' +
                    emailBody;

                emailTask.Status = 'Completed';
                emailTask.Priority = 'Normal';
                emailTask.WhatId = log.Id; // Relate to the log record
                emailTask.OwnerId = user.Id; // Assign to the user

                emailTasks.add(emailTask);

                // Store carrier email for later task creation
                taskForInput.put(carrierEmail, emailTask);
                inputList.add(input);
            }

            System.Debug(
                'cient cPanel email: ' + clientData.get('clientcPanelEmail')
            );
            System.Debug(
                'client cPanel Email Password: ' +
                clientData.get('clientcPanelEmailPassword')
            );
            System.Debug('carrier emails: ' + carrierEmails);
            System.Debug('subjects: ' + subjects);
            System.Debug('email Bodies: ' + emailBodies);
            System.Debug('attachmentsList: ' + attachmentsList);

            System.enqueueJob(
                new SendEmailQueueable(
                    clientData.get('clientcPanelEmail'),
                    clientData.get('clientcPanelEmailPassword'),
                    carrierEmails,
                    subjects,
                    emailBodies,
                    attachmentsList
                )
            );

            if (!emailTasks.isEmpty()) {
                Database.insert(emailTasks);
            }

            if (!inputList.isEmpty()) {
                Database.insert(inputList);
            }

            for (Input_From_External_System__c inp : inputList) {
                Task originalTask = taskForInput.get(inp.Carrier_Email__c);
                // Create a new Task by cloning AFTER the first insert
                Task inputTask = originalTask.clone(false, true, false, true);
                inputTask.WhatId = inp.Id;
                inputsTasks.add(inputTask);
            }

            if (!inputsTasks.isEmpty()) {
                Database.insert(inputsTasks);
            }
            return true;
        } catch (EmailException ex) {
            String errorMsg =
                'שגיאה בשליחת העתקי מוצר ! שגיאה לא צפויה - ' +
                ex.getMessage() +
                ex.getStackTraceString();

            log.Load_Status__c = 'Failed';
            log.Status__c = errorMsg;
            Database.update(log);

            pub.publishNotification(
                errorMsg,
                log.Id,
                null,
                UserInfo.getUserId()
            );
            return false;
        }
    }

    private Id uploadDocument(
        String fileName,
        String fileType,
        String base64Content,
        Id parentId
    ) {
        if (String.isEmpty(base64Content)) {
            System.debug('Error: Base64 content is empty or null.');
            return null;
        }

        // Convert Base64 String back to Blob
        Blob fileBlob = EncodingUtil.base64Decode(base64Content);

        ContentVersion contentVersion = new ContentVersion();
        contentVersion.Title = fileName;
        contentVersion.PathOnClient = fileName;
        contentVersion.VersionData = fileBlob;
        contentVersion.FirstPublishLocationId = parentId; // Associates file with a record
        insert contentVersion;

        // Retrieve the associated ContentDocumentId
        List<ContentDocument> contentDocs = [
            SELECT Id
            FROM ContentDocument
            WHERE LatestPublishedVersionId = :contentVersion.Id
        ];

        if (contentDocs.isEmpty()) {
            return null;
        }
        ContentDocument contentDoc = contentDocs[0];
        return contentDoc.Id;
    }

    @suppresswarnings(
        'pmd.CognitiveComplexity, pmd.NcssMethodCount, pmd.ExcessiveParameterList'
    )
    private Map<Id, CarrierPoliciesWrapper> setCarriresData(
        User user,
        Account agency,
        Map<String, String> clientData,
        Boolean isContact,
        Load_Identifier__c log,
        List<Family_Member__c> familyMembers
    ) {
        NotificationPublisher pub = new NotificationPublisher('Productive_B2B');
        List<Life_Policy__c> lifePolicies;
        List<Elementary_Policy__c> elementaryPolicies;

        if (isContact) {
            lifePolicies = [
                SELECT Id, Policy_Number__c, Carrier__c
                FROM Life_Policy__c
                WHERE
                    Insured_Person__c = :clientData.get('Id')
                    AND Source__c = 'Har Habitoh'
            ];
            elementaryPolicies = [
                SELECT Id, Policy_Number__c, Insurance_Company__c
                FROM Elementary_Policy__c
                WHERE
                    Insured_Person__c = :clientData.get('Id')
                    AND Policy_Source__c = 'Har Habitoh'
            ];
        } else {
            lifePolicies = [
                SELECT Id, Policy_Number__c, Carrier__c
                FROM Life_Policy__c
                WHERE
                    Potential__c = :clientData.get('Id')
                    AND Source__c = 'Har Habitoh'
            ];
            elementaryPolicies = [
                SELECT Id, Policy_Number__c, Insurance_Company__c
                FROM Elementary_Policy__c
                WHERE
                    Lead__c = :clientData.get('Id')
                    AND Policy_Source__c = 'Har Habitoh'
            ];
        }

        Map<Id, CarrierPoliciesWrapper> policiesByCarrier = new Map<Id, CarrierPoliciesWrapper>();

        Set<Id> carrierIds = new Set<Id>();

        for (Life_Policy__c lp : lifePolicies) {
            carrierIds.add(lp.Carrier__c);
        }

        for (Elementary_Policy__c ep : elementaryPolicies) {
            carrierIds.add(ep.Insurance_Company__c);
        }

        Map<Id, Account> carrierMap = new Map<Id, Account>(
            [
                SELECT Id, Name, Carrier_Email__c
                FROM Account
                WHERE Id IN :carrierIds
            ]
        );

        for (Id carrierId : carrierMap.keySet()) {
            policiesByCarrier.put(
                carrierId,
                new CarrierPoliciesWrapper(carrierMap.get(carrierId))
            );
        }

        // Add Life Policies to the respective Carrier
        for (Life_Policy__c lp : lifePolicies) {
            if (policiesByCarrier.containsKey(lp.Carrier__c)) {
                policiesByCarrier.get(lp.Carrier__c).policies.add(lp);
            }
        }

        // Add Elementary Policies to the respective Carrier
        for (Elementary_Policy__c ep : elementaryPolicies) {
            if (policiesByCarrier.containsKey(ep.Insurance_Company__c)) {
                policiesByCarrier.get(ep.Insurance_Company__c).policies.add(ep);
            }
        }

        return policiesByCarrier;
    }

    public String getSignedPowerOfAttorneyPdf(
        String recordId,
        String carrierName,
        List<Family_Member__c> familyMembers,
        List<String> policyNumbers,
        boolean isContact
    ) {
        String alterdPDF;
        List<Request_Log__c> logs = new List<Request_Log__c>();
        List<CpanelEmailService.FamilyMember> familyMembersForApi = new List<CpanelEmailService.FamilyMember>();

        if (isContact) {
            logs = [
                SELECT Id, Power_Of_Attorney_Type__c, Signing_Document_Status__c
                FROM Request_Log__c
                WHERE
                    Insured_Person__c = :recordId
                    AND Power_Of_Attorney_Type__c = '2'
            ];
        } else {
            logs = [
                SELECT Id, Signing_Document_Status__c, Power_Of_Attorney_Type__c
                FROM Request_Log__c
                WHERE
                    Potential_Policy__c = :recordId
                    AND Power_Of_Attorney_Type__c = '2'
            ];
        }

        if (logs.isEmpty()) {
            return null;
        }

        Request_Log__c log = logs[0];

        List<ContentDocumentLink> cdls = [
            SELECT ContentDocumentId
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :log.Id
            LIMIT 1
        ];

        if (cdls.isEmpty()) {
            return null;
            //throw new AuraHandledException('No file linked to record: ' + recordId);
        }

        ContentDocumentLink cdl = cdls[0];

        List<ContentVersion> cvs = [
            SELECT VersionData
            FROM ContentVersion
            WHERE ContentDocumentId = :cdl.ContentDocumentId AND IsLatest = TRUE
            LIMIT 1
        ];

        if (cvs.isEmpty()) {
            return null;
            //throw new AuraHandledException('No file linked to record: ' + recordId);
        }

        ContentVersion cv = cvs[0];
        String fileBase64 = EncodingUtil.base64Encode(cv.VersionData);

        for (Family_Member__c fam : familyMembers) {
            familyMembersForApi.add(
                new CpanelEmailService.FamilyMember(
                    fam.Name,
                    fam.National_ID__c
                )
            );
        }

        alterdPDF = this.cp.sendSignPdfRequest(
            fileBase64,
            carrierName,
            policyNumbers,
            familyMembersForApi
        );

        return alterdPDF;
    }

    public class CarrierPoliciesWrapper {
        public Account carrier { get; set; }
        public List<SObject> policies { get; set; } // To store both Life_Policy__c & Elementary_Policy__c

        public CarrierPoliciesWrapper(Account carrier) {
            this.carrier = carrier;
            this.policies = new List<SObject>();
        }
    }

    public class CustomException extends Exception {
    }
}