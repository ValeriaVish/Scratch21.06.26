public with sharing class SendEmailController {
    // Updated 2026-04-16: Fixed attachment MIME types, comma-separated emails, global contact search

    // Test-only seam: when set true inside a test, sendEmail() takes the
    // "platform send failed" branch so the silent-failure handling is covered.
    // (The real platform send is skipped in tests, so this is the only way to
    // exercise that path.)
    @TestVisible
    private static Boolean simulateSendFailureForTest = false;

    @AuraEnabled
    public static EmailDefaults getEmailDefaults(Id recordId) {
        EmailDefaults defaults = new EmailDefaults();
        defaults.recordId = recordId;

        // Always get from addresses first - this should never fail
        defaults.fromAddresses = getAvailableFromAddresses();

        if (recordId == null) {
            return defaults;
        }

        String objectType = recordId.getSObjectType().getDescribe().getName();
        defaults.objectType = objectType;

        try {
            if (objectType == 'Contact') {
                Contact c = [
                    SELECT
                        Id,
                        Email,
                        Name,
                        FirstName,
                        LastName,
                        ProFin__National_ID__c,
                        Account.Name,
                        AccountId
                    FROM Contact
                    WHERE Id = :recordId
                    LIMIT 1
                ];
                defaults.toAddress = c.Email;
                defaults.recipientName = c.Name;
                defaults.relatedAccountName = c.Account?.Name;
                defaults.relatedAccountId = c.AccountId;
                defaults.relatedContactId = c.Id;
                defaults.defaultSubject = buildSubjectFromContact(
                    c.FirstName,
                    c.LastName,
                    c.ProFin__National_ID__c
                );
            } else if (objectType == 'Account') {
                Account a = [
                    SELECT Id, ProFin__Email__c, Name
                    FROM Account
                    WHERE Id = :recordId
                    LIMIT 1
                ];
                defaults.toAddress = a.ProFin__Email__c;
                defaults.recipientName = a.Name;
                defaults.relatedAccountId = a.Id;
            } else if (objectType == 'ProFin__Finance_Consult__c') {
                ProFin__Finance_Consult__c fc = [
                    SELECT
                        Id,
                        ProFin__Email__c,
                        Name,
                        ProFin__Client__r.Name,
                        ProFin__Client__c
                    FROM ProFin__Finance_Consult__c
                    WHERE Id = :recordId
                    LIMIT 1
                ];
                defaults.toAddress = fc.ProFin__Email__c;
                defaults.recipientName = fc.Name;
                defaults.relatedAccountName = fc.ProFin__Client__r?.Name;
                defaults.relatedAccountId = fc.ProFin__Client__c;
            } else if (objectType == 'ProFin__Policy_Operation__c') {
                ProFin__Policy_Operation__c po = [
                    SELECT
                        Id,
                        ProFin__Email__c,
                        Name,
                        ProFin__Client__r.Name,
                        ProFin__Client__c,
                        ProFin__Insured_person__c,
                        ProFin__Insured_person__r.Email,
                        ProFin__Insured_person__r.Name,
                        ProFin__Insured_person__r.FirstName,
                        ProFin__Insured_person__r.LastName,
                        ProFin__Insured_person__r.ProFin__National_ID__c
                    FROM ProFin__Policy_Operation__c
                    WHERE Id = :recordId
                    LIMIT 1
                ];
                defaults.toAddress = po.ProFin__Insured_person__r?.Email != null
                    ? po.ProFin__Insured_person__r.Email
                    : po.ProFin__Email__c;
                defaults.recipientName = po.Name;
                defaults.relatedAccountName = po.ProFin__Client__r?.Name;
                defaults.relatedAccountId = po.ProFin__Client__c;
                defaults.relatedContactId = po.ProFin__Insured_person__c;
                defaults.relatedContactName = po.ProFin__Insured_person__r
                    ?.Name;
                if (po.ProFin__Insured_person__c != null) {
                    defaults.defaultSubject = buildSubjectFromContact(
                        po.ProFin__Insured_person__r.FirstName,
                        po.ProFin__Insured_person__r.LastName,
                        po.ProFin__Insured_person__r.ProFin__National_ID__c
                    );
                }
            } else if (objectType == 'ProFin__Offer__c') {
                ProFin__Offer__c offer = [
                    SELECT Id, ProFin__Email__c, Name
                    FROM ProFin__Offer__c
                    WHERE Id = :recordId
                    LIMIT 1
                ];
                defaults.toAddress = offer.ProFin__Email__c;
                defaults.recipientName = offer.Name;
            } else if (objectType == 'ProFin__Claim__c') {
                ProFin__Claim__c claim = [
                    SELECT
                        Id,
                        ProFin__Contact_Email__c,
                        Name,
                        ProFin__Client__c,
                        ProFin__Client__r.Name,
                        ProFin__Insured_person__c,
                        ProFin__Insured_person__r.Name,
                        ProFin__Insured_person__r.Email,
                        ProFin__Insured_person__r.FirstName,
                        ProFin__Insured_person__r.LastName,
                        ProFin__Insured_person__r.ProFin__National_ID__c
                    FROM ProFin__Claim__c
                    WHERE Id = :recordId
                    LIMIT 1
                ];
                defaults.toAddress = claim.ProFin__Insured_person__r?.Email !=
                    null
                    ? claim.ProFin__Insured_person__r.Email
                    : claim.ProFin__Contact_Email__c;
                defaults.recipientName = claim.Name;
                defaults.relatedAccountId = claim.ProFin__Client__c;
                defaults.relatedAccountName = claim.ProFin__Client__r?.Name;
                defaults.relatedContactId = claim.ProFin__Insured_person__c;
                defaults.relatedContactName = claim.ProFin__Insured_person__r
                    ?.Name;
                if (claim.ProFin__Insured_person__c != null) {
                    defaults.defaultSubject = buildSubjectFromContact(
                        claim.ProFin__Insured_person__r.FirstName,
                        claim.ProFin__Insured_person__r.LastName,
                        claim.ProFin__Insured_person__r.ProFin__National_ID__c
                    );
                }
            } else if (objectType == 'ProFin__Life_Application__c') {
                ProFin__Life_Application__c app = [
                    SELECT
                        Id,
                        Name,
                        ProFin__Account__c,
                        ProFin__Account__r.Name,
                        ProFin__Account__r.ProFin__Email__c,
                        ProFin__Insured_person__c,
                        ProFin__Insured_person__r.Email,
                        ProFin__Insured_person__r.Name,
                        ProFin__Insured_person__r.FirstName,
                        ProFin__Insured_person__r.LastName,
                        ProFin__Insured_person__r.ProFin__National_ID__c
                    FROM ProFin__Life_Application__c
                    WHERE Id = :recordId
                    LIMIT 1
                ];
                defaults.toAddress = app.ProFin__Insured_person__r?.Email !=
                    null
                    ? app.ProFin__Insured_person__r.Email
                    : app.ProFin__Account__r?.ProFin__Email__c;
                defaults.recipientName = app.Name;
                defaults.relatedAccountId = app.ProFin__Account__c;
                defaults.relatedAccountName = app.ProFin__Account__r?.Name;
                defaults.relatedContactId = app.ProFin__Insured_person__c;
                defaults.relatedContactName = app.ProFin__Insured_person__r
                    ?.Name;
                if (app.ProFin__Insured_person__c != null) {
                    defaults.defaultSubject = buildSubjectFromContact(
                        app.ProFin__Insured_person__r.FirstName,
                        app.ProFin__Insured_person__r.LastName,
                        app.ProFin__Insured_person__r.ProFin__National_ID__c
                    );
                }
            }
        } catch (QueryException e) {
            System.debug(
                LoggingLevel.WARN,
                'Unable to retrieve record details: ' + e.getMessage()
            );
        }

        return defaults;
    }

    /**
     * @description Builds subject line in format: FirstName LastName ת.ז NationalID
     *              Skips ת.ז portion entirely if no National ID
     */
    private static String buildSubjectFromContact(
        String firstName,
        String lastName,
        String nationalId
    ) {
        List<String> parts = new List<String>();

        if (String.isNotBlank(firstName)) {
            parts.add(firstName);
        }
        if (String.isNotBlank(lastName)) {
            parts.add(lastName);
        }

        String namePart = String.join(parts, ' ');

        if (String.isNotBlank(namePart) && String.isNotBlank(nationalId)) {
            // Format: FirstName LastName ת.ז NationalID
            return namePart + ' ת.ז ' + nationalId;
        } else if (String.isNotBlank(namePart)) {
            return namePart;
        } else if (String.isNotBlank(nationalId)) {
            return 'ת.ז ' + nationalId;
        }

        return '';
    }

    @AuraEnabled(cacheable=true)
    public static List<User> getUsers() {
        return [
            SELECT Id, Name
            FROM User
            WHERE IsActive = TRUE AND UserType = 'Standard'
            ORDER BY Name
            LIMIT 200
        ];
    }

    @AuraEnabled
    public static List<FromAddressOption> getAvailableFromAddresses() {
        List<FromAddressOption> options = new List<FromAddressOption>();

        options.add(
            new FromAddressOption(
                null,
                UserInfo.getUserEmail(),
                UserInfo.getName()
            )
        );

        for (OrgWideEmailAddress owea : [
            SELECT Id, Address, DisplayName
            FROM OrgWideEmailAddress
            ORDER BY DisplayName
        ]) {
            options.add(
                new FromAddressOption(owea.Id, owea.Address, owea.DisplayName)
            );
        }

        return options;
    }

    // ============ EMAIL TEMPLATES ============

    /**
     * @description Gets available Lightning Email Templates
     * @return List of email template wrappers
     */
    @AuraEnabled(cacheable=true)
    public static List<EmailTemplateWrapper> getEmailTemplates() {
        List<EmailTemplateWrapper> templates = new List<EmailTemplateWrapper>();

        for (EmailTemplate et : [
            SELECT
                Id,
                Name,
                Subject,
                Body,
                HtmlValue,
                DeveloperName,
                FolderId,
                Folder.Name,
                RelatedEntityType,
                Description
            FROM EmailTemplate
            WHERE IsActive = TRUE
            ORDER BY Folder.Name, Name
            LIMIT 200
        ]) {
            EmailTemplateWrapper wrapper = new EmailTemplateWrapper();
            wrapper.id = et.Id;
            wrapper.name = et.Name;
            wrapper.developerName = et.DeveloperName;
            wrapper.subject = et.Subject;
            wrapper.body = et.Body;
            wrapper.htmlBody = et.HtmlValue;
            wrapper.folderName = et.Folder.Name;
            wrapper.relatedEntityType = et.RelatedEntityType;
            wrapper.description = et.Description;
            templates.add(wrapper);
        }

        return templates;
    }

    /**
     * @description Merges email template with record data, replacing merge fields
     * @param templateId The Email Template ID
     * @param recordId The related record ID for merge field values
     * @return Merged template content
     */
    @AuraEnabled
    public static MergedTemplateResult mergeEmailTemplate(
        Id templateId,
        Id recordId
    ) {
        MergedTemplateResult result = new MergedTemplateResult();

        if (templateId == null) {
            throw new AuraHandledException('Template ID is required');
        }

        EmailTemplate template = [
            SELECT Id, Subject, Body, HtmlValue, RelatedEntityType
            FROM EmailTemplate
            WHERE Id = :templateId
            LIMIT 1
        ];

        result.subject = template.Subject;
        result.body = template.Body;
        result.htmlBody = template.HtmlValue;

        // If we have a record ID, perform merge
        if (recordId != null) {
            try {
                // Determine whoId and whatId based on record type
                Id whoId = null;
                Id whatId = null;

                String objectType = recordId.getSObjectType()
                    .getDescribe()
                    .getName();

                // Contact and Lead go in whoId (for Recipient merge fields)
                if (objectType == 'Contact' || objectType == 'Lead') {
                    whoId = recordId;
                } else {
                    whatId = recordId;

                    // Try to find a related Contact for whoId
                    // This helps with {{{Recipient.Name}}} fields
                    if (objectType == 'ProFin__Life_Application__c') {
                        List<SObject> apps = Database.query(
                            'SELECT ProFin__Account__r.PersonContactId FROM ProFin__Life_Application__c WHERE Id = :recordId LIMIT 1'
                        );
                        if (!apps.isEmpty()) {
                            Object contactId = apps[0]
                                .getSObject('ProFin__Account__r')
                                ?.get('PersonContactId');
                            if (contactId != null) {
                                whoId = (Id) contactId;
                            }
                        }
                    }
                }

                // Use Messaging.renderStoredEmailTemplate for proper merge field handling
                Messaging.SingleEmailMessage renderedEmail = Messaging.renderStoredEmailTemplate(
                    templateId,
                    whoId,
                    whatId
                );

                result.subject = renderedEmail.getSubject();
                result.body = renderedEmail.getPlainTextBody();
                result.htmlBody = renderedEmail.getHtmlBody();
            } catch (Exception e) {
                // If render fails, try manual merge
                System.debug(
                    'Template render failed, attempting manual merge: ' +
                    e.getMessage()
                );
                result = manualMergeTemplate(template, recordId);
            }
        }

        // Also merge current user fields
        result.subject = mergeUserFields(result.subject);
        result.body = mergeUserFields(result.body);
        result.htmlBody = mergeUserFields(result.htmlBody);

        return result;
    }

    /**
     * @description Manually merges template fields when renderStoredEmailTemplate fails
     */
    private static MergedTemplateResult manualMergeTemplate(
        EmailTemplate template,
        Id recordId
    ) {
        MergedTemplateResult result = new MergedTemplateResult();
        result.subject = template.Subject;
        result.body = template.Body;
        result.htmlBody = template.HtmlValue;

        if (recordId == null) {
            return result;
        }

        String objectType = recordId.getSObjectType().getDescribe().getName();
        Map<String, Schema.SObjectField> fieldMap = Schema.getGlobalDescribe()
            .get(objectType)
            .getDescribe()
            .fields.getMap();

        // Build dynamic query for all accessible fields
        // Use a Set to track field names (case-insensitive) and prevent duplicates
        Set<String> fieldNamesSet = new Set<String>();
        List<String> fieldNames = new List<String>();

        for (String fieldName : fieldMap.keySet()) {
            Schema.DescribeFieldResult dfr = fieldMap.get(fieldName)
                .getDescribe();
            if (dfr.isAccessible()) {
                String lowerFieldName = fieldName.toLowerCase();
                if (!fieldNamesSet.contains(lowerFieldName)) {
                    fieldNamesSet.add(lowerFieldName);
                    fieldNames.add(fieldName);
                }
            }
        }

        // Limit fields to avoid query limits
        if (fieldNames.size() > 100) {
            List<String> limitedFields = new List<String>();
            for (Integer i = 0; i < 100; i++) {
                limitedFields.add(fieldNames[i]);
            }
            fieldNames = limitedFields;
            // Rebuild the set for the limited fields
            fieldNamesSet.clear();
            for (String fn : fieldNames) {
                fieldNamesSet.add(fn.toLowerCase());
            }
        }

        // Ensure Id and Name are included (check case-insensitively)
        if (!fieldNamesSet.contains('id')) {
            fieldNames.add('Id');
            fieldNamesSet.add('id');
        }
        if (!fieldNamesSet.contains('name') && fieldMap.containsKey('Name')) {
            fieldNames.add('Name');
            fieldNamesSet.add('name');
        }

        String query =
            'SELECT ' +
            String.join(fieldNames, ', ') +
            ' FROM ' +
            objectType +
            ' WHERE Id = :recordId LIMIT 1';
        List<SObject> records = Database.query(query);

        if (records.isEmpty()) {
            return result;
        }

        SObject record = records[0];

        // Get object label for merge field prefix (e.g., Account, Contact, ProFin__Claim__c)
        String objectLabel = Schema.getGlobalDescribe()
            .get(objectType)
            .getDescribe()
            .getLabel();

        // Replace merge fields in format {!Object.Field}
        for (String fieldName : fieldNames) {
            Schema.SObjectField fieldToken = fieldMap.get(
                fieldName.toLowerCase()
            );
            if (fieldToken == null)
                continue;

            String mergeField = '{!' + objectType + '.' + fieldName + '}';
            String mergeFieldLabel =
                '{!' +
                objectLabel +
                '.' +
                fieldToken.getDescribe().getLabel() +
                '}';
            Object fieldValue = record.get(fieldName);
            String valueStr = fieldValue != null
                ? String.valueOf(fieldValue)
                : '';

            if (result.subject != null) {
                result.subject = result.subject.replace(mergeField, valueStr);
                result.subject = result.subject.replace(
                    mergeFieldLabel,
                    valueStr
                );
            }
            if (result.body != null) {
                result.body = result.body.replace(mergeField, valueStr);
                result.body = result.body.replace(mergeFieldLabel, valueStr);
            }
            if (result.htmlBody != null) {
                result.htmlBody = result.htmlBody.replace(mergeField, valueStr);
                result.htmlBody = result.htmlBody.replace(
                    mergeFieldLabel,
                    valueStr
                );
            }
        }

        return result;
    }

    /**
     * @description Merges current user fields into content
     */
    private static String mergeUserFields(String content) {
        if (String.isBlank(content)) {
            return content;
        }

        // Replace User merge fields
        content = content.replace('{!User.Name}', UserInfo.getName());
        content = content.replace('{!User.FirstName}', UserInfo.getFirstName());
        content = content.replace('{!User.LastName}', UserInfo.getLastName());
        content = content.replace('{!User.Email}', UserInfo.getUserEmail());
        content = content.replace('{!User.Title}', UserInfo.getUserType());
        content = content.replace('{!$User.Name}', UserInfo.getName());
        content = content.replace(
            '{!$User.FirstName}',
            UserInfo.getFirstName()
        );
        content = content.replace('{!$User.LastName}', UserInfo.getLastName());
        content = content.replace('{!$User.Email}', UserInfo.getUserEmail());

        return content;
    }

    /**
     * @description Returns the EmailTemplate Id the running user last selected,
     * stored per-user via the Email_Template_Preferences__c hierarchy custom setting.
     * Returns null if no preference has been saved yet.
     */
    @AuraEnabled
    public static String getLastUsedTemplateId() {
        Email_Template_Preferences__c prefs = Email_Template_Preferences__c.getInstance(
            UserInfo.getUserId()
        );
        if (prefs == null) {
            return null;
        }
        String stored = prefs.Last_Template_Id__c;
        if (String.isBlank(stored)) {
            return null;
        }
        // Verify the template still exists and is active so we don't try to apply a stale Id.
        List<EmailTemplate> existing = [
            SELECT Id
            FROM EmailTemplate
            WHERE Id = :stored AND IsActive = TRUE
            LIMIT 1
        ];
        return existing.isEmpty() ? null : stored;
    }

    /**
     * @description Persists the EmailTemplate Id as the running user's last-used template,
     * upserting their row in the Email_Template_Preferences__c hierarchy custom setting.
     */
    @AuraEnabled
    public static void setLastUsedTemplateId(String templateId) {
        Id userId = UserInfo.getUserId();
        Email_Template_Preferences__c prefs = Email_Template_Preferences__c.getInstance(
            userId
        );
        // getInstance returns an empty record (no Id) when no row exists for this user; insert in that case.
        if (prefs == null || prefs.Id == null) {
            prefs = new Email_Template_Preferences__c(SetupOwnerId = userId);
        }
        prefs.Last_Template_Id__c = String.isBlank(templateId)
            ? null
            : templateId;
        upsert prefs;
    }

    // Wrapper class for email templates
    public class EmailTemplateWrapper {
        @AuraEnabled
        public Id id;
        @AuraEnabled
        public String name;
        @AuraEnabled
        public String developerName;
        @AuraEnabled
        public String subject;
        @AuraEnabled
        public String body;
        @AuraEnabled
        public String htmlBody;
        @AuraEnabled
        public String folderName;
        @AuraEnabled
        public String relatedEntityType;
        @AuraEnabled
        public String description;
    }

    // Wrapper class for merged template result
    public class MergedTemplateResult {
        @AuraEnabled
        public String subject;
        @AuraEnabled
        public String body;
        @AuraEnabled
        public String htmlBody;
    }

    /**
     * @description Gets files attached to the specified record (for Related Files Picker)
     */
    @AuraEnabled
    public static List<RelatedFileWrapper> getRelatedFiles(Id recordId) {
        List<RelatedFileWrapper> results = new List<RelatedFileWrapper>();

        if (recordId == null) {
            return results;
        }

        List<ContentDocumentLink> links = [
            SELECT
                ContentDocumentId,
                ContentDocument.Title,
                ContentDocument.FileExtension,
                ContentDocument.ContentSize,
                ContentDocument.LatestPublishedVersionId
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :recordId
            ORDER BY ContentDocument.CreatedDate DESC
            LIMIT 50
        ];

        for (ContentDocumentLink cdl : links) {
            RelatedFileWrapper wrapper = new RelatedFileWrapper();
            wrapper.contentDocumentId = cdl.ContentDocumentId;
            wrapper.title = cdl.ContentDocument.Title;
            wrapper.fileExtension = cdl.ContentDocument.FileExtension;
            wrapper.contentSize = cdl.ContentDocument.ContentSize;
            wrapper.versionId = cdl.ContentDocument.LatestPublishedVersionId;
            wrapper.fullName =
                cdl.ContentDocument.Title +
                '.' +
                cdl.ContentDocument.FileExtension;
            wrapper.formattedSize = formatFileSize(
                cdl.ContentDocument.ContentSize
            );
            results.add(wrapper);
        }

        return results;
    }

    /**
     * @description Gets file details by Content Document IDs (for forward attachments)
     * @param contentDocumentIds List of Content Document IDs
     * @return List of file wrappers with details
     */
    @AuraEnabled
    public static List<RelatedFileWrapper> getFilesByIds(
        List<Id> contentDocumentIds
    ) {
        List<RelatedFileWrapper> results = new List<RelatedFileWrapper>();

        if (contentDocumentIds == null || contentDocumentIds.isEmpty()) {
            return results;
        }

        List<ContentDocument> docs = [
            SELECT
                Id,
                Title,
                FileExtension,
                ContentSize,
                LatestPublishedVersionId
            FROM ContentDocument
            WHERE Id IN :contentDocumentIds
        ];

        for (ContentDocument doc : docs) {
            RelatedFileWrapper wrapper = new RelatedFileWrapper();
            wrapper.contentDocumentId = doc.Id;
            wrapper.title = doc.Title;
            wrapper.fileExtension = doc.FileExtension;
            wrapper.contentSize = doc.ContentSize;
            wrapper.versionId = doc.LatestPublishedVersionId;
            wrapper.fullName =
                doc.Title +
                (String.isNotBlank(doc.FileExtension)
                    ? '.' + doc.FileExtension
                    : '');
            wrapper.formattedSize = formatFileSize(doc.ContentSize);
            results.add(wrapper);
        }

        return results;
    }

    @AuraEnabled
    public static List<FileSizeInfo> getFileSizes(List<Id> contentDocumentIds) {
        List<FileSizeInfo> results = new List<FileSizeInfo>();

        if (contentDocumentIds == null || contentDocumentIds.isEmpty()) {
            return results;
        }

        List<ContentDocument> docs = [
            SELECT Id, Title, FileExtension, ContentSize
            FROM ContentDocument
            WHERE Id IN :contentDocumentIds
        ];

        for (ContentDocument doc : docs) {
            FileSizeInfo info = new FileSizeInfo();
            info.contentDocumentId = doc.Id;
            info.fileName =
                doc.Title +
                (String.isNotBlank(doc.FileExtension)
                    ? '.' + doc.FileExtension
                    : '');
            info.fileSize = doc.ContentSize;
            info.formattedSize = formatFileSize(doc.ContentSize);
            results.add(info);
        }

        return results;
    }

    /**
     * @description Formats file size in bytes to human-readable string
     */
    private static String formatFileSize(Integer sizeInBytes) {
        if (sizeInBytes == null || sizeInBytes == 0)
            return '0 B';

        if (sizeInBytes < 1024) {
            return sizeInBytes + ' B';
        } else if (sizeInBytes < 1048576) {
            Decimal kb = Decimal.valueOf(sizeInBytes) / 1024;
            return kb.setScale(1) + ' KB';
        } else {
            Decimal mb = Decimal.valueOf(sizeInBytes) / 1048576;
            return mb.setScale(1) + ' MB';
        }
    }

    /**
     * @description Gets contacts related to the specified record (for Related Contacts Picker)
     */
    @AuraEnabled
    public static List<RelatedContactWrapper> getRelatedContacts(Id recordId) {
        List<RelatedContactWrapper> results = new List<RelatedContactWrapper>();

        if (recordId == null) {
            return results;
        }

        String objectType = recordId.getSObjectType().getDescribe().getName();
        Set<Id> contactIds = new Set<Id>();
        Id accountId = null;

        // First, get the directly related contact and account based on object type
        if (objectType == 'Contact') {
            contactIds.add(recordId);
            Contact c = [
                SELECT AccountId
                FROM Contact
                WHERE Id = :recordId
                LIMIT 1
            ];
            accountId = c.AccountId;
        } else if (objectType == 'Account') {
            accountId = recordId;
        } else if (objectType == 'ProFin__Life_Application__c') {
            ProFin__Life_Application__c app = [
                SELECT ProFin__Account__c, ProFin__Insured_person__c
                FROM ProFin__Life_Application__c
                WHERE Id = :recordId
                LIMIT 1
            ];
            accountId = app.ProFin__Account__c;
            if (app.ProFin__Insured_person__c != null) {
                contactIds.add(app.ProFin__Insured_person__c);
            }
        } else if (objectType == 'ProFin__Claim__c') {
            ProFin__Claim__c claim = [
                SELECT ProFin__Client__c, ProFin__Insured_person__c
                FROM ProFin__Claim__c
                WHERE Id = :recordId
                LIMIT 1
            ];
            accountId = claim.ProFin__Client__c;
            if (claim.ProFin__Insured_person__c != null) {
                contactIds.add(claim.ProFin__Insured_person__c);
            }
        } else if (objectType == 'ProFin__Policy_Operation__c') {
            ProFin__Policy_Operation__c po = [
                SELECT ProFin__Client__c, ProFin__Insured_person__c
                FROM ProFin__Policy_Operation__c
                WHERE Id = :recordId
                LIMIT 1
            ];
            accountId = po.ProFin__Client__c;
            if (po.ProFin__Insured_person__c != null) {
                contactIds.add(po.ProFin__Insured_person__c);
            }
        } else if (objectType == 'ProFin__Finance_Consult__c') {
            ProFin__Finance_Consult__c fc = [
                SELECT ProFin__Client__c
                FROM ProFin__Finance_Consult__c
                WHERE Id = :recordId
                LIMIT 1
            ];
            accountId = fc.ProFin__Client__c;
        }

        // Get all contacts from the related account
        if (accountId != null) {
            for (Contact c : [
                SELECT
                    Id,
                    Name,
                    Email,
                    FirstName,
                    LastName,
                    ProFin__National_ID__c,
                    Account.Name
                FROM Contact
                WHERE AccountId = :accountId AND Email != NULL
                ORDER BY Name
                LIMIT 20
            ]) {
                contactIds.add(c.Id);
            }
        }

        // Query all contacts with email
        if (!contactIds.isEmpty()) {
            for (Contact c : [
                SELECT
                    Id,
                    Name,
                    Email,
                    FirstName,
                    LastName,
                    ProFin__National_ID__c,
                    Account.Name
                FROM Contact
                WHERE Id IN :contactIds AND Email != NULL
                ORDER BY Name
            ]) {
                RelatedContactWrapper wrapper = new RelatedContactWrapper();
                wrapper.contactId = c.Id;
                wrapper.name = c.Name;
                wrapper.email = c.Email;
                wrapper.firstName = c.FirstName;
                wrapper.lastName = c.LastName;
                wrapper.nationalId = c.ProFin__National_ID__c;
                wrapper.accountName = c.Account?.Name;
                results.add(wrapper);
            }
        }

        return results;
    }

    /**
     * @description Search ALL contacts by name or email (global search for To/CC fields)
     */
    @AuraEnabled
    public static List<RelatedContactWrapper> searchAllContacts(
        String searchTerm
    ) {
        List<RelatedContactWrapper> results = new List<RelatedContactWrapper>();

        if (String.isBlank(searchTerm) || searchTerm.length() < 2) {
            return results;
        }

        String searchPattern =
            '%' +
            String.escapeSingleQuotes(searchTerm) +
            '%';

        for (Contact c : [
            SELECT
                Id,
                Name,
                Email,
                FirstName,
                LastName,
                Title,
                ProFin__National_ID__c,
                Account.Name
            FROM Contact
            WHERE
                (Name LIKE :searchPattern
                OR Email LIKE :searchPattern
                OR Account.Name LIKE :searchPattern
                OR Title LIKE :searchPattern)
                AND Email != NULL
            ORDER BY Name
            LIMIT 20
        ]) {
            RelatedContactWrapper wrapper = new RelatedContactWrapper();
            wrapper.contactId = c.Id;
            wrapper.name = c.Name;
            wrapper.email = c.Email;
            wrapper.firstName = c.FirstName;
            wrapper.lastName = c.LastName;
            wrapper.title = c.Title;
            wrapper.nationalId = c.ProFin__National_ID__c;
            wrapper.accountName = c.Account?.Name;
            results.add(wrapper);
        }

        return results;
    }

    @AuraEnabled
    public static Id sendEmail(
        Id recordId,
        String toAddress,
        String ccAddress,
        String bccAddress,
        String subject,
        String body,
        Boolean isHtml,
        Id orgWideEmailAddressId,
        List<Id> contentDocumentIds,
        Id inReplyToId
    ) {
        try {
            validateEmailInputs(toAddress, subject);

            String cleanSubject = cleanSubjectForSending(subject);
            // Only append recordId to subject if it exists (for email threading/tracking)
            String finalSubject = cleanSubject;

            // Get from address details for storing in Email_Correspondence
            String fromAddress = UserInfo.getUserEmail();
            String fromName = UserInfo.getName();

            if (orgWideEmailAddressId != null) {
                OrgWideEmailAddress owea = [
                    SELECT Address, DisplayName
                    FROM OrgWideEmailAddress
                    WHERE Id = :orgWideEmailAddressId
                    LIMIT 1
                ];
                fromAddress = owea.Address;
                fromName = owea.DisplayName;
            }

            String bodyForSending = body;
            List<Messaging.EmailFileAttachment> inlineAttachments = new List<Messaging.EmailFileAttachment>();
            if (isHtml == true) {
                bodyForSending = resolveShepherdImages(bodyForSending);
                InlineImageResult imgResult = extractInlineImages(bodyForSending);
                bodyForSending = imgResult.processedBody;
                inlineAttachments = imgResult.attachments;
            }

            Messaging.SingleEmailMessage mail = buildEmailMessage(
                toAddress,
                ccAddress,
                bccAddress,
                finalSubject,
                bodyForSending,
                isHtml,
                orgWideEmailAddressId
            );

            List<Messaging.EmailFileAttachment> allAttachments = new List<Messaging.EmailFileAttachment>();
            allAttachments.addAll(inlineAttachments);
            if (contentDocumentIds != null && !contentDocumentIds.isEmpty()) {
                allAttachments.addAll(buildAttachments(contentDocumentIds));
            }
            if (!allAttachments.isEmpty()) {
                mail.setFileAttachments(allAttachments);
            }

            // Dispatch the email. MessagingService returns whether Salesforce
            // actually accepted the send (false when, e.g., the sender domain
            // isn't verified) and records the outcome in Message_Log__c either
            // way. The platform send is skipped in test context;
            // simulateSendFailureForTest lets a test drive the failure branch.
            Boolean sendOk;
            if (Test.isRunningTest()) {
                sendOk = !simulateSendFailureForTest;
            } else {
                sendOk = MessagingService.sendEmail(mail);
            }

            if (!sendOk) {
                // Send failed. Return normally (do NOT throw) so the
                // Message_Log__c 'Failed' row MessagingService just wrote commits
                // with this transaction and the reason stays auditable — throwing
                // would roll it back. Skip creating the EmailMessage /
                // Email_Correspondence records; they would be phantom "Sent"
                // entries for mail that never left the org. The null return tells
                // the LWC to show an error toast instead of a success toast.
                return null;
            }

            RelatedRecordInfo relatedInfo = getRelatedRecordInfo(recordId);

            Id emailMessageId = createEmailMessageRecord(
                recordId,
                toAddress,
                ccAddress,
                bccAddress,
                cleanSubject,
                body,
                isHtml,
                orgWideEmailAddressId,
                relatedInfo
            );

            // Determine if email has attachments
            Boolean hasAttachments =
                contentDocumentIds != null && !contentDocumentIds.isEmpty();

            Id correspondenceId = createEmailCorrespondenceRecord(
                recordId,
                cleanSubject,
                body,
                'Outbound',
                relatedInfo,
                inReplyToId,
                fromAddress,
                fromName,
                toAddress,
                ccAddress,
                hasAttachments
            );

            if (contentDocumentIds != null && !contentDocumentIds.isEmpty()) {
                linkAttachmentsToRecords(
                    emailMessageId,
                    correspondenceId,
                    contentDocumentIds
                );
            }

            return emailMessageId;
        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            System.debug(
                LoggingLevel.ERROR,
                'SendEmail Error: ' + e.getMessage()
            );
            System.debug(
                LoggingLevel.ERROR,
                'Stack Trace: ' + e.getStackTraceString()
            );
            throw new AuraHandledException(
                'Error sending email: ' + e.getMessage()
            );
        }
    }

    private static String cleanSubjectForSending(String subject) {
        if (String.isBlank(subject))
            return '';

        String cleaned = subject;
        cleaned = cleaned.replaceAll('\\s+[a-zA-Z0-9]{15,18}\\s*$', '').trim();
        cleaned = cleaned.replaceAll('\\s*\\[REF:[a-zA-Z0-9]{15,18}\\]\\s*', '')
            .trim();
        cleaned = cleaned.replaceAll('[a-zA-Z0-9]{15,18}\\s+Sandbox:\\s*', '')
            .trim();

        Boolean hadRePrefix =
            cleaned.toLowerCase().startsWith('re:') ||
            cleaned.toLowerCase().contains(' re:') ||
            cleaned.replaceAll('(?i)^(re:\\s*)+', '').length() <
            cleaned.length();
        Boolean hadFwdPrefix =
            cleaned.toLowerCase().startsWith('fwd:') ||
            cleaned.toLowerCase().contains(' fwd:');

        cleaned = cleaned.replaceAll('(?i)\\b(re|fwd):\\s*', '').trim();

        if (hadFwdPrefix) {
            cleaned = 'Fwd: ' + cleaned;
        } else if (hadRePrefix) {
            cleaned = 'Re: ' + cleaned;
        }

        cleaned = cleaned.replaceAll('\\s{2,}', ' ').trim();
        return cleaned;
    }

    /**
     * @description Validates email inputs - supports comma-separated multiple emails
     */
    private static void validateEmailInputs(String toAddress, String subject) {
        if (String.isBlank(toAddress)) {
            throw new AuraHandledException(
                'Recipient email address is required.'
            );
        }
        if (String.isBlank(subject)) {
            throw new AuraHandledException('Subject is required.');
        }

        // Validate each email in the comma/semicolon separated list
        List<String> emails = parseEmailAddresses(toAddress);
        if (emails.isEmpty()) {
            throw new AuraHandledException(
                'Please enter at least one valid email address.'
            );
        }

        for (String email : emails) {
            if (
                !Pattern.matches(
                    '^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$',
                    email.trim()
                )
            ) {
                throw new AuraHandledException(
                    'Invalid email address: ' + email
                );
            }
        }
    }

    private static Messaging.SingleEmailMessage buildEmailMessage(
        String toAddress,
        String ccAddress,
        String bccAddress,
        String subject,
        String body,
        Boolean isHtml,
        Id orgWideEmailAddressId
    ) {
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();

        mail.setToAddresses(parseEmailAddresses(toAddress));
        if (String.isNotBlank(ccAddress))
            mail.setCcAddresses(parseEmailAddresses(ccAddress));
        if (String.isNotBlank(bccAddress))
            mail.setBccAddresses(parseEmailAddresses(bccAddress));

        mail.setSubject(subject);

        if (isHtml == true) {
            // Wrap in proper HTML document structure for Outlook compatibility
            String htmlBody = buildOutlookCompatibleHtml(body);
            mail.setHtmlBody(htmlBody);
            mail.setPlainTextBody(body.stripHtmlTags());
        } else {
            mail.setPlainTextBody(body);
            mail.setHtmlBody(
                buildOutlookCompatibleHtml(body.replace('\n', '<br>'))
            );
        }

        if (orgWideEmailAddressId != null) {
            mail.setOrgWideEmailAddressId(orgWideEmailAddressId);
        }

        String replyToAddress = EmailServiceUtils.getEmailServiceAddress(
            'Universal_Email_Address'
        );
        if (String.isNotBlank(replyToAddress)) {
            mail.setReplyTo(replyToAddress);
        }

        return mail;
    }

    /**
     * @description Wraps HTML content in a proper document structure for Outlook compatibility.
     *              Outlook uses Microsoft Word's rendering engine which requires proper HTML structure.
     * @param bodyContent The HTML body content
     * @return Full HTML document string
     */
    private static String buildOutlookCompatibleHtml(String bodyContent) {
        // Normalize self-closing tags (Outlook prefers <br> over <br/>)
        String normalizedContent = bodyContent;
        normalizedContent = normalizedContent.replace('<br/>', '<br>');
        normalizedContent = normalizedContent.replace('<BR/>', '<br>');

        // Build proper HTML document with Outlook-compatible structure
        String html = '<!DOCTYPE html>\n';
        html += '<html xmlns="http://www.w3.org/1999/xhtml">\n';
        html += '<head>\n';
        html += '<meta http-equiv="Content-Type" content="text/html; charset=UTF-8">\n';
        html += '<meta name="viewport" content="width=device-width, initial-scale=1.0">\n';
        html += '<title>' + String.valueOf(System.now()) + '</title>\n';
        html += '<!--[if mso]>\n';
        html += '<style type="text/css">\n';
        html += 'body, table, td {font-family: Arial, Helvetica, sans-serif !important;}\n';
        html += '</style>\n';
        html += '<![endif]-->\n';
        html += '</head>\n';
        html += '<body style="margin: 0; padding: 20px; font-family: Arial, Helvetica, sans-serif; font-size: 14px; line-height: 1.5; color: #333333;">\n';
        html += '<table role="presentation" cellspacing="0" cellpadding="0" border="0" width="100%" style="max-width: 600px;">\n';
        html += '<tr><td style="padding: 0;">\n';
        html += normalizedContent;
        html += '\n</td></tr>\n';
        html += '</table>\n';
        html += '</body>\n';
        html += '</html>';

        return html;
    }

    private static List<String> parseEmailAddresses(String addresses) {
        List<String> parsed = new List<String>();
        if (String.isBlank(addresses))
            return parsed;

        for (String addr : addresses.split('[,;]')) {
            String trimmed = addr.trim();
            if (String.isNotBlank(trimmed))
                parsed.add(trimmed);
        }
        return parsed;
    }

    private class InlineImageResult {
        public String processedBody;
        public List<Messaging.EmailFileAttachment> attachments;
    }

    private static String extractVersionIdFromUrl(String url) {
        if (String.isBlank(url)) return null;
        Matcher m1 = Pattern.compile(
            'servlet\\.shepherd/version/(?:rendition/previewImage|download)/([A-Za-z0-9]{15,18})'
        ).matcher(url);
        if (m1.find()) return m1.group(1);
        Matcher m2 = Pattern.compile('refid=([A-Za-z0-9]{15,18})').matcher(url);
        if (m2.find()) return m2.group(1);
        return null;
    }

    private static String resolveShepherdImages(String htmlBody) {
        if (String.isBlank(htmlBody)) return htmlBody;

        // Find all img src attributes that reference Salesforce internal image URLs
        Pattern srcPat = Pattern.compile(
            'src=["\']([^"\']*(?:servlet\\.shepherd|rtaImage)[^"\']*)["\']'
        );
        Matcher sm = srcPat.matcher(htmlBody);

        Map<String, String> srcAttrToRawId = new Map<String, String>();
        while (sm.find()) {
            String rawId = extractVersionIdFromUrl(sm.group(1));
            if (rawId != null) srcAttrToRawId.put(sm.group(0), rawId);
        }

        if (srcAttrToRawId.isEmpty()) return htmlBody;

        Set<Id> validIds = new Set<Id>();
        for (String rawId : srcAttrToRawId.values()) {
            try {
                Id vid = (Id) rawId;
                if (String.valueOf(vid).startsWith('068')) validIds.add(vid);
            } catch (Exception e) { }
        }

        if (validIds.isEmpty()) return htmlBody;

        Map<Id, String> idToDataUri = new Map<Id, String>();
        for (ContentVersion cv : [
            SELECT Id, VersionData, FileType FROM ContentVersion WHERE Id IN :validIds
        ]) {
            String ft = cv.FileType != null ? cv.FileType.toLowerCase() : 'png';
            String mime = (ft == 'jpg' || ft == 'jpeg') ? 'image/jpeg'
                        : ft == 'gif'  ? 'image/gif'
                        : ft == 'webp' ? 'image/webp'
                        : ft == 'svg'  ? 'image/svg+xml'
                        : 'image/png';
            idToDataUri.put(cv.Id, 'data:' + mime + ';base64,' + EncodingUtil.base64Encode(cv.VersionData).replaceAll('\\s', ''));
        }

        if (idToDataUri.isEmpty()) return htmlBody;

        String result = htmlBody;
        for (String fullAttr : srcAttrToRawId.keySet()) {
            String rawId = srcAttrToRawId.get(fullAttr);
            try {
                Id vid = (Id) rawId;
                if (idToDataUri.containsKey(vid)) {
                    String q = fullAttr.substring(4, 5); // the quote char after "src="
                    result = result.replace(fullAttr, 'src=' + q + idToDataUri.get(vid) + q);
                }
            } catch (Exception e) { }
        }
        return result;
    }

    private static InlineImageResult extractInlineImages(String htmlBody) {
        InlineImageResult result = new InlineImageResult();
        result.processedBody = htmlBody;
        result.attachments = new List<Messaging.EmailFileAttachment>();

        if (String.isBlank(htmlBody) || !htmlBody.contains('data:image/')) {
            return result;
        }

        Pattern p = Pattern.compile(
            'data:image/([a-zA-Z0-9.+-]+);base64,([A-Za-z0-9+/=]+)'
        );
        Matcher m = p.matcher(htmlBody);
        Map<String, String> replacements = new Map<String, String>();
        Integer counter = 0;

        while (m.find()) {
            String fullDataUri = m.group(0);
            if (replacements.containsKey(fullDataUri)) {
                continue;
            }
            String mimeSubtype = m.group(1).toLowerCase();
            String base64Data = m.group(2);
            counter++;
            String ext = (mimeSubtype == 'jpeg') ? 'jpg' : mimeSubtype;
            String cidName = 'inline_image_' + counter + '.' + ext;

            try {
                Blob imageBlob = EncodingUtil.base64Decode(base64Data);
                Messaging.EmailFileAttachment efa = new Messaging.EmailFileAttachment();
                efa.setFileName(cidName);
                efa.setContentType('image/' + mimeSubtype);
                efa.setBody(imageBlob);
                efa.setInline(true);
                result.attachments.add(efa);
                replacements.put(fullDataUri, 'cid:' + cidName);
            } catch (Exception e) {
                System.debug(
                    LoggingLevel.WARN,
                    'Failed to decode inline image: ' + e.getMessage()
                );
            }
        }

        for (String key : replacements.keySet()) {
            result.processedBody = result.processedBody.replace(
                key,
                replacements.get(key)
            );
        }
        return result;
    }

    /**
     * @description Build email attachments with proper MIME types
     */
    private static List<Messaging.EmailFileAttachment> buildAttachments(
        List<Id> contentDocumentIds
    ) {
        List<Messaging.EmailFileAttachment> attachments = new List<Messaging.EmailFileAttachment>();

        List<ContentVersion> contentVersions = [
            SELECT Title, FileExtension, VersionData, ContentSize, FileType
            FROM ContentVersion
            WHERE ContentDocumentId IN :contentDocumentIds AND IsLatest = TRUE
        ];

        for (ContentVersion cv : contentVersions) {
            if (cv.ContentSize > 25000000) {
                throw new AuraHandledException(
                    'File "' + cv.Title + '" exceeds the 25MB attachment limit.'
                );
            }
            Messaging.EmailFileAttachment efa = new Messaging.EmailFileAttachment();

            // Fix: Only append extension if Title doesn't already have it
            String fileName = cv.Title;
            String extension = cv.FileExtension;
            if (String.isNotBlank(extension)) {
                String lowerTitle = fileName.toLowerCase();
                String lowerExt = '.' + extension.toLowerCase();
                if (!lowerTitle.endsWith(lowerExt)) {
                    fileName = fileName + '.' + extension;
                }
            }

            efa.setFileName(fileName);
            efa.setBody(cv.VersionData);

            // Set content type based on FileType for proper MIME handling
            String contentType = getContentType(cv.FileType, cv.FileExtension);
            if (String.isNotBlank(contentType)) {
                efa.setContentType(contentType);
            }

            attachments.add(efa);
        }
        return attachments;
    }

    /**
     * @description Get MIME content type based on file type
     */
    private static String getContentType(
        String fileType,
        String fileExtension
    ) {
        if (String.isBlank(fileType)) {
            return null;
        }

        Map<String, String> mimeTypes = new Map<String, String>{
            'PDF' => 'application/pdf',
            'WORD' => 'application/msword',
            'WORD_X' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
            'EXCEL' => 'application/vnd.ms-excel',
            'EXCEL_X' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
            'POWER_POINT' => 'application/vnd.ms-powerpoint',
            'POWER_POINT_X' => 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
            'PNG' => 'image/png',
            'JPG' => 'image/jpeg',
            'JPEG' => 'image/jpeg',
            'GIF' => 'image/gif',
            'TEXT' => 'text/plain',
            'CSV' => 'text/csv',
            'ZIP' => 'application/zip',
            'XML' => 'application/xml',
            'JSON' => 'application/json',
            'MP4' => 'video/mp4',
            'MOV' => 'video/quicktime',
            'AVI' => 'video/x-msvideo',
            'WEBM' => 'video/webm',
            'MKV' => 'video/x-matroska',
            'MP3' => 'audio/mpeg',
            'WAV' => 'audio/wav',
            'OGG' => 'audio/ogg',
            'M4A' => 'audio/mp4'
        };

        if (mimeTypes.containsKey(fileType.toUpperCase())) {
            return mimeTypes.get(fileType.toUpperCase());
        }

        // Fallback to extension-based lookup
        if (String.isNotBlank(fileExtension)) {
            Map<String, String> extMimeTypes = new Map<String, String>{
                'pdf' => 'application/pdf',
                'doc' => 'application/msword',
                'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
                'xls' => 'application/vnd.ms-excel',
                'xlsx' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
                'ppt' => 'application/vnd.ms-powerpoint',
                'pptx' => 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
                'png' => 'image/png',
                'jpg' => 'image/jpeg',
                'jpeg' => 'image/jpeg',
                'gif' => 'image/gif',
                'txt' => 'text/plain',
                'csv' => 'text/csv',
                'zip' => 'application/zip',
                'mp4' => 'video/mp4',
                'mov' => 'video/quicktime',
                'avi' => 'video/x-msvideo',
                'webm' => 'video/webm',
                'mkv' => 'video/x-matroska',
                'mp3' => 'audio/mpeg',
                'wav' => 'audio/wav',
                'ogg' => 'audio/ogg',
                'm4a' => 'audio/mp4'
            };

            if (extMimeTypes.containsKey(fileExtension.toLowerCase())) {
                return extMimeTypes.get(fileExtension.toLowerCase());
            }
        }

        return null;
    }

    private static RelatedRecordInfo getRelatedRecordInfo(Id recordId) {
        RelatedRecordInfo info = new RelatedRecordInfo();

        // Handle null recordId - return empty info
        if (recordId == null) {
            return info;
        }

        info.sourceRecordId = recordId;
        String objectType = recordId.getSObjectType().getDescribe().getName();
        info.objectType = objectType;

        if (objectType == 'Contact') {
            Contact c = [
                SELECT Id, AccountId
                FROM Contact
                WHERE Id = :recordId
                LIMIT 1
            ];
            info.contactId = c.Id;
            info.accountId = c.AccountId;
        } else if (objectType == 'Account') {
            info.accountId = recordId;
        } else if (objectType == 'ProFin__Finance_Consult__c') {
            ProFin__Finance_Consult__c fc = [
                SELECT Id, ProFin__Client__c
                FROM ProFin__Finance_Consult__c
                WHERE Id = :recordId
                LIMIT 1
            ];
            info.financeConsultId = fc.Id;
            info.accountId = fc.ProFin__Client__c;
        } else if (objectType == 'ProFin__Policy_Operation__c') {
            ProFin__Policy_Operation__c po = [
                SELECT Id, ProFin__Client__c, ProFin__Insured_person__c
                FROM ProFin__Policy_Operation__c
                WHERE Id = :recordId
                LIMIT 1
            ];
            info.policyOperationId = po.Id;
            info.accountId = po.ProFin__Client__c;
            info.contactId = po.ProFin__Insured_person__c;
        } else if (objectType == 'ProFin__Offer__c') {
            // Pull the Offer's Client (Account) and Insured_Person (Contact)
            // so outbound emails sent from an Offer view also stamp the
            // Contact and Account links — otherwise the same email shows
            // up on the Offer's "ongoing handling" but is invisible from
            // the Contact's view (Contact__c stays null).
            ProFin__Offer__c off = [
                SELECT Id, ProFin__Client__c, ProFin__Insured_Person__c
                FROM ProFin__Offer__c
                WHERE Id = :recordId
                LIMIT 1
            ];
            info.offerId = off.Id;
            info.accountId = off.ProFin__Client__c;
            info.contactId = off.ProFin__Insured_Person__c;
        } else if (objectType == 'ProFin__Claim__c') {
            ProFin__Claim__c claim = [
                SELECT Id, ProFin__Client__c, ProFin__Insured_person__c
                FROM ProFin__Claim__c
                WHERE Id = :recordId
                LIMIT 1
            ];
            info.claimId = claim.Id;
            info.accountId = claim.ProFin__Client__c;
            info.contactId = claim.ProFin__Insured_person__c;
        } else if (objectType == 'ProFin__Life_Application__c') {
            ProFin__Life_Application__c app = [
                SELECT Id, ProFin__Account__c, ProFin__Insured_person__c
                FROM ProFin__Life_Application__c
                WHERE Id = :recordId
                LIMIT 1
            ];
            info.lifeApplicationId = app.Id;
            info.accountId = app.ProFin__Account__c;
            info.contactId = app.ProFin__Insured_person__c;
        } else if (objectType == 'Opportunity') {
            Opportunity opp = [
                SELECT Id, AccountId
                FROM Opportunity
                WHERE Id = :recordId
                LIMIT 1
            ];
            info.opportunityId = opp.Id;
            info.accountId = opp.AccountId;
        }

        return info;
    }

    private static Id createEmailMessageRecord(
        Id recordId,
        String toAddress,
        String ccAddress,
        String bccAddress,
        String subject,
        String body,
        Boolean isHtml,
        Id orgWideEmailAddressId,
        RelatedRecordInfo relatedInfo
    ) {
        String fromAddress = UserInfo.getUserEmail();
        String fromName = UserInfo.getName();

        if (orgWideEmailAddressId != null) {
            OrgWideEmailAddress owea = [
                SELECT Address, DisplayName
                FROM OrgWideEmailAddress
                WHERE Id = :orgWideEmailAddressId
                LIMIT 1
            ];
            fromAddress = owea.Address;
            fromName = owea.DisplayName;
        }

        EmailMessage em = new EmailMessage();
        em.Subject = subject;
        em.ToAddress = toAddress;
        em.CcAddress = ccAddress;
        em.BccAddress = bccAddress;
        em.FromAddress = fromAddress;
        em.FromName = fromName;

        if (isHtml == true) {
            em.HtmlBody = body;
            em.TextBody = body.stripHtmlTags();
        } else {
            em.TextBody = body;
            em.HtmlBody = body.replace('\n', '<br/>');
        }

        em.Status = '3';
        em.Incoming = false;
        em.MessageDate = Datetime.now();

        if (relatedInfo.accountId != null) {
            em.RelatedToId = relatedInfo.accountId;
        }

        insert em;

        if (relatedInfo.contactId != null) {
            try {
                Contact c = [
                    SELECT Id, Email, Name
                    FROM Contact
                    WHERE Id = :relatedInfo.contactId
                    LIMIT 1
                ];
                if (String.isNotBlank(c.Email) && c.Name != 'Unknown') {
                    EmailMessageRelation emr = new EmailMessageRelation();
                    emr.EmailMessageId = em.Id;
                    emr.RelationId = relatedInfo.contactId;
                    emr.RelationType = 'ToAddress';
                    insert emr;
                }
            } catch (Exception e) {
                System.debug(
                    LoggingLevel.WARN,
                    'Could not create EmailMessageRelation: ' + e.getMessage()
                );
            }
        }

        return em.Id;
    }

    /**
     * @description Creates Email Correspondence record with CC address and Files Attached flag
     */
    private static Id createEmailCorrespondenceRecord(
        Id recordId,
        String subject,
        String body,
        String direction,
        RelatedRecordInfo relatedInfo,
        Id inReplyToId,
        String fromAddress,
        String fromName,
        String toAddress,
        String ccAddress,
        Boolean hasAttachments
    ) {
        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c();
        correspondence.ProFin__Subject__c = subject;
        correspondence.ProFin__Body__c = body;
        correspondence.ProFin__Date__c = Date.today();
        correspondence.ProFin__Direction__c = direction;
        correspondence.ProFin__From_Address__c = fromAddress;
        correspondence.ProFin__From_Name__c = fromName;
        correspondence.ProFin__To_Address__c = toAddress;
        correspondence.ProFin__CC_Address__c = ccAddress;
        correspondence.ProFin__Files_Attached__c = hasAttachments;

        if (inReplyToId != null) {
            correspondence.ProFin__In_Reply_To__c = inReplyToId;
        }

        if (relatedInfo.accountId != null)
            correspondence.ProFin__Account__c = relatedInfo.accountId;
        if (relatedInfo.contactId != null)
            correspondence.ProFin__Contact__c = relatedInfo.contactId;
        if (relatedInfo.financeConsultId != null)
            correspondence.ProFin__Finance_Consult__c = relatedInfo.financeConsultId;
        if (relatedInfo.policyOperationId != null)
            correspondence.ProFin__Policy_Operation__c = relatedInfo.policyOperationId;
        if (relatedInfo.offerId != null)
            correspondence.ProFin__Offer__c = relatedInfo.offerId;
        if (relatedInfo.claimId != null)
            correspondence.ProFin__Claim__c = relatedInfo.claimId;
        if (relatedInfo.lifeApplicationId != null)
            correspondence.ProFin__Application__c = relatedInfo.lifeApplicationId;
        if (relatedInfo.opportunityId != null)
            correspondence.ProFin__Opportunity__c = relatedInfo.opportunityId;

        insert correspondence;
        return correspondence.Id;
    }

    private static void linkAttachmentsToRecords(
        Id emailMessageId,
        Id correspondenceId,
        List<Id> contentDocumentIds
    ) {
        List<ContentDocumentLink> links = new List<ContentDocumentLink>();

        for (Id docId : contentDocumentIds) {
            if (emailMessageId != null) {
                ContentDocumentLink cdl1 = new ContentDocumentLink();
                cdl1.ContentDocumentId = docId;
                cdl1.LinkedEntityId = emailMessageId;
                cdl1.ShareType = 'V';
                cdl1.Visibility = 'AllUsers';
                links.add(cdl1);
            }
            if (correspondenceId != null) {
                ContentDocumentLink cdl2 = new ContentDocumentLink();
                cdl2.ContentDocumentId = docId;
                cdl2.LinkedEntityId = correspondenceId;
                cdl2.ShareType = 'V';
                cdl2.Visibility = 'AllUsers';
                links.add(cdl2);
            }
        }

        if (!links.isEmpty())
            insert links;
    }

    @AuraEnabled
    public static Map<String, String> getBase64ForVersionIds(List<String> versionIds) {
        Map<String, String> result = new Map<String, String>();
        if (versionIds == null || versionIds.isEmpty()) return result;
        List<Id> validIds = new List<Id>();
        for (String sid : versionIds) {
            try {
                Id vid = (Id) sid;
                if (String.valueOf(vid).startsWith('068')) validIds.add(vid);
            } catch (Exception e) { /* skip invalid */ }
        }
        if (validIds.isEmpty()) return result;
        for (ContentVersion cv : [
            SELECT Id, VersionData, FileType
            FROM ContentVersion
            WHERE Id IN :validIds
            WITH USER_MODE
        ]) {
            String ft = (cv.FileType != null) ? cv.FileType.toLowerCase() : 'png';
            String mime = ft == 'jpg' || ft == 'jpeg' ? 'image/jpeg'
                        : ft == 'gif'  ? 'image/gif'
                        : ft == 'webp' ? 'image/webp'
                        : ft == 'svg'  ? 'image/svg+xml'
                        : 'image/png';
            result.put(cv.Id, 'data:' + mime + ';base64,' + EncodingUtil.base64Encode(cv.VersionData).replaceAll('\\s', ''));
        }
        return result;
    }

    @AuraEnabled
    public static Id uploadBase64File(
        String base64Data,
        String filename,
        Id recordId
    ) {
        try {
            if (String.isBlank(base64Data) || String.isBlank(filename)) {
                throw new AuraHandledException('File data and name are required.');
            }

            String title = filename.contains('.')
                ? filename.substring(0, filename.lastIndexOf('.'))
                : filename;

            ContentVersion cv = new ContentVersion();
            cv.Title = title;
            cv.PathOnClient = filename;
            cv.VersionData = EncodingUtil.base64Decode(base64Data);
            insert cv;

            cv = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id LIMIT 1];

            if (recordId != null) {
                try {
                    ContentDocumentLink cdl = new ContentDocumentLink();
                    cdl.ContentDocumentId = cv.ContentDocumentId;
                    cdl.LinkedEntityId = recordId;
                    cdl.ShareType = 'I';
                    insert cdl;
                } catch (DmlException dml) {
                    // Salesforce auto-links the document to the creating user;
                    // if recordId happens to be that same user, ignore the duplicate.
                    if (!dml.getMessage().contains('DUPLICATE_VALUE')) {
                        throw dml;
                    }
                }
            }

            return cv.ContentDocumentId;
        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            throw new AuraHandledException(e.getTypeName() + ': ' + e.getMessage());
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<EmailHistoryWrapper> getEmailHistory(
        Id recordId,
        Integer limitCount
    ) {
        Integer queryLimit = (limitCount != null &&
            limitCount > 0)
            ? limitCount
            : 50;
        List<EmailHistoryWrapper> results = new List<EmailHistoryWrapper>();

        if (recordId == null)
            return results;

        String objectType = recordId.getSObjectType().getDescribe().getName();

        String lookupField = '';
        if (objectType == 'Contact') {
            lookupField = 'ProFin__Contact__c';
        } else if (objectType == 'Account') {
            lookupField = 'ProFin__Account__c';
        } else if (objectType == 'ProFin__Finance_Consult__c') {
            lookupField = 'ProFin__Finance_Consult__c';
        } else if (objectType == 'ProFin__Policy_Operation__c') {
            lookupField = 'ProFin__Policy_Operation__c';
        } else if (objectType == 'ProFin__Claim__c') {
            lookupField = 'ProFin__Claim__c';
        } else if (objectType == 'ProFin__Life_Application__c') {
            lookupField = 'ProFin__Application__c';
        } else if (objectType == 'ProFin__Offer__c') {
            lookupField = 'ProFin__Offer__c';
        }

        if (String.isBlank(lookupField)) {
            return results;
        }

        String query =
            'SELECT Id, Name, ProFin__Subject__c, ProFin__Body__c, ProFin__Date__c, ' +
            'ProFin__Direction__c, ProFin__From_Address__c, ProFin__From_Name__c, ' +
            'ProFin__To_Address__c, ProFin__CC_Address__c, ProFin__Files_Attached__c, CreatedDate, ' +
            '(SELECT Id, ContentDocumentId, ContentDocument.Title FROM ContentDocumentLinks) ' +
            'FROM ProFin__Email_Correspondence__c ' +
            'WHERE ' +
            lookupField +
            ' = :recordId ' +
            'ORDER BY CreatedDate DESC ' +
            'LIMIT :queryLimit';

        List<ProFin__Email_Correspondence__c> correspondences = Database.query(
            query
        );

        for (ProFin__Email_Correspondence__c ec : correspondences) {
            EmailHistoryWrapper wrapper = new EmailHistoryWrapper();
            wrapper.id = ec.Id;
            wrapper.subject = ec.ProFin__Subject__c;
            wrapper.body = ec.ProFin__Body__c;
            wrapper.messageDate = ec.CreatedDate;
            wrapper.incoming = ec.ProFin__Direction__c == 'Inbound';
            wrapper.fromAddress = ec.ProFin__From_Address__c;
            wrapper.fromName = ec.ProFin__From_Name__c;
            wrapper.toAddress = ec.ProFin__To_Address__c;
            wrapper.ccAddress = ec.ProFin__CC_Address__c;
            wrapper.hasAttachment = ec.ProFin__Files_Attached__c == true;

            wrapper.attachmentIds = new List<String>();
            wrapper.attachmentNames = new List<String>();
            for (ContentDocumentLink cdl : ec.ContentDocumentLinks) {
                wrapper.attachmentIds.add(cdl.ContentDocumentId);
                wrapper.attachmentNames.add(
                    cdl.ContentDocument != null ? cdl.ContentDocument.Title : ''
                );
            }

            if (String.isNotBlank(wrapper.body)) {
                String plainBody = wrapper.body.stripHtmlTags();
                wrapper.bodyPreview = plainBody.length() > 150
                    ? plainBody.substring(0, 150) + '...'
                    : plainBody;
            }

            results.add(wrapper);
        }

        return results;
    }

    public class EmailHistoryWrapper {
        @AuraEnabled
        public Id id;
        @AuraEnabled
        public String subject;
        @AuraEnabled
        public String body;
        @AuraEnabled
        public String bodyPreview;
        @AuraEnabled
        public Datetime messageDate;
        @AuraEnabled
        public Boolean incoming;
        @AuraEnabled
        public String fromAddress;
        @AuraEnabled
        public String fromName;
        @AuraEnabled
        public String toAddress;
        @AuraEnabled
        public String ccAddress;
        @AuraEnabled
        public Boolean hasAttachment;
        @AuraEnabled
        public List<String> attachmentIds;
        @AuraEnabled
        public List<String> attachmentNames;
    }

    @AuraEnabled(cacheable=true)
    public static List<TaskEmailWrapper> getEmailsForTask(Id taskId) {
        List<TaskEmailWrapper> results = new List<TaskEmailWrapper>();

        if (taskId == null) {
            return results;
        }

        List<Task> tasks = [
            SELECT Id, ProFin__Email_Correspondence__c
            FROM Task
            WHERE Id = :taskId AND ProFin__Email_Correspondence__c != NULL
            LIMIT 1
        ];

        if (
            tasks.isEmpty() || tasks[0].ProFin__Email_Correspondence__c == null
        ) {
            return results;
        }

        Id emailCorrespondenceId = tasks[0].ProFin__Email_Correspondence__c;

        List<ProFin__Email_Correspondence__c> emails = [
            SELECT
                Id,
                Name,
                ProFin__Subject__c,
                ProFin__Body__c,
                ProFin__Date__c,
                ProFin__From_Address__c,
                ProFin__From_Name__c,
                ProFin__To_Address__c,
                ProFin__CC_Address__c,
                ProFin__Direction__c,
                ProFin__Files_Attached__c,
                CreatedDate,
                ProFin__Account__c,
                ProFin__Contact__c,
                ProFin__Application__c,
                ProFin__Claim__c,
                ProFin__Policy_Operation__c,
                ProFin__First_Opened_Date__c,
                ProFin__First_Opened_By__c,
                ProFin__First_Opened_By__r.Name,
                ProFin__Dismissed__c,
                ProFin__Dismissed_Date__c,
                ProFin__Dismissed_By__c,
                ProFin__Dismissed_By__r.Name,
                ProFin__Notes__c,
                ProFin__Is_Flagged__c,
                (SELECT Id, ContentDocumentId FROM ContentDocumentLinks)
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :emailCorrespondenceId
        ];

        for (ProFin__Email_Correspondence__c ec : emails) {
            TaskEmailWrapper wrapper = new TaskEmailWrapper();
            wrapper.id = ec.Id;
            wrapper.name = ec.Name;
            wrapper.subject = ec.ProFin__Subject__c;
            wrapper.body = ec.ProFin__Body__c;
            wrapper.emailDate = ec.CreatedDate;
            wrapper.fromAddress = ec.ProFin__From_Address__c;
            wrapper.fromName = ec.ProFin__From_Name__c;
            wrapper.toAddress = ec.ProFin__To_Address__c;
            wrapper.ccAddress = ec.ProFin__CC_Address__c;
            wrapper.direction = ec.ProFin__Direction__c;
            wrapper.hasAttachment =
                ec.ProFin__Files_Attached__c == true ||
                !ec.ContentDocumentLinks.isEmpty();
            wrapper.firstOpenedDate = ec.ProFin__First_Opened_Date__c;
            wrapper.firstOpenedByName = ec.ProFin__First_Opened_By__r?.Name;
            wrapper.isRead = ec.ProFin__First_Opened_Date__c != null;
            wrapper.dismissedDate = ec.ProFin__Dismissed_Date__c;
            wrapper.dismissedByName = ec.ProFin__Dismissed_By__r?.Name;
            wrapper.isDismissed = ec.ProFin__Dismissed__c == true;
            wrapper.note = ec.ProFin__Notes__c;
            wrapper.isFlagged = ec.ProFin__Is_Flagged__c == true;
            wrapper.attachmentCount = ec.ContentDocumentLinks == null
                ? 0
                : ec.ContentDocumentLinks.size();
            wrapper.attachmentIds = new List<String>();
            if (ec.ContentDocumentLinks != null) {
                for (ContentDocumentLink cdl : ec.ContentDocumentLinks) {
                    wrapper.attachmentIds.add(cdl.ContentDocumentId);
                }
            }

            if (String.isNotBlank(wrapper.body)) {
                String plainBody = wrapper.body.stripHtmlTags();
                wrapper.bodyPreview = plainBody.length() > 100
                    ? plainBody.substring(0, 100) + '...'
                    : plainBody;
            }

            if (ec.ProFin__Application__c != null) {
                wrapper.relatedRecordId = ec.ProFin__Application__c;
            } else if (ec.ProFin__Claim__c != null) {
                wrapper.relatedRecordId = ec.ProFin__Claim__c;
            } else if (ec.ProFin__Policy_Operation__c != null) {
                wrapper.relatedRecordId = ec.ProFin__Policy_Operation__c;
            } else if (ec.ProFin__Contact__c != null) {
                wrapper.relatedRecordId = ec.ProFin__Contact__c;
            } else if (ec.ProFin__Account__c != null) {
                wrapper.relatedRecordId = ec.ProFin__Account__c;
            }

            results.add(wrapper);
        }

        return results;
    }

    @AuraEnabled
    public static List<TaskEmailWrapper> getEmailsForRecord(
        Id recordId,
        String objectType
    ) {
        List<TaskEmailWrapper> results = new List<TaskEmailWrapper>();

        if (recordId == null || String.isBlank(objectType)) {
            return results;
        }

        String lookupField;
        if (objectType == 'ProFin__Life_Application__c') {
            lookupField = 'ProFin__Application__c';
        } else if (objectType == 'ProFin__Claim__c') {
            lookupField = 'ProFin__Claim__c';
        } else if (objectType == 'ProFin__Policy_Operation__c') {
            lookupField = 'ProFin__Policy_Operation__c';
        } else if (objectType == 'Contact') {
            lookupField = 'ProFin__Contact__c';
        } else {
            return results;
        }

        // For Contact view we also pull outbound emails sent from the Contact's
        // Account or any of the Contact's Offers — those threads are still
        // about this person even when the legacy outbound flow forgot to stamp
        // Contact__c (the Offer/Account-context send used to skip it).
        // We additionally match on the Contact's email address against
        // From / To / CC so any outbound email *to* this contact (even one
        // sent from a different module that didn't populate any of the
        // lookups) still surfaces in their ongoing-handling tab.
        Set<Id> linkedAccountIds = new Set<Id>();
        Set<Id> linkedOfferIds = new Set<Id>();
        String contactEmailPattern = null;
        if (objectType == 'Contact') {
            for (Contact c : [
                SELECT AccountId, Email
                FROM Contact
                WHERE Id = :recordId
                LIMIT 1
            ]) {
                if (c.AccountId != null)
                    linkedAccountIds.add(c.AccountId);
                if (String.isNotBlank(c.Email)) {
                    // Wrap with % so we match the email even when it sits
                    // inside a comma-separated To_Address / CC_Address list.
                    contactEmailPattern = '%' + c.Email + '%';
                }
            }
            for (ProFin__Offer__c o : [
                SELECT Id
                FROM ProFin__Offer__c
                WHERE ProFin__Insured_Person__c = :recordId
            ]) {
                linkedOfferIds.add(o.Id);
            }
        }

        String whereClause = lookupField + ' = :recordId';
        if (objectType == 'Contact') {
            if (!linkedAccountIds.isEmpty()) {
                whereClause += ' OR ProFin__Account__c IN :linkedAccountIds';
            }
            if (!linkedOfferIds.isEmpty()) {
                whereClause += ' OR ProFin__Offer__c IN :linkedOfferIds';
            }
            if (contactEmailPattern != null) {
                whereClause +=
                    ' OR ProFin__From_Address__c LIKE :contactEmailPattern' +
                    ' OR ProFin__To_Address__c LIKE :contactEmailPattern' +
                    ' OR ProFin__CC_Address__c LIKE :contactEmailPattern';
            }
        }

        String query =
            'SELECT Id, Name, ProFin__Subject__c, ProFin__Body__c, ProFin__Date__c, ' +
            'ProFin__From_Address__c, ProFin__From_Name__c, ProFin__To_Address__c, ' +
            'ProFin__CC_Address__c, ProFin__Direction__c, ProFin__Files_Attached__c, CreatedDate, ' +
            'ProFin__Account__c, ProFin__Contact__c, ProFin__Application__c, ' +
            'ProFin__Claim__c, ProFin__Policy_Operation__c, ProFin__Offer__c, ' +
            'ProFin__First_Opened_Date__c, ProFin__First_Opened_By__c, ProFin__First_Opened_By__r.Name, ' +
            'ProFin__Dismissed__c, ProFin__Dismissed_Date__c, ProFin__Dismissed_By__c, ProFin__Dismissed_By__r.Name, ' +
            'ProFin__Notes__c, ProFin__Is_Flagged__c, ' +
            '(SELECT Id, ContentDocumentId FROM ContentDocumentLinks) ' +
            'FROM ProFin__Email_Correspondence__c ' +
            'WHERE (' +
            whereClause +
            ') ' +
            'ORDER BY CreatedDate DESC';

        List<ProFin__Email_Correspondence__c> emails = Database.query(query);

        for (ProFin__Email_Correspondence__c ec : emails) {
            TaskEmailWrapper wrapper = new TaskEmailWrapper();
            wrapper.id = ec.Id;
            wrapper.name = ec.Name;
            wrapper.subject = ec.ProFin__Subject__c;
            wrapper.body = ec.ProFin__Body__c;
            wrapper.emailDate = ec.CreatedDate;
            wrapper.fromAddress = ec.ProFin__From_Address__c;
            wrapper.fromName = ec.ProFin__From_Name__c;
            wrapper.toAddress = ec.ProFin__To_Address__c;
            wrapper.ccAddress = ec.ProFin__CC_Address__c;
            wrapper.direction = ec.ProFin__Direction__c;
            wrapper.hasAttachment =
                ec.ProFin__Files_Attached__c == true ||
                !ec.ContentDocumentLinks.isEmpty();
            wrapper.firstOpenedDate = ec.ProFin__First_Opened_Date__c;
            wrapper.firstOpenedByName = ec.ProFin__First_Opened_By__r?.Name;
            wrapper.isRead = ec.ProFin__First_Opened_Date__c != null;
            wrapper.dismissedDate = ec.ProFin__Dismissed_Date__c;
            wrapper.dismissedByName = ec.ProFin__Dismissed_By__r?.Name;
            wrapper.isDismissed = ec.ProFin__Dismissed__c == true;
            wrapper.note = ec.ProFin__Notes__c;
            wrapper.isFlagged = ec.ProFin__Is_Flagged__c == true;
            wrapper.attachmentCount = ec.ContentDocumentLinks == null
                ? 0
                : ec.ContentDocumentLinks.size();
            wrapper.attachmentIds = new List<String>();
            if (ec.ContentDocumentLinks != null) {
                for (ContentDocumentLink cdl : ec.ContentDocumentLinks) {
                    wrapper.attachmentIds.add(cdl.ContentDocumentId);
                }
            }

            if (String.isNotBlank(wrapper.body)) {
                String plainBody = wrapper.body.stripHtmlTags();
                wrapper.bodyPreview = plainBody.length() > 100
                    ? plainBody.substring(0, 100) + '...'
                    : plainBody;
            }

            wrapper.relatedRecordId = recordId;

            results.add(wrapper);
        }

        return results;
    }

    @AuraEnabled
    public static List<UnrespondedEmailWrapper> getUnrespondedEmails(
        String timeFilter,
        String objectFilter,
        String fromAddressFilter,
        String directionFilter
    ) {
        List<UnrespondedEmailWrapper> results = new List<UnrespondedEmailWrapper>();

        String normalizedDirection = String.isBlank(directionFilter)
            ? 'inbound'
            : directionFilter.toLowerCase();

        Date filterDate;
        if (timeFilter == 'today') {
            filterDate = Date.today();
        } else if (timeFilter == '7days') {
            filterDate = Date.today().addDays(-7);
        } else if (timeFilter == '30days') {
            filterDate = Date.today().addDays(-30);
        }

        Set<String> filterAddresses = new Set<String>();
        if (String.isNotBlank(fromAddressFilter)) {
            for (String addr : fromAddressFilter.split(',')) {
                String trimmed = addr.trim().toLowerCase();
                if (String.isNotBlank(trimmed)) {
                    filterAddresses.add(trimmed);
                }
            }
        }

        Set<Id> emailsWithTasks = new Set<Id>();
        for (Task t : [
            SELECT ProFin__Email_Correspondence__c
            FROM Task
            WHERE ProFin__Email_Correspondence__c != NULL
        ]) {
            emailsWithTasks.add(t.ProFin__Email_Correspondence__c);
        }

        // Per-mailbox dismissals: collect the Email IDs that have been
        // dismissed from any of the mailboxes this component instance is
        // scoped to. Without an address filter we have no concept of
        // "which inbox you're looking at" so no dismissal filter applies.
        Set<Id> mailboxDismissedIds = new Set<Id>();
        if (!filterAddresses.isEmpty()) {
            for (Email_Dismissal__c d : [
                SELECT Email_Correspondence__c
                FROM Email_Dismissal__c
                WHERE
                    Mailbox_Address__c IN :filterAddresses
                    AND Email_Correspondence__c != NULL
            ]) {
                mailboxDismissedIds.add(d.Email_Correspondence__c);
            }
        }

        String query =
            'SELECT Id, Name, ProFin__Subject__c, ProFin__Body__c, ProFin__Date__c, ' +
            'ProFin__Direction__c, ProFin__From_Address__c, ProFin__From_Name__c, ProFin__To_Address__c, ' +
            'ProFin__CC_Address__c, ProFin__Files_Attached__c, CreatedDate, ' +
            'ProFin__First_Opened_Date__c, ProFin__First_Opened_By__c, ProFin__First_Opened_By__r.Name, ' +
            'ProFin__Notes__c, ProFin__Is_Flagged__c, ' +
            'ProFin__Account__c, ProFin__Account__r.Name, ' +
            'ProFin__Contact__c, ProFin__Contact__r.Name, ' +
            'ProFin__Finance_Consult__c, ProFin__Finance_Consult__r.Name, ' +
            'ProFin__Policy_Operation__c, ProFin__Policy_Operation__r.Name, ProFin__Policy_Operation__r.OwnerId, ProFin__Policy_Operation__r.Owner.Name, ' +
            'ProFin__Offer__c, ProFin__Offer__r.Name, ' +
            'ProFin__Claim__c, ProFin__Claim__r.Name, ProFin__Claim__r.OwnerId, ProFin__Claim__r.Owner.Name, ' +
            'ProFin__Application__c, ProFin__Application__r.Name, ProFin__Application__r.OwnerId, ProFin__Application__r.Owner.Name, ' +
            '(SELECT Id, ContentDocumentId, ContentDocument.Title FROM ContentDocumentLinks) ' +
            'FROM ProFin__Email_Correspondence__c ' +
            'WHERE (ProFin__Dismissed__c = false OR ProFin__Dismissed__c = null)';

        if (normalizedDirection == 'inbound') {
            query += ' AND ProFin__Direction__c = \'Inbound\'';
        } else if (normalizedDirection == 'outbound') {
            query += ' AND ProFin__Direction__c = \'Outbound\'';
        } else if (normalizedDirection == 'urgent') {
            query += ' AND ProFin__Is_Flagged__c = true';
        } else if (normalizedDirection == 'read') {
            query += ' AND ProFin__First_Opened_Date__c != null';
        } else if (normalizedDirection == 'unread') {
            query += ' AND ProFin__First_Opened_Date__c = null';
        }

        if (!emailsWithTasks.isEmpty()) {
            query += ' AND Id NOT IN :emailsWithTasks';
        }

        if (!mailboxDismissedIds.isEmpty()) {
            query += ' AND Id NOT IN :mailboxDismissedIds';
        }

        if (filterDate != null) {
            query += ' AND ProFin__Date__c >= :filterDate';
        }

        // Filter by mailbox address: To/CC (recipient on inbound) or From (sender on outbound)
        if (!filterAddresses.isEmpty()) {
            List<String> addressConditions = new List<String>();
            for (String addr : filterAddresses) {
                String pattern = '%' + String.escapeSingleQuotes(addr) + '%';
                addressConditions.add(
                    'ProFin__To_Address__c LIKE \'' + pattern + '\''
                );
                addressConditions.add(
                    'ProFin__CC_Address__c LIKE \'' + pattern + '\''
                );
                addressConditions.add(
                    'ProFin__From_Address__c LIKE \'' + pattern + '\''
                );
            }
            query += ' AND (' + String.join(addressConditions, ' OR ') + ')';
        }

        if (String.isNotBlank(objectFilter) && objectFilter != 'all') {
            if (objectFilter == 'Account') {
                query += ' AND ProFin__Account__c != null';
            } else if (objectFilter == 'Contact') {
                query += ' AND ProFin__Contact__c != null';
            } else if (objectFilter == 'Finance_Consult') {
                query += ' AND ProFin__Finance_Consult__c != null';
            } else if (objectFilter == 'Policy_Operation') {
                query += ' AND ProFin__Policy_Operation__c != null';
            } else if (objectFilter == 'Offer') {
                query += ' AND ProFin__Offer__c != null';
            } else if (objectFilter == 'Claim') {
                query += ' AND ProFin__Claim__c != null';
            } else if (objectFilter == 'Life_Application') {
                query += ' AND ProFin__Application__c != null';
            }
        }

        query += ' ORDER BY CreatedDate DESC LIMIT 200';

        List<ProFin__Email_Correspondence__c> inboundEmails = Database.query(
            query
        );

        if (inboundEmails.isEmpty()) {
            return results;
        }

        for (ProFin__Email_Correspondence__c ec : inboundEmails) {
            Id relatedRecordId = null;
            String relatedRecordName = null;
            String relatedObjectType = null;
            String relatedRecordOwner = null;

            Id contactId = ec.ProFin__Contact__c;
            String contactName = ec.ProFin__Contact__r?.Name;
            Id primaryObjectId = null;
            String primaryObjectName = null;
            String primaryObjectType = null;
            String primaryObjectApiName = null;

            // Application = הצעה (as requested)
            if (ec.ProFin__Application__c != null) {
                primaryObjectId = ec.ProFin__Application__c;
                primaryObjectName = ec.ProFin__Application__r.Name;
                primaryObjectType = 'הצעה';
                primaryObjectApiName = 'ProFin__Life_Application__c';
                relatedRecordOwner = ec.ProFin__Application__r.Owner?.Name;
            } else if (ec.ProFin__Claim__c != null) {
                primaryObjectId = ec.ProFin__Claim__c;
                primaryObjectName = ec.ProFin__Claim__r.Name;
                primaryObjectType = 'תביעה';
                primaryObjectApiName = 'ProFin__Claim__c';
                relatedRecordOwner = ec.ProFin__Claim__r.Owner?.Name;
            } else if (ec.ProFin__Policy_Operation__c != null) {
                primaryObjectId = ec.ProFin__Policy_Operation__c;
                primaryObjectName = ec.ProFin__Policy_Operation__r.Name;
                primaryObjectType = 'בקשת שירות';
                primaryObjectApiName = 'ProFin__Policy_Operation__c';
                relatedRecordOwner = ec.ProFin__Policy_Operation__r.Owner?.Name;
            } else if (ec.ProFin__Offer__c != null) {
                primaryObjectId = ec.ProFin__Offer__c;
                primaryObjectName = ec.ProFin__Offer__r.Name;
                primaryObjectType = 'הצעת מחיר';
                primaryObjectApiName = 'ProFin__Offer__c';
            } else if (ec.ProFin__Finance_Consult__c != null) {
                primaryObjectId = ec.ProFin__Finance_Consult__c;
                primaryObjectName = ec.ProFin__Finance_Consult__r.Name;
                primaryObjectType = 'ייעוץ פיננסי';
                primaryObjectApiName = 'ProFin__Finance_Consult__c';
            } else if (ec.ProFin__Account__c != null) {
                primaryObjectId = ec.ProFin__Account__c;
                primaryObjectName = ec.ProFin__Account__r.Name;
                primaryObjectType = 'חשבון';
                primaryObjectApiName = 'Account';
            }

            if (primaryObjectId != null) {
                relatedRecordId = primaryObjectId;
                relatedRecordName = primaryObjectName;
                relatedObjectType = primaryObjectType;
            } else if (contactId != null) {
                relatedRecordId = contactId;
                relatedRecordName = contactName;
                relatedObjectType = 'איש קשר';
            }

            UnrespondedEmailWrapper wrapper = new UnrespondedEmailWrapper();
            wrapper.id = ec.Id;
            wrapper.subject = ec.ProFin__Subject__c;
            wrapper.name = ec.Name;
            wrapper.createdDate = ec.CreatedDate;
            wrapper.emailDate = ec.CreatedDate;
            wrapper.direction = ec.ProFin__Direction__c;
            wrapper.fromAddress = ec.ProFin__From_Address__c;
            wrapper.fromName = ec.ProFin__From_Name__c;
            wrapper.toAddress = ec.ProFin__To_Address__c;
            wrapper.ccAddress = ec.ProFin__CC_Address__c;
            wrapper.body = ec.ProFin__Body__c;
            wrapper.hasAttachment =
                ec.ProFin__Files_Attached__c == true ||
                !ec.ContentDocumentLinks.isEmpty();

            // Read tracking — first opener + timestamp, mirrors the badge
            // taskEmailCorrespondence already displays on the record page.
            wrapper.firstOpenedDate = ec.ProFin__First_Opened_Date__c;
            wrapper.firstOpenedByName = ec.ProFin__First_Opened_By__r?.Name;
            wrapper.isRead = ec.ProFin__First_Opened_Date__c != null;
            // Internal note edited from the pencil action — surfaced
            // under the email row in both inbox views.
            wrapper.note = ec.ProFin__Notes__c;
            wrapper.isFlagged = ec.ProFin__Is_Flagged__c == true;

            // Populate attachment IDs and names for forwarding
            wrapper.attachmentIds = new List<String>();
            wrapper.attachmentNames = new List<String>();
            for (ContentDocumentLink cdl : ec.ContentDocumentLinks) {
                wrapper.attachmentIds.add(cdl.ContentDocumentId);
                wrapper.attachmentNames.add(
                    cdl.ContentDocument != null ? cdl.ContentDocument.Title : ''
                );
            }

            if (String.isNotBlank(wrapper.body)) {
                wrapper.bodyPreview = wrapper.body.length() > 100
                    ? wrapper.body.substring(0, 100) + '...'
                    : wrapper.body;
            }

            wrapper.relatedRecordId = relatedRecordId;
            wrapper.relatedRecordName = relatedRecordName;
            wrapper.relatedObjectType = relatedObjectType;
            wrapper.relatedRecordOwner = relatedRecordOwner;

            wrapper.contactId = contactId;
            wrapper.contactName = contactName;
            wrapper.primaryObjectId = primaryObjectId;
            wrapper.primaryObjectName = primaryObjectName;
            wrapper.primaryObjectType = primaryObjectType;
            wrapper.primaryObjectApiName = primaryObjectApiName;

            wrapper.isForwarded = isForwardedEmail(ec.ProFin__Subject__c);
            if (wrapper.isForwarded && String.isNotBlank(ec.ProFin__Body__c)) {
                wrapper.originalSender = extractOriginalSender(
                    ec.ProFin__Body__c
                );
            }

            results.add(wrapper);
        }

        return results;
    }

    private static Boolean isForwardedEmail(String subject) {
        if (String.isBlank(subject)) {
            return false;
        }
        String lowerSubject = subject.toLowerCase().trim();
        return lowerSubject.startsWith('fwd:') ||
            lowerSubject.startsWith('fw:') ||
            lowerSubject.startsWith('forwarded:');
    }

    private static String extractOriginalSender(String body) {
        if (String.isBlank(body)) {
            return null;
        }

        Pattern fromPattern = Pattern.compile(
            '(?i)from:\\s*([^<\\n]+(?:<[^>]+>)?|[^\\n]+)'
        );
        Matcher m = fromPattern.matcher(body);

        if (m.find()) {
            String sender = m.group(1).trim();
            if (sender.length() > 100) {
                sender = sender.substring(0, 100);
            }
            return sender;
        }

        return null;
    }

    @AuraEnabled
    public static Id createTaskFromEmail(
        Id emailCorrespondenceId,
        Id assignedToUserId
    ) {
        try {
            if (emailCorrespondenceId == null) {
                throw new AuraHandledException(
                    'Email Correspondence ID is required.'
                );
            }

            ProFin__Email_Correspondence__c email = [
                SELECT
                    Id,
                    Name,
                    ProFin__Subject__c,
                    ProFin__From_Address__c,
                    ProFin__From_Name__c,
                    ProFin__Account__c,
                    ProFin__Contact__c
                FROM ProFin__Email_Correspondence__c
                WHERE Id = :emailCorrespondenceId
                LIMIT 1
            ];

            Task newTask = new Task();
            newTask.Subject = 'Incoming Email';
            newTask.ActivityDate = Date.today();
            newTask.Status = 'Open';
            newTask.Priority = 'Normal';
            newTask.OwnerId = assignedToUserId != null
                ? assignedToUserId
                : UserInfo.getUserId();
            newTask.ProFin__Email_Correspondence__c = emailCorrespondenceId;
            newTask.TaskSubtype = 'Email';

            if (email.ProFin__Account__c != null) {
                newTask.WhatId = email.ProFin__Account__c;
            }

            if (email.ProFin__Contact__c != null) {
                newTask.WhoId = email.ProFin__Contact__c;
            }

            String description =
                'Email from: ' +
                (String.isNotBlank(email.ProFin__From_Name__c)
                    ? email.ProFin__From_Name__c
                    : email.ProFin__From_Address__c);
            description +=
                '\nOriginal Subject: ' +
                (String.isNotBlank(email.ProFin__Subject__c)
                    ? email.ProFin__Subject__c
                    : '(No Subject)');
            description += '\nEmail Record: ' + email.Name;
            newTask.Description = description;

            insert newTask;

            return newTask.Id;
        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            System.debug(
                LoggingLevel.ERROR,
                'createTaskFromEmail Error: ' + e.getMessage()
            );
            throw new AuraHandledException(
                'Error creating task: ' + e.getMessage()
            );
        }
    }

    @AuraEnabled
    public static void saveEmailNote(Id emailCorrespondenceId, String note) {
        try {
            if (emailCorrespondenceId == null) {
                throw new AuraHandledException(
                    'Email Correspondence ID is required.'
                );
            }
            // Allow null/empty to clear the note. Long Text Area accepts
            // up to 32k chars; trim just to defend against runaway input.
            String value = note == null ? null : note.left(32000);
            update new ProFin__Email_Correspondence__c(
                Id = emailCorrespondenceId,
                ProFin__Notes__c = value
            );
        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            System.debug(
                LoggingLevel.ERROR,
                'saveEmailNote Error: ' + e.getMessage()
            );
            throw new AuraHandledException(
                'Error saving note: ' + e.getMessage()
            );
        }
    }

    @AuraEnabled
    public static void dismissEmail(
        Id emailCorrespondenceId,
        String mailboxAddresses
    ) {
        try {
            if (emailCorrespondenceId == null) {
                throw new AuraHandledException(
                    'Email Correspondence ID is required.'
                );
            }
            if (String.isBlank(mailboxAddresses)) {
                throw new AuraHandledException(
                    'Mailbox address is required to scope the dismissal.'
                );
            }

            // Per-mailbox dismissal: one Email_Dismissal__c per
            // (email, mailbox-address) pair so the email is hidden
            // only from that mailbox's queue. The same email can stay
            // visible in other mailboxes that also receive it.
            // Addresses are normalised to lowercase for case-insensitive
            // matching with the inbox SOQL filter. A composite filter
            // (multiple addresses on one component instance) produces a
            // record per address — dismissing from a combined view hides
            // the email from every address it covers.
            Set<String> addresses = new Set<String>();
            for (String raw : mailboxAddresses.split('[,;]')) {
                String trimmed = raw.trim().toLowerCase();
                if (String.isNotBlank(trimmed)) {
                    addresses.add(trimmed);
                }
            }
            if (addresses.isEmpty()) {
                throw new AuraHandledException(
                    'No valid mailbox address provided.'
                );
            }

            Set<String> already = new Set<String>();
            for (Email_Dismissal__c d : [
                SELECT Mailbox_Address__c
                FROM Email_Dismissal__c
                WHERE
                    Email_Correspondence__c = :emailCorrespondenceId
                    AND Mailbox_Address__c IN :addresses
            ]) {
                already.add(d.Mailbox_Address__c);
            }

            List<Email_Dismissal__c> toInsert = new List<Email_Dismissal__c>();
            for (String addr : addresses) {
                if (already.contains(addr)) {
                    continue;
                }
                toInsert.add(
                    new Email_Dismissal__c(
                        Email_Correspondence__c = emailCorrespondenceId,
                        Mailbox_Address__c = addr,
                        Dismissed_Date__c = Datetime.now()
                    )
                );
            }
            if (!toInsert.isEmpty()) {
                insert toInsert;
            }
        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            System.debug(
                LoggingLevel.ERROR,
                'dismissEmail Error: ' + e.getMessage()
            );
            throw new AuraHandledException(
                'Error dismissing email: ' + e.getMessage()
            );
        }
    }

    @AuraEnabled
    public static Boolean toggleEmailFlag(Id emailCorrespondenceId) {
        try {
            if (emailCorrespondenceId == null) {
                throw new AuraHandledException(
                    'Email Correspondence ID is required.'
                );
            }
            ProFin__Email_Correspondence__c ec = [
                SELECT Id, ProFin__Is_Flagged__c
                FROM ProFin__Email_Correspondence__c
                WHERE Id = :emailCorrespondenceId
                LIMIT 1
            ];
            ec.ProFin__Is_Flagged__c = !ec.ProFin__Is_Flagged__c;
            update ec;
            return ec.ProFin__Is_Flagged__c;
        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            throw new AuraHandledException(
                'Error toggling flag: ' + e.getMessage()
            );
        }
    }

    @InvocableMethod(
        label='Update Email From Task'
        description='Updates linked Email Correspondence when Task relations change'
    )
    public static void updateEmailFromTask(List<TaskUpdateRequest> requests) {
        for (TaskUpdateRequest req : requests) {
            try {
                updateEmailFromTaskImpl(
                    req.taskId,
                    req.whatId,
                    req.whoId,
                    req.emailCorrespondenceId
                );
            } catch (Exception e) {
                System.debug(
                    LoggingLevel.ERROR,
                    'updateEmailFromTask Error for Task ' +
                        req.taskId +
                        ': ' +
                        e.getMessage()
                );
            }
        }
    }

    private static void updateEmailFromTaskImpl(
        Id taskId,
        Id whatId,
        Id whoId,
        Id emailCorrespondenceId
    ) {
        if (emailCorrespondenceId == null) {
            List<Task> tasks = [
                SELECT ProFin__Email_Correspondence__c
                FROM Task
                WHERE Id = :taskId AND ProFin__Email_Correspondence__c != NULL
                LIMIT 1
            ];

            if (
                tasks.isEmpty() ||
                tasks[0].ProFin__Email_Correspondence__c == null
            ) {
                return;
            }
            emailCorrespondenceId = tasks[0].ProFin__Email_Correspondence__c;
        }

        List<ProFin__Email_Correspondence__c> linkedEmails = [
            SELECT
                Id,
                ProFin__Account__c,
                ProFin__Contact__c,
                ProFin__Application__c,
                ProFin__Claim__c,
                ProFin__Policy_Operation__c,
                ProFin__Finance_Consult__c,
                ProFin__Offer__c,
                ProFin__Subject__c,
                ProFin__From_Address__c,
                ProFin__Date__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :emailCorrespondenceId
            LIMIT 1
        ];

        if (linkedEmails.isEmpty()) {
            return;
        }

        ProFin__Email_Correspondence__c email = linkedEmails[0];
        Id newAccountId = null;
        Id newContactId = null;

        if (whatId != null) {
            String whatObjectType = whatId.getSObjectType()
                .getDescribe()
                .getName();

            email.ProFin__Application__c = null;
            email.ProFin__Claim__c = null;
            email.ProFin__Policy_Operation__c = null;
            email.ProFin__Finance_Consult__c = null;
            email.ProFin__Offer__c = null;

            if (whatObjectType == 'Account') {
                email.ProFin__Account__c = whatId;
                newAccountId = whatId;
            } else if (whatObjectType == 'ProFin__Life_Application__c') {
                ProFin__Life_Application__c app = [
                    SELECT Id, ProFin__Account__c, ProFin__Insured_person__c
                    FROM ProFin__Life_Application__c
                    WHERE Id = :whatId
                    LIMIT 1
                ];
                email.ProFin__Application__c = whatId;
                email.ProFin__Account__c = app.ProFin__Account__c;
                if (app.ProFin__Insured_person__c != null) {
                    email.ProFin__Contact__c = app.ProFin__Insured_person__c;
                    newContactId = app.ProFin__Insured_person__c;
                }
                newAccountId = app.ProFin__Account__c;
            } else if (whatObjectType == 'ProFin__Claim__c') {
                ProFin__Claim__c claim = [
                    SELECT Id, ProFin__Client__c, ProFin__Insured_person__c
                    FROM ProFin__Claim__c
                    WHERE Id = :whatId
                    LIMIT 1
                ];
                email.ProFin__Claim__c = whatId;
                email.ProFin__Account__c = claim.ProFin__Client__c;
                if (claim.ProFin__Insured_person__c != null) {
                    email.ProFin__Contact__c = claim.ProFin__Insured_person__c;
                    newContactId = claim.ProFin__Insured_person__c;
                }
                newAccountId = claim.ProFin__Client__c;
            } else if (whatObjectType == 'ProFin__Policy_Operation__c') {
                ProFin__Policy_Operation__c po = [
                    SELECT Id, ProFin__Client__c, ProFin__Insured_person__c
                    FROM ProFin__Policy_Operation__c
                    WHERE Id = :whatId
                    LIMIT 1
                ];
                email.ProFin__Policy_Operation__c = whatId;
                email.ProFin__Account__c = po.ProFin__Client__c;
                if (po.ProFin__Insured_person__c != null) {
                    email.ProFin__Contact__c = po.ProFin__Insured_person__c;
                    newContactId = po.ProFin__Insured_person__c;
                }
                newAccountId = po.ProFin__Client__c;
            } else if (whatObjectType == 'ProFin__Finance_Consult__c') {
                ProFin__Finance_Consult__c fc = [
                    SELECT Id, ProFin__Client__c
                    FROM ProFin__Finance_Consult__c
                    WHERE Id = :whatId
                    LIMIT 1
                ];
                email.ProFin__Finance_Consult__c = whatId;
                email.ProFin__Account__c = fc.ProFin__Client__c;
                newAccountId = fc.ProFin__Client__c;
            } else if (whatObjectType == 'ProFin__Offer__c') {
                email.ProFin__Offer__c = whatId;
            }
        }

        if (whoId != null) {
            String whoObjectType = whoId.getSObjectType()
                .getDescribe()
                .getName();

            if (whoObjectType == 'Contact') {
                Contact c = [
                    SELECT Id, AccountId
                    FROM Contact
                    WHERE Id = :whoId
                    LIMIT 1
                ];
                email.ProFin__Contact__c = whoId;
                newContactId = whoId;

                if (email.ProFin__Account__c == null && c.AccountId != null) {
                    email.ProFin__Account__c = c.AccountId;
                    newAccountId = c.AccountId;
                }
            }
        }

        update email;

        if (newAccountId != null) {
            updateAssociatedEmailMessage(email, newAccountId, newContactId);
        }
    }

    public class TaskUpdateRequest {
        @InvocableVariable(required=true label='Task ID')
        public Id taskId;

        @InvocableVariable(label='What ID (Related To)')
        public Id whatId;

        @InvocableVariable(label='Who ID (Name)')
        public Id whoId;

        @InvocableVariable(label='Email Correspondence ID')
        public Id emailCorrespondenceId;
    }

    @AuraEnabled
    public static void linkEmailToRecord(
        Id emailCorrespondenceId,
        Id targetRecordId,
        String objectType
    ) {
        linkEmailToRecordWithNotes(
            emailCorrespondenceId,
            targetRecordId,
            objectType,
            null
        );
    }

    /**
     * Links an email to multiple Offers (ProFin__Life_Application__c) at
     * once via the Email_Linked_Offer__c junction. The first call also
     * sets the email's primary Application__c (so existing single-Offer
     * views still work); subsequent Offers are added to the junction
     * without overwriting the primary.
     *
     * Idempotent — re-linking an Offer that's already in the junction
     * is a no-op (the unique pair is enforced by checking before insert).
     */
    @AuraEnabled
    public static void linkEmailToMultipleOffers(
        Id emailCorrespondenceId,
        List<Id> offerIds
    ) {
        if (
            emailCorrespondenceId == null ||
            offerIds == null ||
            offerIds.isEmpty()
        ) {
            return;
        }

        // Set the email's primary Application__c to the first Offer if
        // it isn't set yet — keeps the email's record-page lookup populated
        // for users who haven't migrated to reading the junction.
        ProFin__Email_Correspondence__c email = [
            SELECT Id, ProFin__Application__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :emailCorrespondenceId
            LIMIT 1
        ];
        if (email.ProFin__Application__c == null) {
            email.ProFin__Application__c = offerIds[0];
            update email;
        }

        // Find existing junction rows so we don't duplicate.
        Set<Id> existingOfferIds = new Set<Id>();
        for (ProFin__Email_Linked_Offer__c link : [
            SELECT ProFin__Offer__c
            FROM ProFin__Email_Linked_Offer__c
            WHERE ProFin__Email__c = :emailCorrespondenceId
        ]) {
            existingOfferIds.add(link.ProFin__Offer__c);
        }

        List<ProFin__Email_Linked_Offer__c> toInsert = new List<ProFin__Email_Linked_Offer__c>();
        for (Id offerId : offerIds) {
            if (existingOfferIds.contains(offerId))
                continue;
            toInsert.add(
                new ProFin__Email_Linked_Offer__c(
                    ProFin__Email__c = emailCorrespondenceId,
                    ProFin__Offer__c = offerId
                )
            );
        }
        if (!toInsert.isEmpty())
            insert toInsert;
    }

    /**
     * Removes an Offer from the email's junction. Doesn't touch the
     * email's primary Application__c — caller decides if that needs
     * a separate update.
     */
    @AuraEnabled
    public static void unlinkOfferFromEmail(
        Id emailCorrespondenceId,
        Id offerId
    ) {
        if (emailCorrespondenceId == null || offerId == null)
            return;
        delete [
            SELECT Id
            FROM ProFin__Email_Linked_Offer__c
            WHERE
                ProFin__Email__c = :emailCorrespondenceId
                AND ProFin__Offer__c = :offerId
        ];
    }

    @AuraEnabled
    public static void linkEmailToRecordWithNotes(
        Id emailCorrespondenceId,
        Id targetRecordId,
        String objectType,
        String notesText
    ) {
        try {
            if (
                emailCorrespondenceId == null ||
                targetRecordId == null ||
                String.isBlank(objectType)
            ) {
                throw new AuraHandledException(
                    'Missing required parameters for linking email.'
                );
            }

            ProFin__Email_Correspondence__c correspondence = [
                SELECT
                    Id,
                    ProFin__Account__c,
                    ProFin__Contact__c,
                    ProFin__Application__c,
                    ProFin__Claim__c,
                    ProFin__Policy_Operation__c,
                    ProFin__Finance_Consult__c,
                    ProFin__Offer__c,
                    ProFin__Opportunity__c,
                    ProFin__Subject__c,
                    ProFin__From_Address__c,
                    ProFin__Date__c,
                    CreatedDate
                FROM ProFin__Email_Correspondence__c
                WHERE Id = :emailCorrespondenceId
                LIMIT 1
            ];

            Id newAccountId = null;
            Id newContactId = null;

            if (objectType == 'ProFin__Life_Application__c') {
                ProFin__Life_Application__c app = [
                    SELECT Id, ProFin__Account__c, ProFin__Insured_person__c
                    FROM ProFin__Life_Application__c
                    WHERE Id = :targetRecordId
                    LIMIT 1
                ];
                correspondence.ProFin__Application__c = targetRecordId;
                correspondence.ProFin__Account__c = app.ProFin__Account__c;
                correspondence.ProFin__Contact__c = app.ProFin__Insured_person__c;
                newAccountId = app.ProFin__Account__c;
                newContactId = app.ProFin__Insured_person__c;
            } else if (objectType == 'ProFin__Claim__c') {
                ProFin__Claim__c claim = [
                    SELECT Id, ProFin__Client__c, ProFin__Insured_person__c
                    FROM ProFin__Claim__c
                    WHERE Id = :targetRecordId
                    LIMIT 1
                ];
                correspondence.ProFin__Claim__c = targetRecordId;
                correspondence.ProFin__Account__c = claim.ProFin__Client__c;
                correspondence.ProFin__Contact__c = claim.ProFin__Insured_person__c;
                newAccountId = claim.ProFin__Client__c;
                newContactId = claim.ProFin__Insured_person__c;
            } else if (objectType == 'ProFin__Policy_Operation__c') {
                ProFin__Policy_Operation__c po = [
                    SELECT Id, ProFin__Client__c, ProFin__Insured_person__c
                    FROM ProFin__Policy_Operation__c
                    WHERE Id = :targetRecordId
                    LIMIT 1
                ];
                correspondence.ProFin__Policy_Operation__c = targetRecordId;
                correspondence.ProFin__Account__c = po.ProFin__Client__c;
                correspondence.ProFin__Contact__c = po.ProFin__Insured_person__c;
                newAccountId = po.ProFin__Client__c;
                newContactId = po.ProFin__Insured_person__c;
            } else if (objectType == 'Contact') {
                Contact c = [
                    SELECT Id, AccountId
                    FROM Contact
                    WHERE Id = :targetRecordId
                    LIMIT 1
                ];
                correspondence.ProFin__Contact__c = targetRecordId;
                correspondence.ProFin__Account__c = c.AccountId;
                newAccountId = c.AccountId;
                newContactId = targetRecordId;
            } else if (objectType == 'Account') {
                correspondence.ProFin__Account__c = targetRecordId;
                newAccountId = targetRecordId;
            } else if (objectType == 'ProFin__Finance_Consult__c') {
                ProFin__Finance_Consult__c fc = [
                    SELECT Id, ProFin__Client__c
                    FROM ProFin__Finance_Consult__c
                    WHERE Id = :targetRecordId
                    LIMIT 1
                ];
                correspondence.ProFin__Finance_Consult__c = targetRecordId;
                correspondence.ProFin__Account__c = fc.ProFin__Client__c;
                newAccountId = fc.ProFin__Client__c;
            } else if (objectType == 'ProFin__Offer__c') {
                correspondence.ProFin__Offer__c = targetRecordId;
            } else if (objectType == 'Opportunity') {
                Opportunity opp = [
                    SELECT Id, AccountId
                    FROM Opportunity
                    WHERE Id = :targetRecordId
                    LIMIT 1
                ];
                correspondence.ProFin__Opportunity__c = targetRecordId;
                if (opp.AccountId != null) {
                    correspondence.ProFin__Account__c = opp.AccountId;
                    newAccountId = opp.AccountId;
                }
            }

            if (
                notesText != null &&
                objectType == 'ProFin__Life_Application__c'
            ) {
                correspondence.ProFin__Notes__c = notesText;
            }

            update correspondence;

            if (newAccountId != null) {
                updateAssociatedEmailMessage(
                    correspondence,
                    newAccountId,
                    newContactId
                );
            }
        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            System.debug(
                LoggingLevel.ERROR,
                'linkEmailToRecord Error: ' + e.getMessage()
            );
            throw new AuraHandledException(
                'Error linking email: ' + e.getMessage()
            );
        }
    }

    /**
     * @description Returns active record types for the given object as
     * combobox-friendly {label, value} pairs with translated labels.
     */
    @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> getRecordTypesForObject(
        String objectApiName
    ) {
        List<Map<String, String>> result = new List<Map<String, String>>();
        if (String.isBlank(objectApiName)) {
            return result;
        }
        for (RecordType rt : [
            SELECT Id, toLabel(Name), DeveloperName
            FROM RecordType
            WHERE
                SobjectType = :objectApiName
                AND IsActive = TRUE
                AND DeveloperName != 'Bafi'
            WITH SYSTEM_MODE
            ORDER BY Name
        ]) {
            result.add(
                new Map<String, String>{ 'value' => rt.Id, 'label' => rt.Name }
            );
        }
        return result;
    }

    /**
     * @description Creates a new record of the given object type with
     * minimum fields inferred from the email's existing context, then links
     * it to the email via existing linkEmailToRecord logic. Returns the new
     * record Id so the LWC can refresh.
     */
    @AuraEnabled
    public static Id createAndLinkRecord(
        Id emailCorrespondenceId,
        String objectType,
        Id recordTypeId,
        Id insuranceCompanyId
    ) {
        try {
            if (
                emailCorrespondenceId == null ||
                String.isBlank(objectType) ||
                recordTypeId == null
            ) {
                throw new AuraHandledException(
                    'Missing required parameters for creating record.'
                );
            }

            ProFin__Email_Correspondence__c email = [
                SELECT
                    Id,
                    ProFin__Account__c,
                    ProFin__Contact__c,
                    ProFin__From_Name__c
                FROM ProFin__Email_Correspondence__c
                WHERE Id = :emailCorrespondenceId
                LIMIT 1
            ];

            Id newRecordId;

            if (objectType == 'ProFin__Life_Application__c') {
                if (insuranceCompanyId == null) {
                    throw new AuraHandledException(
                        'יש לבחור חברת ביטוח לפני יצירת הצעה חדשה.'
                    );
                }
                ProFin__Life_Application__c app = new ProFin__Life_Application__c(
                    RecordTypeId = recordTypeId,
                    ProFin__Account__c = email.ProFin__Account__c,
                    ProFin__Insured_person__c = email.ProFin__Contact__c,
                    ProFin__Insurance_Company__c = insuranceCompanyId
                );
                insert app;
                newRecordId = app.Id;
            } else {
                throw new AuraHandledException(
                    'יצירה אינליין אינה נתמכת עדיין עבור סוג זה: ' + objectType
                );
            }

            linkEmailToRecord(emailCorrespondenceId, newRecordId, objectType);

            return newRecordId;
        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            System.debug(
                LoggingLevel.ERROR,
                'createAndLinkRecord Error: ' + e.getMessage()
            );
            throw new AuraHandledException(
                'שגיאה ביצירת הרשומה: ' + e.getMessage()
            );
        }
    }

    /**
     * @description Links one or more ContentDocuments (files) to a target record
     * by creating ContentDocumentLink rows. Skips links that already exist.
     * @return The number of new links actually created.
     */
    @AuraEnabled
    public static Integer linkFilesToRecord(
        List<Id> contentDocumentIds,
        Id targetRecordId
    ) {
        try {
            if (
                contentDocumentIds == null ||
                contentDocumentIds.isEmpty() ||
                targetRecordId == null
            ) {
                throw new AuraHandledException(
                    'Missing required parameters for linking files.'
                );
            }

            Set<Id> existing = new Set<Id>();
            for (ContentDocumentLink cdl : [
                SELECT ContentDocumentId
                FROM ContentDocumentLink
                WHERE
                    LinkedEntityId = :targetRecordId
                    AND ContentDocumentId IN :contentDocumentIds
            ]) {
                existing.add(cdl.ContentDocumentId);
            }

            List<ContentDocumentLink> toInsert = new List<ContentDocumentLink>();
            Set<Id> seen = new Set<Id>();
            for (Id docId : contentDocumentIds) {
                if (
                    docId == null ||
                    existing.contains(docId) ||
                    seen.contains(docId)
                ) {
                    continue;
                }
                seen.add(docId);
                ContentDocumentLink cdl = new ContentDocumentLink();
                cdl.ContentDocumentId = docId;
                cdl.LinkedEntityId = targetRecordId;
                cdl.ShareType = 'V';
                cdl.Visibility = 'AllUsers';
                toInsert.add(cdl);
            }

            if (!toInsert.isEmpty()) {
                insert toInsert;
            }

            return toInsert.size();
        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            System.debug(
                LoggingLevel.ERROR,
                'linkFilesToRecord Error: ' + e.getMessage()
            );
            throw new AuraHandledException(
                'Error linking files: ' + e.getMessage()
            );
        }
    }

    /**
     * @description Unlinks an Email Correspondence record from a specified object
     * Clears the lookup field for the specified object type
     */
    @AuraEnabled
    public static void unlinkEmailFromRecord(
        Id emailCorrespondenceId,
        String objectType
    ) {
        try {
            if (emailCorrespondenceId == null || String.isBlank(objectType)) {
                throw new AuraHandledException(
                    'Missing required parameters for unlinking email.'
                );
            }

            ProFin__Email_Correspondence__c correspondence = [
                SELECT
                    Id,
                    ProFin__Account__c,
                    ProFin__Contact__c,
                    ProFin__Application__c,
                    ProFin__Claim__c,
                    ProFin__Policy_Operation__c,
                    ProFin__Finance_Consult__c,
                    ProFin__Offer__c,
                    ProFin__Opportunity__c
                FROM ProFin__Email_Correspondence__c
                WHERE Id = :emailCorrespondenceId
                LIMIT 1
            ];

            // Clear the specific lookup based on object type
            if (objectType == 'ProFin__Life_Application__c') {
                correspondence.ProFin__Application__c = null;
            } else if (objectType == 'ProFin__Claim__c') {
                correspondence.ProFin__Claim__c = null;
            } else if (objectType == 'ProFin__Policy_Operation__c') {
                correspondence.ProFin__Policy_Operation__c = null;
            } else if (objectType == 'Contact') {
                correspondence.ProFin__Contact__c = null;
            } else if (objectType == 'Account') {
                correspondence.ProFin__Account__c = null;
            } else if (objectType == 'ProFin__Finance_Consult__c') {
                correspondence.ProFin__Finance_Consult__c = null;
            } else if (objectType == 'ProFin__Offer__c') {
                correspondence.ProFin__Offer__c = null;
            } else if (objectType == 'Opportunity') {
                correspondence.ProFin__Opportunity__c = null;
            }

            update correspondence;
        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            System.debug(
                LoggingLevel.ERROR,
                'unlinkEmailFromRecord Error: ' + e.getMessage()
            );
            throw new AuraHandledException(
                'Error unlinking email: ' + e.getMessage()
            );
        }
    }

    private static void updateAssociatedEmailMessage(
        ProFin__Email_Correspondence__c correspondence,
        Id newAccountId,
        Id newContactId
    ) {
        try {
            String subject = correspondence.ProFin__Subject__c;
            String fromAddress = correspondence.ProFin__From_Address__c;
            Date corrDate = correspondence.ProFin__Date__c;

            if (String.isBlank(subject) || corrDate == null) {
                return;
            }

            Datetime startDate = Datetime.newInstance(
                corrDate.addDays(-1),
                Time.newInstance(0, 0, 0, 0)
            );
            Datetime endDate = Datetime.newInstance(
                corrDate.addDays(1),
                Time.newInstance(23, 59, 59, 0)
            );

            List<EmailMessage> matchingEmails = [
                SELECT Id, RelatedToId
                FROM EmailMessage
                WHERE
                    Subject = :subject
                    AND Incoming = TRUE
                    AND MessageDate >= :startDate
                    AND MessageDate <= :endDate
                LIMIT 1
            ];

            if (matchingEmails.isEmpty() && String.isNotBlank(fromAddress)) {
                matchingEmails = [
                    SELECT Id, RelatedToId
                    FROM EmailMessage
                    WHERE
                        FromAddress = :fromAddress
                        AND Incoming = TRUE
                        AND MessageDate >= :startDate
                        AND MessageDate <= :endDate
                    ORDER BY MessageDate DESC
                    LIMIT 1
                ];
            }

            if (!matchingEmails.isEmpty()) {
                EmailMessage em = matchingEmails[0];
                em.RelatedToId = newAccountId;
                update em;

                if (newContactId != null) {
                    List<EmailMessageRelation> existingRelations = [
                        SELECT Id
                        FROM EmailMessageRelation
                        WHERE
                            EmailMessageId = :em.Id
                            AND RelationType = 'FromAddress'
                        LIMIT 1
                    ];

                    if (existingRelations.isEmpty()) {
                        try {
                            EmailMessageRelation emr = new EmailMessageRelation();
                            emr.EmailMessageId = em.Id;
                            emr.RelationId = newContactId;
                            emr.RelationType = 'FromAddress';
                            insert emr;
                        } catch (Exception e) {
                            System.debug(
                                LoggingLevel.WARN,
                                'Could not create EmailMessageRelation: ' +
                                e.getMessage()
                            );
                        }
                    }
                }
            }
        } catch (Exception e) {
            System.debug(
                LoggingLevel.WARN,
                'Could not update associated EmailMessage: ' + e.getMessage()
            );
        }
    }

    @AuraEnabled
    public static List<RecordSearchResult> searchRecordsForLinking(
        String searchTerm,
        String objectType
    ) {
        List<RecordSearchResult> results = new List<RecordSearchResult>();

        if (String.isBlank(searchTerm) || searchTerm.length() < 2) {
            return results;
        }

        String searchPattern =
            '%' +
            String.escapeSingleQuotes(searchTerm) +
            '%';

        try {
            if (objectType == 'ProFin__Life_Application__c') {
                // Match by offer name OR by the client (Account/household)
                // name OR by the insured person — the team typically
                // remembers the client name rather than the offer's
                // auto-generated record name. Without these extra
                // OR-clauses, searching "שולמית אורבך" returned nothing
                // even when she had multiple offers in the system.
                for (ProFin__Life_Application__c app : [
                    SELECT
                        Id,
                        Name,
                        ProFin__Account__r.Name,
                        ProFin__Insured_person__r.Name,
                        ProFin__Insurance_Company__r.Name
                    FROM ProFin__Life_Application__c
                    WHERE
                        Name LIKE :searchPattern
                        OR ProFin__Account__r.Name LIKE :searchPattern
                        OR ProFin__Insured_person__r.Name LIKE :searchPattern
                    ORDER BY CreatedDate DESC
                    LIMIT 20
                ]) {
                    RecordSearchResult r = new RecordSearchResult();
                    r.recordId = app.Id;
                    r.name = app.Name;
                    // Subtitle layout: Account | Insured | יצרן (Carrier)
                    // The carrier was missing — users picking an Offer
                    // (Life_Application) from the email link picker had no
                    // way to disambiguate two same-named applications across
                    // different insurance companies. Surface it inline.
                    r.subtitle =
                        'Account: ' +
                        (app.ProFin__Account__r?.Name != null
                            ? app.ProFin__Account__r.Name
                            : 'N/A');
                    if (app.ProFin__Insured_person__r?.Name != null) {
                        r.subtitle +=
                            ' | Insured: ' + app.ProFin__Insured_person__r.Name;
                    }
                    if (app.ProFin__Insurance_Company__r?.Name != null) {
                        r.subtitle +=
                            ' | יצרן: ' + app.ProFin__Insurance_Company__r.Name;
                    }
                    results.add(r);
                }
            } else if (objectType == 'ProFin__Claim__c') {
                for (ProFin__Claim__c claim : [
                    SELECT
                        Id,
                        Name,
                        ProFin__Client__r.Name,
                        ProFin__Insured_person__r.Name
                    FROM ProFin__Claim__c
                    WHERE Name LIKE :searchPattern
                    ORDER BY CreatedDate DESC
                    LIMIT 20
                ]) {
                    RecordSearchResult r = new RecordSearchResult();
                    r.recordId = claim.Id;
                    r.name = claim.Name;
                    r.subtitle =
                        'Client: ' +
                        (claim.ProFin__Client__r?.Name != null
                            ? claim.ProFin__Client__r.Name
                            : 'N/A');
                    if (claim.ProFin__Insured_person__r?.Name != null) {
                        r.subtitle +=
                            ' | Insured: ' +
                            claim.ProFin__Insured_person__r.Name;
                    }
                    results.add(r);
                }
            } else if (objectType == 'ProFin__Policy_Operation__c') {
                for (ProFin__Policy_Operation__c po : [
                    SELECT
                        Id,
                        Name,
                        ProFin__Client__r.Name,
                        ProFin__Insured_person__r.Name
                    FROM ProFin__Policy_Operation__c
                    WHERE Name LIKE :searchPattern
                    ORDER BY CreatedDate DESC
                    LIMIT 20
                ]) {
                    RecordSearchResult r = new RecordSearchResult();
                    r.recordId = po.Id;
                    r.name = po.Name;
                    r.subtitle =
                        'Client: ' +
                        (po.ProFin__Client__r?.Name != null
                            ? po.ProFin__Client__r.Name
                            : 'N/A');
                    if (po.ProFin__Insured_person__r?.Name != null) {
                        r.subtitle +=
                            ' | Insured: ' + po.ProFin__Insured_person__r.Name;
                    }
                    results.add(r);
                }
            } else if (objectType == 'Contact') {
                for (Contact c : [
                    SELECT Id, Name, Email, ProFin__National_ID__c, Account.Name
                    FROM Contact
                    WHERE
                        Name LIKE :searchPattern
                        OR Email LIKE :searchPattern
                        OR ProFin__National_ID__c LIKE :searchPattern
                    ORDER BY CreatedDate DESC
                    LIMIT 20
                ]) {
                    RecordSearchResult r = new RecordSearchResult();
                    r.recordId = c.Id;
                    r.name = c.Name;
                    List<String> parts = new List<String>();
                    if (String.isNotBlank(c.ProFin__National_ID__c)) {
                        parts.add('ת"ז ' + c.ProFin__National_ID__c);
                    }
                    if (String.isNotBlank(c.Email)) {
                        parts.add(c.Email);
                    }
                    if (c.Account?.Name != null) {
                        parts.add(c.Account.Name);
                    }
                    r.subtitle = String.join(parts, ' | ');
                    results.add(r);
                }
            } else if (objectType == 'Opportunity') {
                for (Opportunity opp : [
                    SELECT Id, Name, StageName, Account.Name
                    FROM Opportunity
                    WHERE Name LIKE :searchPattern
                    ORDER BY CreatedDate DESC
                    LIMIT 20
                ]) {
                    RecordSearchResult r = new RecordSearchResult();
                    r.recordId = opp.Id;
                    r.name = opp.Name;
                    List<String> parts = new List<String>();
                    if (opp.Account?.Name != null) {
                        parts.add(opp.Account.Name);
                    }
                    if (String.isNotBlank(opp.StageName)) {
                        parts.add(opp.StageName);
                    }
                    r.subtitle = String.join(parts, ' | ');
                    results.add(r);
                }
            }
        } catch (Exception e) {
            System.debug(
                LoggingLevel.ERROR,
                'searchRecordsForLinking Error: ' + e.getMessage()
            );
        }

        return results;
    }

    /**
     * @description Gets all records currently linked to an Email Correspondence record
     */
    @AuraEnabled
    public static List<LinkedRecordWrapper> getEmailLinkedRecords(
        Id emailCorrespondenceId
    ) {
        List<LinkedRecordWrapper> results = new List<LinkedRecordWrapper>();

        if (emailCorrespondenceId == null) {
            return results;
        }

        List<ProFin__Email_Correspondence__c> emails = [
            SELECT
                Id,
                ProFin__Application__c,
                ProFin__Application__r.Name,
                ProFin__Claim__c,
                ProFin__Claim__r.Name,
                ProFin__Policy_Operation__c,
                ProFin__Policy_Operation__r.Name,
                ProFin__Contact__c,
                ProFin__Contact__r.Name,
                ProFin__Account__c,
                ProFin__Account__r.Name,
                ProFin__Finance_Consult__c,
                ProFin__Finance_Consult__r.Name,
                ProFin__Offer__c,
                ProFin__Offer__r.Name,
                ProFin__Opportunity__c,
                ProFin__Opportunity__r.Name
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :emailCorrespondenceId
            LIMIT 1
        ];

        if (emails.isEmpty()) {
            return results;
        }

        ProFin__Email_Correspondence__c ec = emails[0];

        // Application = הצעה (as requested). The primary Application__c
        // surfaces here, plus any additional Offers linked through the
        // Email_Linked_Offer__c junction so multi-Offer emails show all
        // their Offers in the Linked Records pill row.
        Set<Id> emittedOfferIds = new Set<Id>();
        if (ec.ProFin__Application__c != null) {
            LinkedRecordWrapper wrapper = new LinkedRecordWrapper();
            wrapper.recordId = ec.ProFin__Application__c;
            wrapper.name = ec.ProFin__Application__r.Name;
            wrapper.objectType = 'ProFin__Life_Application__c';
            wrapper.objectLabel = 'הצעה';
            results.add(wrapper);
            emittedOfferIds.add(ec.ProFin__Application__c);
        }
        for (ProFin__Email_Linked_Offer__c link : [
            SELECT ProFin__Offer__c, ProFin__Offer__r.Name
            FROM ProFin__Email_Linked_Offer__c
            WHERE ProFin__Email__c = :emailCorrespondenceId
        ]) {
            if (emittedOfferIds.contains(link.ProFin__Offer__c))
                continue;
            LinkedRecordWrapper wrapper = new LinkedRecordWrapper();
            wrapper.recordId = link.ProFin__Offer__c;
            wrapper.name = link.ProFin__Offer__r?.Name;
            wrapper.objectType = 'ProFin__Life_Application__c';
            wrapper.objectLabel = 'הצעה';
            results.add(wrapper);
            emittedOfferIds.add(link.ProFin__Offer__c);
        }

        if (ec.ProFin__Claim__c != null) {
            LinkedRecordWrapper wrapper = new LinkedRecordWrapper();
            wrapper.recordId = ec.ProFin__Claim__c;
            wrapper.name = ec.ProFin__Claim__r.Name;
            wrapper.objectType = 'ProFin__Claim__c';
            wrapper.objectLabel = 'תביעה';
            results.add(wrapper);
        }

        if (ec.ProFin__Policy_Operation__c != null) {
            LinkedRecordWrapper wrapper = new LinkedRecordWrapper();
            wrapper.recordId = ec.ProFin__Policy_Operation__c;
            wrapper.name = ec.ProFin__Policy_Operation__r.Name;
            wrapper.objectType = 'ProFin__Policy_Operation__c';
            wrapper.objectLabel = 'בקשת שירות';
            results.add(wrapper);
        }

        if (ec.ProFin__Contact__c != null) {
            LinkedRecordWrapper wrapper = new LinkedRecordWrapper();
            wrapper.recordId = ec.ProFin__Contact__c;
            wrapper.name = ec.ProFin__Contact__r.Name;
            wrapper.objectType = 'Contact';
            wrapper.objectLabel = 'איש קשר';
            results.add(wrapper);
        }

        if (ec.ProFin__Account__c != null) {
            LinkedRecordWrapper wrapper = new LinkedRecordWrapper();
            wrapper.recordId = ec.ProFin__Account__c;
            wrapper.name = ec.ProFin__Account__r.Name;
            wrapper.objectType = 'Account';
            wrapper.objectLabel = 'חשבון';
            results.add(wrapper);
        }

        if (ec.ProFin__Finance_Consult__c != null) {
            LinkedRecordWrapper wrapper = new LinkedRecordWrapper();
            wrapper.recordId = ec.ProFin__Finance_Consult__c;
            wrapper.name = ec.ProFin__Finance_Consult__r.Name;
            wrapper.objectType = 'ProFin__Finance_Consult__c';
            wrapper.objectLabel = 'ייעוץ פיננסי';
            results.add(wrapper);
        }

        if (ec.ProFin__Offer__c != null) {
            LinkedRecordWrapper wrapper = new LinkedRecordWrapper();
            wrapper.recordId = ec.ProFin__Offer__c;
            wrapper.name = ec.ProFin__Offer__r.Name;
            wrapper.objectType = 'ProFin__Offer__c';
            wrapper.objectLabel = 'הצעת מחיר';
            results.add(wrapper);
        }

        if (ec.ProFin__Opportunity__c != null) {
            LinkedRecordWrapper wrapper = new LinkedRecordWrapper();
            wrapper.recordId = ec.ProFin__Opportunity__c;
            wrapper.name = ec.ProFin__Opportunity__r.Name;
            wrapper.objectType = 'Opportunity';
            wrapper.objectLabel = 'הזדמנות מכירה';
            results.add(wrapper);
        }

        return results;
    }

    // ============ Wrapper Classes ============

    public class EmailDefaults {
        @AuraEnabled
        public Id recordId;
        @AuraEnabled
        public String objectType;
        @AuraEnabled
        public String toAddress;
        @AuraEnabled
        public String recipientName;
        @AuraEnabled
        public String relatedAccountName;
        @AuraEnabled
        public Id relatedAccountId;
        @AuraEnabled
        public String relatedContactName;
        @AuraEnabled
        public Id relatedContactId;
        @AuraEnabled
        public List<FromAddressOption> fromAddresses;
        @AuraEnabled
        public String defaultSubject;
    }

    public class FromAddressOption {
        @AuraEnabled
        public Id orgWideEmailAddressId;
        @AuraEnabled
        public String address;
        @AuraEnabled
        public String displayName;
        @AuraEnabled
        public String label;

        public FromAddressOption(Id oweaId, String addr, String name) {
            this.orgWideEmailAddressId = oweaId;
            this.address = addr;
            this.displayName = name;
            this.label = String.isNotBlank(name)
                ? name + ' <' + addr + '>'
                : addr;
        }
    }

    public class RelatedRecordInfo {
        public Id sourceRecordId;
        public String objectType;
        public Id accountId;
        public Id contactId;
        public Id financeConsultId;
        public Id policyOperationId;
        public Id offerId;
        public Id claimId;
        public Id lifeApplicationId;
        public Id opportunityId;
    }

    public class UnrespondedEmailWrapper {
        @AuraEnabled
        public Id id;
        @AuraEnabled
        public String name;
        @AuraEnabled
        public String subject;
        @AuraEnabled
        public String body;
        @AuraEnabled
        public String bodyPreview;
        @AuraEnabled
        public Datetime emailDate;
        @AuraEnabled
        public Datetime createdDate;
        @AuraEnabled
        public String direction;
        @AuraEnabled
        public Id relatedRecordId;
        @AuraEnabled
        public String relatedRecordName;
        @AuraEnabled
        public String relatedObjectType;
        @AuraEnabled
        public String relatedRecordOwner;
        @AuraEnabled
        public String fromAddress;
        @AuraEnabled
        public String fromName;
        @AuraEnabled
        public String toAddress;
        @AuraEnabled
        public String ccAddress;
        @AuraEnabled
        public Boolean isForwarded;
        @AuraEnabled
        public String originalSender;
        @AuraEnabled
        public Boolean hasAttachment;
        @AuraEnabled
        public List<String> attachmentIds; // Content Document IDs for forwarding
        @AuraEnabled
        public List<String> attachmentNames; // File names matching attachmentIds order
        // Read tracking — populated from ProFin__First_Opened_Date__c /
        // ProFin__First_Opened_By__c on Email_Correspondence__c.
        @AuraEnabled
        public Datetime firstOpenedDate;
        @AuraEnabled
        public String firstOpenedByName;
        @AuraEnabled
        public Boolean isRead;
        // Internal note edited from the pencil action — surfaced below
        // the email row in both inboxes (home page + טיפול שוטף).
        @AuraEnabled
        public String note;
        // New fields for dual link display
        @AuraEnabled
        public Id contactId;
        @AuraEnabled
        public String contactName;
        @AuraEnabled
        public Id primaryObjectId;
        @AuraEnabled
        public String primaryObjectName;
        @AuraEnabled
        public String primaryObjectType;
        @AuraEnabled
        public String primaryObjectApiName;
        @AuraEnabled
        public Boolean isFlagged;
    }

    /**
     * Stamps First_Opened_Date__c / First_Opened_By__c on the email the
     * first time anyone opens it from the Ongoing handling view. The LWC
     * fires this once per expand. Idempotent: if the email already has a
     * first-opener it's a no-op so the original reader stays recorded.
     */
    @AuraEnabled
    public static void markEmailOpened(Id emailCorrespondenceId) {
        if (emailCorrespondenceId == null) {
            return;
        }
        List<ProFin__Email_Correspondence__c> emails = [
            SELECT Id, ProFin__First_Opened_Date__c, ProFin__First_Opened_By__c
            FROM ProFin__Email_Correspondence__c
            WHERE Id = :emailCorrespondenceId
            LIMIT 1
        ];
        if (emails.isEmpty())
            return;
        ProFin__Email_Correspondence__c e = emails[0];
        if (e.ProFin__First_Opened_Date__c != null)
            return;
        e.ProFin__First_Opened_Date__c = Datetime.now();
        e.ProFin__First_Opened_By__c = UserInfo.getUserId();
        update e;
    }

    public class TaskEmailWrapper {
        @AuraEnabled
        public Id id;
        @AuraEnabled
        public String name;
        @AuraEnabled
        public String subject;
        @AuraEnabled
        public String body;
        @AuraEnabled
        public String bodyPreview;
        @AuraEnabled
        public Datetime emailDate;
        @AuraEnabled
        public String fromAddress;
        @AuraEnabled
        public String fromName;
        @AuraEnabled
        public String toAddress;
        @AuraEnabled
        public String ccAddress;
        @AuraEnabled
        public String direction;
        @AuraEnabled
        public Id relatedRecordId;
        @AuraEnabled
        public Boolean hasAttachment;
        @AuraEnabled
        public Datetime firstOpenedDate;
        @AuraEnabled
        public String firstOpenedByName;
        @AuraEnabled
        public Boolean isRead;
        // Dismissal tracking — populated when the user clicks
        // "הסר מהרשימה" on the home-page inbox (unrespondedEmails).
        @AuraEnabled
        public Datetime dismissedDate;
        @AuraEnabled
        public String dismissedByName;
        @AuraEnabled
        public Boolean isDismissed;
        // Internal note edited from the pencil action in "טיפול שוטף".
        @AuraEnabled
        public String note;
        // Number of ContentDocumentLinks on the email — drives the
        // "📎 N" attachment indicator in "טיפול שוטף".
        @AuraEnabled
        public Integer attachmentCount;
        // ContentDocumentIds of the email's attachments — used by the
        // forward flow to pre-populate the attachment list.
        @AuraEnabled
        public List<String> attachmentIds;
        // Flag — marks the email as urgent/flagged (like Outlook flag).
        @AuraEnabled
        public Boolean isFlagged;
    }

    public class RecordSearchResult {
        @AuraEnabled
        public Id recordId;
        @AuraEnabled
        public String name;
        @AuraEnabled
        public String subtitle;
    }

    public class LinkedRecordWrapper {
        @AuraEnabled
        public Id recordId;
        @AuraEnabled
        public String name;
        @AuraEnabled
        public String objectType;
        @AuraEnabled
        public String objectLabel;
    }

    public class RelatedFileWrapper {
        @AuraEnabled
        public Id contentDocumentId;
        @AuraEnabled
        public String title;
        @AuraEnabled
        public String fileExtension;
        @AuraEnabled
        public Integer contentSize;
        @AuraEnabled
        public Id versionId;
        @AuraEnabled
        public String fullName;
        @AuraEnabled
        public String formattedSize;
    }

    public class RelatedContactWrapper {
        @AuraEnabled
        public Id contactId;
        @AuraEnabled
        public String name;
        @AuraEnabled
        public String email;
        @AuraEnabled
        public String firstName;
        @AuraEnabled
        public String lastName;
        @AuraEnabled
        public String title;
        @AuraEnabled
        public String nationalId;
        @AuraEnabled
        public String accountName;
    }

    public class FileSizeInfo {
        @AuraEnabled
        public Id contentDocumentId;
        @AuraEnabled
        public String fileName;
        @AuraEnabled
        public Integer fileSize;
        @AuraEnabled
        public String formattedSize;
    }
}