global class UniversalInboundEmailHandler implements Messaging.InboundEmailHandler {
    // Updated 2026-04-16: HTML body preservation for inbound emails

    private static final Pattern RECORD_ID_PATTERN = Pattern.compile(
        '([a-zA-Z0-9]{15,18})\\s*$'
    );
    private static final Pattern LEGACY_REF_PATTERN = Pattern.compile(
        '\\[REF:([a-zA-Z0-9]{15,18})\\]'
    );
    private static final Pattern FORWARDED_FROM_PATTERN = Pattern.compile(
        '(?i)From:\\s*(?:[^<]*<)?([a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,})>?'
    );
    private static final Pattern ISRAELI_ID_WITH_PREFIX_PATTERN = Pattern.compile(
        '(?i)(?:ת[\\s."״]?ז\\.?|ID)\\s*:?\\s*([0-9]{8,9})(?![0-9])'
    );
    private static final Pattern ISRAELI_ID_PATTERN = Pattern.compile(
        '(?<![0-9])([0-9]{8,9})(?![0-9])'
    );
    private static final String UNKNOWN_CONTACT_NAME = 'Unknown';

    global Messaging.InboundEmailResult handleInboundEmail(
        Messaging.InboundEmail email,
        Messaging.InboundEnvelope envelope
    ) {
        Messaging.InboundEmailResult result = new Messaging.InboundEmailResult();

        try {
            if (isDuplicate(email)) {
                result.success = true;
                return result;
            }

            RecordMatch match = findRelatedRecord(email);
            RelatedRecordInfo relatedInfo;

            if (match.recordId != null) {
                relatedInfo = getRelatedRecordInfo(match.recordId);
            } else {
                relatedInfo = getUnknownContactInfo();
            }

            String cleanSubject = cleanSubject(email.subject);

            // Check if email has attachments
            Boolean emailHasAttachments = hasAttachments(email);

            Id emailMessageId = createEmailMessage(
                email,
                cleanSubject,
                relatedInfo
            );
            Id correspondenceId = createEmailCorrespondence(
                email,
                cleanSubject,
                relatedInfo,
                emailHasAttachments
            );

            if (emailHasAttachments) {
                handleAttachments(email, emailMessageId, correspondenceId);
            }

            if (emailHasAttachments && String.isNotBlank(email.htmlBody)) {
                updateCidReferences(email, correspondenceId);
            }

            result.success = true;
        } catch (Exception e) {
            System.debug(
                LoggingLevel.ERROR,
                'UniversalInboundEmailHandler Error: ' + e.getMessage()
            );
            System.debug(
                LoggingLevel.ERROR,
                'Stack Trace: ' + e.getStackTraceString()
            );
            result.success = false;
            result.message = 'Error processing email: ' + e.getMessage();
        }

        return result;
    }

    /**
     * @description Updates CID (Content-ID) image references in the email body
     *              to point to Salesforce ContentVersion download URLs.
     *              This fixes broken inline images in the email correspondence view.
     * @param email The original inbound email
     * @param correspondenceId The Email_Correspondence__c record ID
     */
    private void updateCidReferences(
        Messaging.InboundEmail email,
        Id correspondenceId
    ) {
        try {
            // Get the correspondence record body
            ProFin__Email_Correspondence__c corr = [
                SELECT Id, ProFin__Body__c
                FROM ProFin__Email_Correspondence__c
                WHERE Id = :correspondenceId
                LIMIT 1
            ];

            if (
                String.isBlank(corr.ProFin__Body__c) ||
                !corr.ProFin__Body__c.contains('cid:')
            ) {
                return; // No CID references to update
            }

            // Get ContentDocumentLinks for this correspondence
            List<ContentDocumentLink> cdls = [
                SELECT
                    ContentDocumentId,
                    ContentDocument.Title,
                    ContentDocument.LatestPublishedVersionId
                FROM ContentDocumentLink
                WHERE LinkedEntityId = :correspondenceId
            ];

            if (cdls.isEmpty()) {
                return;
            }

            String updatedBody = corr.ProFin__Body__c;

            // Build a map of filename -> download URL
            for (ContentDocumentLink cdl : cdls) {
                String fileName = cdl.ContentDocument.Title;
                Id versionId = cdl.ContentDocument.LatestPublishedVersionId;

                if (versionId == null)
                    continue;

                // Salesforce ContentVersion download URL (works for logged-in users)
                String downloadUrl =
                    '/sfc/servlet.shepherd/version/download/' + versionId;

                // Replace any CID reference that contains this filename
                // CID format: cid:filename@something or cid:ii_xxxxx (Gmail format)
                // We match by filename since that's what we can correlate
                String fileNameNoExt = fileName;
                if (fileName.contains('.')) {
                    fileNameNoExt = fileName.substring(
                        0,
                        fileName.lastIndexOf('.')
                    );
                }

                // Replace cid references containing the filename
                updatedBody = updatedBody.replaceAll(
                    '(?i)src\\s*=\\s*["\']cid:[^"\']*' +
                        Pattern.quote(fileNameNoExt) +
                        '[^"\']*["\']',
                    'src="' + downloadUrl + '"'
                );
            }

            // Only update if changes were made
            if (updatedBody != corr.ProFin__Body__c) {
                corr.ProFin__Body__c = updatedBody;
                update corr;
            }
        } catch (Exception e) {
            System.debug(
                LoggingLevel.WARN,
                'Could not update CID references: ' + e.getMessage()
            );
        }
    }

    private Boolean isDuplicate(Messaging.InboundEmail email) {
        String fromAddr = email.fromAddress?.toLowerCase();
        String subject = cleanSubject(email.subject);
        Datetime windowStart = Datetime.now().addSeconds(-90);

        List<ProFin__Email_Correspondence__c> existing = [
            SELECT Id
            FROM ProFin__Email_Correspondence__c
            WHERE
                ProFin__From_Address__c = :fromAddr
                AND ProFin__Subject__c = :subject
                AND ProFin__Direction__c = 'Inbound'
                AND CreatedDate >= :windowStart
            LIMIT 1
        ];
        return !existing.isEmpty();
    }

    private RecordMatch findRelatedRecord(Messaging.InboundEmail email) {
        RecordMatch match = new RecordMatch();

        // 1. Try to extract record ID from subject
        String recordIdFromSubject = extractRecordId(email.subject);
        if (String.isNotBlank(recordIdFromSubject)) {
            match = matchByRecordId(recordIdFromSubject);
            if (match.recordId != null) {
                match.matchedBy = 'Subject Record ID';
                return match;
            }
        }

        // 2. Try to extract Israeli national ID (8-9 digits) from subject
        String israeliIdFromSubject = extractIsraeliId(email.subject);
        if (String.isNotBlank(israeliIdFromSubject)) {
            match = matchByIsraeliId(israeliIdFromSubject);
            if (match.recordId != null) {
                match.matchedBy = 'Subject Israeli ID';
                return match;
            }
        }

        // 3. Check if forwarded email and extract original sender
        String originalSenderEmail = extractOriginalSenderFromForward(email);
        if (String.isNotBlank(originalSenderEmail)) {
            match = matchByEmailAddress(originalSenderEmail.toLowerCase());
            if (match.recordId != null) {
                match.matchedBy = 'Forwarded Original Sender';
                return match;
            }
        }

        // 4. Fall back to sender's email address
        String fromAddress = email.fromAddress?.toLowerCase();
        if (String.isNotBlank(fromAddress)) {
            match = matchByEmailAddress(fromAddress);
            if (match.recordId != null) {
                match.matchedBy = 'Sender Email';
                return match;
            }
        }

        return match;
    }

    private String extractOriginalSenderFromForward(
        Messaging.InboundEmail email
    ) {
        String body = String.isNotBlank(email.plainTextBody)
            ? email.plainTextBody
            : email.htmlBody;
        if (String.isBlank(body))
            return null;

        Boolean isForwarded =
            body.contains('---------- Forwarded message ---------') ||
            body.contains('-------- Original Message --------') ||
            body.contains('Begin forwarded message:') ||
            (email.subject != null &&
            email.subject.toLowerCase().startsWith('fwd:'));

        if (!isForwarded)
            return null;

        Matcher fromMatcher = FORWARDED_FROM_PATTERN.matcher(body);
        if (fromMatcher.find()) {
            return fromMatcher.group(1);
        }
        return null;
    }

    private String extractRecordId(String subject) {
        if (String.isBlank(subject))
            return null;

        Matcher m = RECORD_ID_PATTERN.matcher(subject.trim());
        if (m.find())
            return m.group(1);

        Matcher legacyMatcher = LEGACY_REF_PATTERN.matcher(subject);
        if (legacyMatcher.find())
            return legacyMatcher.group(1);

        return null;
    }

    private String extractIsraeliId(String subject) {
        if (String.isBlank(subject))
            return null;

        // Prefer matches that explicitly include a "תז" / "ת.ז" / "ID" prefix
        Matcher prefixMatcher = ISRAELI_ID_WITH_PREFIX_PATTERN.matcher(subject);
        if (prefixMatcher.find())
            return prefixMatcher.group(1);

        // Fall back to any standalone 8-9 digit sequence
        Matcher digitMatcher = ISRAELI_ID_PATTERN.matcher(subject);
        if (digitMatcher.find())
            return digitMatcher.group(1);

        return null;
    }

    private RecordMatch matchByIsraeliId(String idNumber) {
        RecordMatch match = new RecordMatch();

        List<Contact> contacts = [
            SELECT Id, AccountId
            FROM Contact
            WHERE National_ID__c = :idNumber OR ID_NoZero__c = :idNumber
            LIMIT 1
        ];
        if (!contacts.isEmpty()) {
            match.recordId = contacts[0].Id;
            match.objectType = 'Contact';
            match.relatedAccountId = contacts[0].AccountId;
        }

        return match;
    }

    private RecordMatch matchByRecordId(String recordIdStr) {
        RecordMatch match = new RecordMatch();

        try {
            Id parsedId = Id.valueOf(recordIdStr);
            String objectType = parsedId.getSObjectType()
                .getDescribe()
                .getName();

            if (objectType == 'Contact') {
                List<Contact> records = [
                    SELECT Id, AccountId
                    FROM Contact
                    WHERE Id = :parsedId
                    LIMIT 1
                ];
                if (!records.isEmpty()) {
                    match.recordId = records[0].Id;
                    match.objectType = 'Contact';
                    match.relatedAccountId = records[0].AccountId;
                }
            } else if (objectType == 'Account') {
                List<Account> records = [
                    SELECT Id
                    FROM Account
                    WHERE Id = :parsedId
                    LIMIT 1
                ];
                if (!records.isEmpty()) {
                    match.recordId = records[0].Id;
                    match.objectType = 'Account';
                }
            } else if (objectType == 'ProFin__Finance_Consult__c') {
                List<ProFin__Finance_Consult__c> records = [
                    SELECT Id, ProFin__Client__c
                    FROM ProFin__Finance_Consult__c
                    WHERE Id = :parsedId
                    LIMIT 1
                ];
                if (!records.isEmpty()) {
                    match.recordId = records[0].Id;
                    match.objectType = 'ProFin__Finance_Consult__c';
                    match.relatedAccountId = records[0].ProFin__Client__c;
                }
            } else if (objectType == 'ProFin__Policy_Operation__c') {
                List<ProFin__Policy_Operation__c> records = [
                    SELECT Id, ProFin__Client__c, ProFin__Insured_person__c
                    FROM ProFin__Policy_Operation__c
                    WHERE Id = :parsedId
                    LIMIT 1
                ];
                if (!records.isEmpty()) {
                    match.recordId = records[0].Id;
                    match.objectType = 'ProFin__Policy_Operation__c';
                    match.relatedAccountId = records[0].ProFin__Client__c;
                    match.relatedContactId = records[0]
                        .ProFin__Insured_person__c;
                }
            } else if (objectType == 'ProFin__Offer__c') {
                List<ProFin__Offer__c> records = [
                    SELECT Id
                    FROM ProFin__Offer__c
                    WHERE Id = :parsedId
                    LIMIT 1
                ];
                if (!records.isEmpty()) {
                    match.recordId = records[0].Id;
                    match.objectType = 'ProFin__Offer__c';
                }
            } else if (objectType == 'ProFin__Claim__c') {
                List<ProFin__Claim__c> records = [
                    SELECT Id, ProFin__Client__c, ProFin__Insured_person__c
                    FROM ProFin__Claim__c
                    WHERE Id = :parsedId
                    LIMIT 1
                ];
                if (!records.isEmpty()) {
                    match.recordId = records[0].Id;
                    match.objectType = 'ProFin__Claim__c';
                    match.relatedAccountId = records[0].ProFin__Client__c;
                    match.relatedContactId = records[0]
                        .ProFin__Insured_person__c;
                }
            } else if (objectType == 'ProFin__Life_Application__c') {
                List<ProFin__Life_Application__c> records = [
                    SELECT Id, ProFin__Account__c, ProFin__Insured_person__c
                    FROM ProFin__Life_Application__c
                    WHERE Id = :parsedId
                    LIMIT 1
                ];
                if (!records.isEmpty()) {
                    match.recordId = records[0].Id;
                    match.objectType = 'ProFin__Life_Application__c';
                    match.relatedAccountId = records[0].ProFin__Account__c;
                    match.relatedContactId = records[0]
                        .ProFin__Insured_person__c;
                }
            }
        } catch (Exception e) {
            System.debug(
                LoggingLevel.WARN,
                'Invalid record ID: ' + recordIdStr
            );
        }

        return match;
    }

    private RecordMatch matchByEmailAddress(String emailAddress) {
        RecordMatch match = new RecordMatch();

        // Check Contact (direct email match)
        List<Contact> contacts = [
            SELECT Id, AccountId
            FROM Contact
            WHERE Email = :emailAddress
            LIMIT 1
        ];
        if (!contacts.isEmpty()) {
            match.recordId = contacts[0].Id;
            match.objectType = 'Contact';
            match.relatedAccountId = contacts[0].AccountId;
            return match;
        }

        // Check Account
        List<Account> accounts = [
            SELECT Id
            FROM Account
            WHERE ProFin__Email__c = :emailAddress
            LIMIT 1
        ];
        if (!accounts.isEmpty()) {
            match.recordId = accounts[0].Id;
            match.objectType = 'Account';
            return match;
        }

        // Check Finance Consult
        List<ProFin__Finance_Consult__c> consults = [
            SELECT Id, ProFin__Client__c
            FROM ProFin__Finance_Consult__c
            WHERE ProFin__Email__c = :emailAddress
            LIMIT 1
        ];
        if (!consults.isEmpty()) {
            match.recordId = consults[0].Id;
            match.objectType = 'ProFin__Finance_Consult__c';
            match.relatedAccountId = consults[0].ProFin__Client__c;
            return match;
        }

        // Check Policy Operation (direct email OR via Insured Person)
        List<ProFin__Policy_Operation__c> policyOps = [
            SELECT Id, ProFin__Client__c, ProFin__Insured_person__c
            FROM ProFin__Policy_Operation__c
            WHERE
                ProFin__Email__c = :emailAddress
                OR ProFin__Insured_person__r.Email = :emailAddress
            LIMIT 1
        ];
        if (!policyOps.isEmpty()) {
            match.recordId = policyOps[0].Id;
            match.objectType = 'ProFin__Policy_Operation__c';
            match.relatedAccountId = policyOps[0].ProFin__Client__c;
            match.relatedContactId = policyOps[0].ProFin__Insured_person__c;
            return match;
        }

        // Check Offer
        List<ProFin__Offer__c> offers = [
            SELECT Id
            FROM ProFin__Offer__c
            WHERE ProFin__Email__c = :emailAddress
            LIMIT 1
        ];
        if (!offers.isEmpty()) {
            match.recordId = offers[0].Id;
            match.objectType = 'ProFin__Offer__c';
            return match;
        }

        // Check Claim (direct email OR via Insured Person)
        List<ProFin__Claim__c> claims = [
            SELECT Id, ProFin__Client__c, ProFin__Insured_person__c
            FROM ProFin__Claim__c
            WHERE
                ProFin__Contact_Email__c = :emailAddress
                OR ProFin__Insured_person__r.Email = :emailAddress
            LIMIT 1
        ];
        if (!claims.isEmpty()) {
            match.recordId = claims[0].Id;
            match.objectType = 'ProFin__Claim__c';
            match.relatedAccountId = claims[0].ProFin__Client__c;
            match.relatedContactId = claims[0].ProFin__Insured_person__c;
            return match;
        }

        // Check Life Application (via Insured Person email)
        List<ProFin__Life_Application__c> apps = [
            SELECT Id, ProFin__Account__c, ProFin__Insured_person__c
            FROM ProFin__Life_Application__c
            WHERE ProFin__Insured_person__r.Email = :emailAddress
            LIMIT 1
        ];
        if (!apps.isEmpty()) {
            match.recordId = apps[0].Id;
            match.objectType = 'ProFin__Life_Application__c';
            match.relatedAccountId = apps[0].ProFin__Account__c;
            match.relatedContactId = apps[0].ProFin__Insured_person__c;
            return match;
        }

        return match;
    }

    private RelatedRecordInfo getRelatedRecordInfo(Id recordId) {
        RelatedRecordInfo info = new RelatedRecordInfo();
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
            info.offerId = recordId;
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
        }

        return info;
    }

    private RelatedRecordInfo getUnknownContactInfo() {
        RelatedRecordInfo info = new RelatedRecordInfo();
        info.objectType = 'Unknown'; // Mark as Unknown so we skip EmailMessageRelation

        List<Contact> unknownContacts = [
            SELECT Id, AccountId
            FROM Contact
            WHERE Name = :UNKNOWN_CONTACT_NAME
            LIMIT 1
        ];
        if (!unknownContacts.isEmpty()) {
            info.contactId = unknownContacts[0].Id;
            info.accountId = unknownContacts[0].AccountId;
        }

        return info;
    }

    private String cleanSubject(String subject) {
        if (String.isBlank(subject))
            return 'No Subject';

        String cleaned = subject;
        cleaned = cleaned.replaceAll('\\s+[a-zA-Z0-9]{15,18}\\s*$', '').trim();
        cleaned = cleaned.replaceAll('\\s*\\[REF:[a-zA-Z0-9]{15,18}\\]\\s*', '')
            .trim();
        cleaned = cleaned.replaceAll('[a-zA-Z0-9]{15,18}\\s+Sandbox:\\s*', '')
            .trim();

        Boolean hadRePrefix =
            cleaned.toLowerCase().startsWith('re:') ||
            cleaned.replaceAll('(?i)^(re:\\s*)+', '').length() <
            cleaned.length();
        Boolean hadFwdPrefix = cleaned.toLowerCase().startsWith('fwd:');

        cleaned = cleaned.replaceAll('(?i)\\b(re|fwd):\\s*', '').trim();

        if (hadFwdPrefix) {
            cleaned = 'Fwd: ' + cleaned;
        } else if (hadRePrefix) {
            cleaned = 'Re: ' + cleaned;
        }

        cleaned = cleaned.replaceAll('\\s{2,}', ' ').trim();
        return String.isBlank(cleaned) ? 'No Subject' : cleaned;
    }

    private Id createEmailMessage(
        Messaging.InboundEmail email,
        String cleanSubject,
        RelatedRecordInfo relatedInfo
    ) {
        EmailMessage em = new EmailMessage();
        em.Subject = cleanSubject;

        // Sanitize FromAddress - extract just the email if it contains name + email format
        String fromAddr = email.fromAddress;
        if (String.isNotBlank(fromAddr)) {
            // Check if format is "Name <email@domain.com>" and extract just the email
            Pattern emailPattern = Pattern.compile('<([^>]+)>');
            Matcher matcher = emailPattern.matcher(fromAddr);
            if (matcher.find()) {
                fromAddr = matcher.group(1);
            }
            // Remove any remaining angle brackets or quotes
            fromAddr = fromAddr.replaceAll('[<>"\']', '').trim();
        }

        em.FromAddress = fromAddr;
        em.FromName = email.fromName;
        em.MessageDate = Datetime.now();
        em.Status = '0';
        em.Incoming = true;

        if (email.toAddresses != null && !email.toAddresses.isEmpty()) {
            em.ToAddress = String.join(email.toAddresses, '; ');
        }
        if (email.ccAddresses != null && !email.ccAddresses.isEmpty()) {
            em.CcAddress = String.join(email.ccAddresses, '; ');
        }

        if (String.isNotBlank(email.htmlBody)) {
            em.HtmlBody = email.htmlBody.length() > 131000
                ? email.htmlBody.substring(0, 131000) +
                  '...[truncated]</body></html>'
                : email.htmlBody;
            em.TextBody = String.isNotBlank(email.plainTextBody) &&
                email.plainTextBody.length() > 131000
                ? email.plainTextBody.substring(0, 131000) +
                  '\n\n[Content truncated]'
                : email.plainTextBody;
        } else if (String.isNotBlank(email.plainTextBody)) {
            String truncatedText = email.plainTextBody.length() > 131000
                ? email.plainTextBody.substring(0, 131000) +
                  '\n\n[Content truncated]'
                : email.plainTextBody;
            em.TextBody = truncatedText;
            em.HtmlBody = truncatedText.replace('\n', '<br/>');
        }

        if (relatedInfo.accountId != null) {
            em.RelatedToId = relatedInfo.accountId;
        }

        insert em;

        // Only create EmailMessageRelation if we have a real contact (not Unknown)
        // and that contact is not the "Unknown" placeholder
        if (
            relatedInfo.contactId != null &&
            relatedInfo.objectType != 'Unknown'
        ) {
            try {
                EmailMessageRelation emr = new EmailMessageRelation();
                emr.EmailMessageId = em.Id;
                emr.RelationId = relatedInfo.contactId;
                emr.RelationType = 'FromAddress';
                insert emr;
            } catch (Exception e) {
                // Log but don't fail - EmailMessageRelation is optional
                System.debug(
                    LoggingLevel.WARN,
                    'Could not create EmailMessageRelation: ' + e.getMessage()
                );
            }
        }

        return em.Id;
    }

    private Id createEmailCorrespondence(
        Messaging.InboundEmail email,
        String cleanSubject,
        RelatedRecordInfo relatedInfo,
        Boolean emailHasAttachments
    ) {
        ProFin__Email_Correspondence__c correspondence = new ProFin__Email_Correspondence__c();
        correspondence.ProFin__Subject__c = cleanSubject;
        correspondence.ProFin__Date__c = Date.today();
        correspondence.ProFin__Direction__c = 'Inbound';

        // UPDATED: Preserve HTML body formatting instead of stripping it
        correspondence.ProFin__Body__c = buildBody(email);

        // Set Files_Attached__c flag based on whether email has attachments
        correspondence.ProFin__Files_Attached__c = emailHasAttachments;

        // Sender/recipient attribution: always use the envelope (header)
        // values — they reflect WHO actually sent THIS email, not whoever
        // started a quoted thread underneath. The previous logic walked
        // into the forwarded body block and lifted the deepest "From:"
        // header, which made replies-to-forwards look like they came from
        // the original author instead of the person who hit Send. We now
        // ignore the body block for attribution.
        correspondence.ProFin__From_Address__c = email.fromAddress;
        correspondence.ProFin__From_Name__c = email.fromName;
        if (email.toAddresses != null && !email.toAddresses.isEmpty()) {
            correspondence.ProFin__To_Address__c = String.join(
                email.toAddresses,
                '; '
            );
        }

        // Set CC Address from the email's CC addresses
        if (email.ccAddresses != null && !email.ccAddresses.isEmpty()) {
            correspondence.ProFin__CC_Address__c = String.join(
                email.ccAddresses,
                '; '
            );
        }

        // Note: Messaging.InboundEmail does not expose BCC addresses directly
        // (BCC is stripped by email protocol before delivery). However, some
        // email systems include an X-Original-To or Envelope-To header.
        // The BCC field will be populated when emails are sent outbound via
        // our sendEmail method. For inbound, BCC is inherently unavailable.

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

        insert correspondence;
        return correspondence.Id;
    }

    /**
     * @description Extracts original sender/recipient info from forwarded email headers.
     *              Parses the LAST (innermost) forward header block to get the original email details.
     * @param email The inbound email
     * @return ForwardedEmailInfo containing parsed header details
     */
    private ForwardedEmailInfo extractForwardedEmailInfo(
        Messaging.InboundEmail email
    ) {
        ForwardedEmailInfo info = new ForwardedEmailInfo();

        String body = String.isNotBlank(email.plainTextBody)
            ? email.plainTextBody
            : email.htmlBody;

        if (String.isBlank(body)) {
            return info;
        }

        // Check if this is a forwarded email
        String gmailForward = '---------- Forwarded message ---------';
        String outlookForward = '-------- Original Message --------';
        String appleForward = 'Begin forwarded message:';
        String hebrewForward = '---------- הודעה מועברת ---------';

        Boolean hasGmailForward = body.contains(gmailForward);
        Boolean hasOutlookForward = body.contains(outlookForward);
        Boolean hasAppleForward = body.contains(appleForward);
        Boolean hasHebrewForward = body.contains(hebrewForward);
        Boolean hasFwdSubject =
            email.subject != null &&
            (email.subject.toLowerCase().startsWith('fwd:') ||
            email.subject.toLowerCase().startsWith('fw:'));

        if (
            !hasGmailForward &&
            !hasOutlookForward &&
            !hasAppleForward &&
            !hasHebrewForward &&
            !hasFwdSubject
        ) {
            return info;
        }

        info.isForwarded = true;

        // Find the LAST (innermost) forward marker - this is the original email
        // Check Hebrew first since that's what our system generates
        String forwardMarker = hebrewForward;
        Integer lastForwardPos = body.lastIndexOf(hebrewForward);

        if (lastForwardPos < 0) {
            lastForwardPos = body.lastIndexOf(gmailForward);
            forwardMarker = gmailForward;
        }
        if (lastForwardPos < 0) {
            lastForwardPos = body.lastIndexOf(outlookForward);
            forwardMarker = outlookForward;
        }
        if (lastForwardPos < 0) {
            lastForwardPos = body.lastIndexOf(appleForward);
            forwardMarker = appleForward;
        }

        if (lastForwardPos < 0) {
            return info;
        }

        // Extract the header block after the last forward marker
        String afterForward = body.substring(
            lastForwardPos + forwardMarker.length()
        );

        // Find where the header block ends (blank line indicates start of body)
        Integer blankLinePos = afterForward.indexOf('\n\n');
        if (blankLinePos < 0) {
            blankLinePos = afterForward.indexOf('\r\n\r\n');
        }

        String headerBlock;
        if (blankLinePos > 0) {
            headerBlock = afterForward.substring(0, blankLinePos);
        } else {
            // Take first 500 chars as header block if no blank line found
            headerBlock = afterForward.length() > 500
                ? afterForward.substring(0, 500)
                : afterForward;
        }

        // Parse the header lines
        info = parseForwardHeaders(headerBlock, info);

        return info;
    }

    /**
     * @description Parses individual header lines from a forwarded email header block
     * @param headerBlock The raw header text
     * @param info The ForwardedEmailInfo to populate
     * @return Updated ForwardedEmailInfo
     */
    private ForwardedEmailInfo parseForwardHeaders(
        String headerBlock,
        ForwardedEmailInfo info
    ) {
        if (String.isBlank(headerBlock)) {
            return info;
        }

        // Strip HTML tags for easier parsing
        String cleanedBlock = headerBlock;
        cleanedBlock = cleanedBlock.replaceAll('<strong>', '');
        cleanedBlock = cleanedBlock.replaceAll('</strong>', '');
        cleanedBlock = cleanedBlock.replaceAll('<br/>', '\n');
        cleanedBlock = cleanedBlock.replaceAll('<br>', '\n');
        cleanedBlock = cleanedBlock.replaceAll('&lt;', '<');
        cleanedBlock = cleanedBlock.replaceAll('&gt;', '>');
        cleanedBlock = cleanedBlock.replaceAll('&amp;', '&');

        List<String> lines = cleanedBlock.split('\n');
        String currentHeader = '';
        String currentValue = '';

        for (String line : lines) {
            String trimmed = line.trim();

            // Check if this is a new header line (English or Hebrew)
            if (trimmed.startsWith('From:') || trimmed.startsWith('מאת:')) {
                currentHeader = 'From';
                Integer colonPos = trimmed.indexOf(':');
                currentValue = trimmed.substring(colonPos + 1).trim();
            } else if (trimmed.startsWith('To:') || trimmed.startsWith('אל:')) {
                // Save previous From header if we had one
                if (
                    currentHeader == 'From' && String.isNotBlank(currentValue)
                ) {
                    parseFromLine(currentValue, info);
                }
                currentHeader = 'To';
                Integer colonPos = trimmed.indexOf(':');
                currentValue = trimmed.substring(colonPos + 1).trim();
            } else if (
                trimmed.startsWith('Date:') ||
                trimmed.startsWith('תאריך:') ||
                trimmed.startsWith('Subject:') ||
                trimmed.startsWith('נושא:') ||
                trimmed.startsWith('Cc:') ||
                trimmed.startsWith('העתק:')
            ) {
                // Save previous header
                if (
                    currentHeader == 'From' && String.isNotBlank(currentValue)
                ) {
                    parseFromLine(currentValue, info);
                } else if (
                    currentHeader == 'To' && String.isNotBlank(currentValue)
                ) {
                    parseToLine(currentValue, info);
                }
                currentHeader = '';
                currentValue = '';
            } else if (
                String.isNotBlank(currentHeader) && String.isNotBlank(trimmed)
            ) {
                // Continuation of multi-line header
                currentValue += ' ' + trimmed;
            }
        }

        // Process the last header
        if (currentHeader == 'From' && String.isNotBlank(currentValue)) {
            parseFromLine(currentValue, info);
        } else if (currentHeader == 'To' && String.isNotBlank(currentValue)) {
            parseToLine(currentValue, info);
        }

        return info;
    }

    /**
     * @description Parses a From: header line to extract name and email
     * @param fromLine The From header value (e.g., "John Doe <john@example.com>")
     * @param info The ForwardedEmailInfo to populate
     */
    private void parseFromLine(String fromLine, ForwardedEmailInfo info) {
        if (String.isBlank(fromLine)) {
            return;
        }

        // Pattern: "Name <email@domain.com>" or just "email@domain.com"
        Pattern emailPattern = Pattern.compile('<([^>]+)>');
        Matcher matcher = emailPattern.matcher(fromLine);

        if (matcher.find()) {
            // Has angle brackets - extract email and name separately
            String extracted = matcher.group(1).trim();
            // Strip mailto: prefix (Outlook: <mailto:user@domain.com>)
            if (extracted.toLowerCase().startsWith('mailto:')) {
                extracted = extracted.substring(7);
            }
            // Handle nested format: user@domain<mailto:user@domain> — extract only the email
            Pattern cleanEmail = Pattern.compile(
                '([a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,})'
            );
            Matcher cleanMatcher = cleanEmail.matcher(extracted);
            if (cleanMatcher.find()) {
                extracted = cleanMatcher.group(1).trim();
            }
            info.originalFromAddress = extracted;
            String namePart = fromLine.substring(0, fromLine.indexOf('<'))
                .trim();
            // Remove quotes if present
            namePart = namePart.replaceAll('^["\']|["\']$', '').trim();
            // Ignore name part if it's identical to the address (Outlook artifact)
            if (
                String.isNotBlank(namePart) &&
                namePart != info.originalFromAddress
            ) {
                info.originalFromName = namePart;
            }
        } else {
            // No angle brackets - entire value is likely just email
            // Check if it's a valid email pattern
            Pattern simpleEmail = Pattern.compile(
                '([a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,})'
            );
            Matcher emailMatcher = simpleEmail.matcher(fromLine);
            if (emailMatcher.find()) {
                info.originalFromAddress = emailMatcher.group(1).trim();
            }
        }
    }

    /**
     * @description Parses a To: header line to extract email address
     * @param toLine The To header value
     * @param info The ForwardedEmailInfo to populate
     */
    private void parseToLine(String toLine, ForwardedEmailInfo info) {
        if (String.isBlank(toLine)) {
            return;
        }

        // Pattern: "Name <email@domain.com>" or just "email@domain.com"
        Pattern emailPattern = Pattern.compile('<([^>]+)>');
        Matcher matcher = emailPattern.matcher(toLine);

        if (matcher.find()) {
            info.originalToAddress = matcher.group(1).trim();
        } else {
            // No angle brackets - extract email directly
            Pattern simpleEmail = Pattern.compile(
                '([a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,})'
            );
            Matcher emailMatcher = simpleEmail.matcher(toLine);
            if (emailMatcher.find()) {
                info.originalToAddress = emailMatcher.group(1).trim();
            }
        }
    }

    /**
     * @description Builds the body for Email_Correspondence__c
     *              UPDATED: Preserve HTML formatting for better display
     * @param email The inbound email
     * @return The processed body string
     */
    private String buildBody(Messaging.InboundEmail email) {
        String body;

        // Prefer HTML body to preserve formatting (bold, italic, etc.)
        if (String.isNotBlank(email.htmlBody)) {
            body = sanitizeHtml(email.htmlBody);
        } else if (String.isNotBlank(email.plainTextBody)) {
            // Convert plain text to HTML for consistent display
            body = email.plainTextBody.trim();
            // Convert newlines to <br> for HTML display
            body = body.replace('\r\n', '<br/>').replace('\n', '<br/>');
        } else {
            body = '';
        }

        // Truncate if needed (Long Text Area limit is 131,072 characters)
        if (body.length() > 131000) {
            // Try to truncate at a sensible point
            body =
                body.substring(0, 131000) +
                '<br/><br/>[...earlier messages truncated...]';
        }

        return body;
    }

    /**
     * @description Sanitizes HTML while preserving formatting
     *              Removes scripts, styles, and dangerous content but keeps formatting tags
     * @param html The raw HTML
     * @return Sanitized HTML
     */
    private String sanitizeHtml(String html) {
        if (String.isBlank(html)) {
            return '';
        }

        // Truncate before regex operations to prevent 'Regex too complicated'
        // on very long forwarded email chains (Salesforce limit ~131K chars).
        final Integer MAX_SANITIZE_LEN = 100000;
        if (html.length() > MAX_SANITIZE_LEN) {
            html = html.substring(0, MAX_SANITIZE_LEN);
        }

        String cleaned = html;

        // Remove script tags and content
        cleaned = cleaned.replaceAll('(?i)<script[^>]*>.*?</script>', '');

        // Remove style tags and content
        cleaned = cleaned.replaceAll('(?i)<style[^>]*>.*?</style>', '');

        // Remove head tag and content
        cleaned = cleaned.replaceAll('(?i)<head[^>]*>.*?</head>', '');

        // Remove HTML comments
        cleaned = cleaned.replaceAll('<!--.*?-->', '');

        // Remove onclick, onload, and other event handlers
        cleaned = cleaned.replaceAll(
            '(?i)\\s+on\\w+\\s*=\\s*["\'][^"\']*["\']',
            ''
        );

        // Remove javascript: href
        cleaned = cleaned.replaceAll(
            '(?i)href\\s*=\\s*["\']javascript:[^"\']*["\']',
            'href=""'
        );

        // Extract body content using string operations (avoids greedy regex on large inputs)
        String lc = cleaned.toLowerCase();
        Integer bodyOpenIdx = lc.indexOf('<body');
        if (bodyOpenIdx >= 0) {
            Integer bodyTagEnd = cleaned.indexOf('>', bodyOpenIdx);
            Integer bodyCloseIdx = lc.lastIndexOf('</body>');
            if (bodyTagEnd >= 0 && bodyCloseIdx > bodyTagEnd) {
                cleaned = cleaned.substring(bodyTagEnd + 1, bodyCloseIdx);
            }
        }

        // Remove html, body, doctype tags
        cleaned = cleaned.replaceAll('(?i)<!DOCTYPE[^>]*>', '');
        cleaned = cleaned.replaceAll('(?i)</?html[^>]*>', '');
        cleaned = cleaned.replaceAll('(?i)</?body[^>]*>', '');

        // Clean up extra whitespace while preserving single breaks
        cleaned = cleaned.replaceAll('[\r\n]+', '\n');
        cleaned = cleaned.replaceAll('\n\\s*\n', '<br/><br/>');
        cleaned = cleaned.trim();

        return cleaned;
    }

    private Boolean hasAttachments(Messaging.InboundEmail email) {
        return (email.binaryAttachments != null &&
            !email.binaryAttachments.isEmpty()) ||
            (email.textAttachments != null && !email.textAttachments.isEmpty());
    }

    private void handleAttachments(
        Messaging.InboundEmail email,
        Id emailMessageId,
        Id correspondenceId
    ) {
        List<ContentVersion> contentVersions = new List<ContentVersion>();

        if (email.binaryAttachments != null) {
            for (
                Messaging.InboundEmail.BinaryAttachment att : email.binaryAttachments
            ) {
                ContentVersion cv = new ContentVersion();
                cv.Title = att.fileName;
                cv.PathOnClient = att.fileName;
                cv.VersionData = att.body;
                contentVersions.add(cv);
            }
        }

        if (email.textAttachments != null) {
            for (
                Messaging.InboundEmail.TextAttachment att : email.textAttachments
            ) {
                ContentVersion cv = new ContentVersion();
                cv.Title = att.fileName;
                cv.PathOnClient = att.fileName;
                cv.VersionData = Blob.valueOf(att.body);
                contentVersions.add(cv);
            }
        }

        if (!contentVersions.isEmpty()) {
            insert contentVersions;

            Set<Id> cvIds = new Set<Id>();
            for (ContentVersion cv : contentVersions)
                cvIds.add(cv.Id);

            List<ContentVersion> insertedCVs = [
                SELECT ContentDocumentId
                FROM ContentVersion
                WHERE Id IN :cvIds
            ];

            List<ContentDocumentLink> links = new List<ContentDocumentLink>();
            for (ContentVersion cv : insertedCVs) {
                if (emailMessageId != null) {
                    ContentDocumentLink cdl1 = new ContentDocumentLink();
                    cdl1.ContentDocumentId = cv.ContentDocumentId;
                    cdl1.LinkedEntityId = emailMessageId;
                    cdl1.ShareType = 'V';
                    cdl1.Visibility = 'AllUsers';
                    links.add(cdl1);
                }
                if (correspondenceId != null) {
                    ContentDocumentLink cdl2 = new ContentDocumentLink();
                    cdl2.ContentDocumentId = cv.ContentDocumentId;
                    cdl2.LinkedEntityId = correspondenceId;
                    cdl2.ShareType = 'V';
                    cdl2.Visibility = 'AllUsers';
                    links.add(cdl2);
                }
            }
            insert links;
        }
    }

    // ============ Inner Classes ============

    public class RecordMatch {
        public Id recordId;
        public String objectType;
        public Id relatedAccountId;
        public Id relatedContactId;
        public String matchedBy;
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
    }

    /**
     * @description Holds parsed information from a forwarded email's header block
     */
    public class ForwardedEmailInfo {
        public Boolean isForwarded = false;
        public String originalFromAddress;
        public String originalFromName;
        public String originalToAddress;
    }
}