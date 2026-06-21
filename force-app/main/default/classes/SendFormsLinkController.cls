public with sharing class SendFormsLinkController {
    private static final String FORMS_BASE_URL = 'https://produtivefinance-forms.vercel.app';

    /**
     * Reads the forms slug for this Salesforce org from the Forms Config custom setting.
     * Returns null/blank when no slug is configured — callers surface that as a user-facing error.
     */
    private static String getOrgSlug() {
        Forms_Config__c cfg = Forms_Config__c.getOrgDefaults();
        return (cfg != null) ? cfg.Slug__c : null;
    }

    @AuraEnabled
    public static Map<String, Object> sendMultiChannel(
        String phone,
        String email,
        Boolean viaWhatsapp,
        Boolean viaSms,
        Boolean viaEmail
    ) {
        Map<String, Object> result = new Map<String, Object>();

        String slug = getOrgSlug();

        if (String.isBlank(slug)) {
            result.put('success', false);
            result.put(
                'error',
                'לא הוגדר Slug עבור הסוכנות בהגדרות Forms Config'
            );
            return result;
        }

        String url =
            FORMS_BASE_URL +
            '/a/' +
            EncodingUtil.urlEncode(slug, 'UTF-8');
        List<String> params = new List<String>();
        if (String.isNotBlank(phone)) {
            params.add('phone=' + EncodingUtil.urlEncode(phone, 'UTF-8'));
        }
        if (String.isNotBlank(email)) {
            params.add('email=' + EncodingUtil.urlEncode(email, 'UTF-8'));
        }
        if (!params.isEmpty()) {
            url += '?' + String.join(params, '&');
        }

        List<String> sentChannels = new List<String>();
        List<String> errors = new List<String>();

        // Email
        if (viaEmail == true && String.isNotBlank(email)) {
            try {
                sendEmail(email, '', url);
                sentChannels.add('אימייל');
            } catch (Exception e) {
                errors.add('אימייל: ' + e.getMessage());
            }
        }

        // WhatsApp
        if (viaWhatsapp == true && String.isNotBlank(phone)) {
            sentChannels.add('WhatsApp');
            // WhatsApp link will be opened client-side
        }

        // SMS
        if (viaSms == true && String.isNotBlank(phone)) {
            sentChannels.add('SMS');
            // SMS will be handled client-side or via integration
        }

        result.put('success', true);
        result.put('url', url);
        result.put('sentChannels', String.join(sentChannels, ', '));
        result.put(
            'message',
            'הקישור נשלח בהצלחה דרך: ' + String.join(sentChannels, ', ')
        );
        if (!errors.isEmpty()) {
            result.put('errors', String.join(errors, '; '));
        }
        return result;
    }

    @AuraEnabled
    public static Map<String, Object> sendSigningLink(String contactId) {
        Map<String, Object> result = new Map<String, Object>();

        // Get contact details
        Contact contact = [
            SELECT
                Id,
                FirstName,
                LastName,
                ProFin__National_ID__c,
                MobilePhone,
                Phone,
                Email,
                Birthdate,
                ProFin__Id_Issue_Date__c
            FROM Contact
            WHERE Id = :contactId
            LIMIT 1
        ];

        if (contact == null) {
            result.put('success', false);
            result.put('error', 'לא נמצא איש קשר');
            return result;
        }

        String slug = getOrgSlug();

        if (String.isBlank(slug)) {
            result.put('success', false);
            result.put(
                'error',
                'לא הוגדר Slug עבור הסוכנות בהגדרות Forms Config'
            );
            return result;
        }

        // Build URL with pre-fill params
        String url = buildFormsUrl(slug, contact);

        // Send email
        String recipientEmail = contact.Email;
        if (String.isBlank(recipientEmail)) {
            result.put('success', false);
            result.put('error', 'לאיש הקשר אין כתובת אימייל');
            return result;
        }

        try {
            sendEmail(recipientEmail, contact.FirstName, url, contact.Id);
            result.put('success', true);
            result.put('url', url);
            result.put('message', 'הקישור נשלח בהצלחה ל-' + recipientEmail);
        } catch (Exception e) {
            result.put('success', false);
            result.put('error', 'שגיאה בשליחת המייל: ' + e.getMessage());
        }

        return result;
    }

    @AuraEnabled
    public static String getFormsUrl(String contactId) {
        Contact contact = [
            SELECT
                Id,
                FirstName,
                LastName,
                ProFin__National_ID__c,
                MobilePhone,
                Phone,
                Email,
                Birthdate,
                ProFin__Id_Issue_Date__c
            FROM Contact
            WHERE Id = :contactId
            LIMIT 1
        ];

        String slug = getOrgSlug();

        if (String.isBlank(slug)) {
            return null;
        }

        return buildFormsUrl(slug, contact);
    }

    private static String buildFormsUrl(String slug, Contact contact) {
        String url =
            FORMS_BASE_URL +
            '/a/' +
            EncodingUtil.urlEncode(slug, 'UTF-8');
        List<String> params = new List<String>();

        if (String.isNotBlank(contact.FirstName)) {
            params.add(
                'firstName=' +
                EncodingUtil.urlEncode(contact.FirstName, 'UTF-8')
            );
        }
        if (String.isNotBlank(contact.LastName)) {
            params.add(
                'lastName=' + EncodingUtil.urlEncode(contact.LastName, 'UTF-8')
            );
        }
        if (String.isNotBlank(contact.ProFin__National_ID__c)) {
            params.add(
                'idNumber=' +
                EncodingUtil.urlEncode(contact.ProFin__National_ID__c, 'UTF-8')
            );
        }
        String phone = String.isNotBlank(contact.MobilePhone)
            ? contact.MobilePhone
            : contact.Phone;
        if (String.isNotBlank(phone)) {
            params.add('phone=' + EncodingUtil.urlEncode(phone, 'UTF-8'));
        }
        if (String.isNotBlank(contact.Email)) {
            params.add(
                'email=' + EncodingUtil.urlEncode(contact.Email, 'UTF-8')
            );
        }
        if (contact.Birthdate != null) {
            String bd =
                String.valueOf(contact.Birthdate.day()).leftPad(2, '0') +
                '/' +
                String.valueOf(contact.Birthdate.month()).leftPad(2, '0') +
                '/' +
                String.valueOf(contact.Birthdate.year());
            params.add('birthDate=' + EncodingUtil.urlEncode(bd, 'UTF-8'));
        }
        if (contact.ProFin__Id_Issue_Date__c != null) {
            Date iid = contact.ProFin__Id_Issue_Date__c;
            String idDate =
                String.valueOf(iid.day()).leftPad(2, '0') +
                '/' +
                String.valueOf(iid.month()).leftPad(2, '0') +
                '/' +
                String.valueOf(iid.year());
            params.add(
                'idIssueDate=' + EncodingUtil.urlEncode(idDate, 'UTF-8')
            );
        }

        if (!params.isEmpty()) {
            url += '?' + String.join(params, '&');
        }

        return url;
    }

    private static void sendEmail(
        String toAddress,
        String firstName,
        String formsUrl
    ) {
        sendEmail(toAddress, firstName, formsUrl, null);
    }

    private static void sendEmail(
        String toAddress,
        String firstName,
        String formsUrl,
        String contactId
    ) {
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new List<String>{ toAddress });
        mail.setSubject('הזמנה לחתימה על ייפוי כוח');
        mail.setHtmlBody(
            '<div dir="rtl" style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto; padding: 20px;">' +
                '<h2 style="color: #1a2332;">שלום ' +
                (String.isNotBlank(firstName) ? firstName : '') +
                ',</h2>' +
                '<p style="font-size: 16px; color: #333; line-height: 1.8;">' +
                'הוזמנת לחתום על ייפוי כוח דיגיטלי.<br/>' +
                'לחץ על הכפתור למטה כדי להתחיל בתהליך:</p>' +
                '<div style="text-align: center; margin: 30px 0;">' +
                '<a href="' +
                formsUrl +
                '" style="display: inline-block; padding: 14px 40px; ' +
                'background: #2b7de9; color: #fff; text-decoration: none; border-radius: 8px; ' +
                'font-size: 16px; font-weight: bold;">חתום עכשיו</a></div>' +
                '<p style="font-size: 13px; color: #888;">אם הכפתור לא עובד, ניתן להעתיק את הקישור הבא:<br/>' +
                '<a href="' +
                formsUrl +
                '" style="color: #2b7de9;">' +
                formsUrl +
                '</a></p>' +
                '</div>'
        );
        // setSaveAsActivity(true) requires setTargetObjectId; without it Salesforce throws
        if (String.isNotBlank(contactId)) {
            mail.setTargetObjectId(contactId);
            mail.setSaveAsActivity(true);
        } else {
            mail.setSaveAsActivity(false);
        }
        if (!Test.isRunningTest()) {
            MessagingService.sendEmail(mail);
        }
    }
}