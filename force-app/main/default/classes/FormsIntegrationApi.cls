@RestResource(urlMapping='/lead/submit')
global without sharing class FormsIntegrationApi {
    @HttpPost
    global static void handleSubmission() {
        RestResponse res = RestContext.response;
        res.addHeader('Content-Type', 'application/json');
        res.addHeader('Access-Control-Allow-Origin', '*');

        try {
            String body = RestContext.request.requestBody.toString();
            Map<String, Object> payload = (Map<String, Object>) JSON.deserializeUntyped(
                body
            );

            // Determine if we need to create a new household or use existing
            String existingAccountId = str(payload, 'accountId');
            Id accountId;

            if (String.isNotBlank(existingAccountId)) {
                // Family member - use existing household
                accountId = existingAccountId;
            } else {
                // Primary person - create new Household Account
                Id householdRtId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                    .get('Household')
                    .getRecordTypeId();

                Account household = new Account();
                household.Name = 'משפחת ' + str(payload, 'lastName');
                household.RecordTypeId = householdRtId;
                insert household;
                accountId = household.Id;
            }

            // Create Contact
            Contact c = new Contact();
            c.FirstName = str(payload, 'firstName');
            c.LastName = str(payload, 'lastName');
            c.ProFin__Mobile__c = str(payload, 'phoneNumber');
            c.Email = str(payload, 'email');
            c.ProFin__National_ID__c = str(payload, 'idNumber');
            c.AccountId = accountId;
            c.Birthdate = parseDate(str(payload, 'birthDate'));
            c.ProFin__ID_Issue_Date__c = parseDate(str(payload, 'idIssueDate'));

            // Map ID type from form values to SF picklist values
            String idType = str(payload, 'idType');
            if (String.isNotBlank(idType)) {
                Map<String, String> idTypeMap = new Map<String, String>{
                    'ת.ז' => 'Id',
                    'תעודת זהות' => 'Id',
                    'דרכון' => 'Passport',
                    'תעודת עולה' => 'Other',
                    'אחר' => 'Other'
                };
                String mappedType = idTypeMap.containsKey(idType)
                    ? idTypeMap.get(idType)
                    : 'Id';
                c.ProFin__Id_Type__c = mappedType;
            }

            // Set family relation if provided
            String familyRelation = str(payload, 'familyRelation');
            if (String.isNotBlank(familyRelation)) {
                try {
                    c.put('ProFin__Family_Relation__c', familyRelation);
                } catch (Exception e) {
                    /* field may not exist */
                }
            }

            insert c;

            // Attach signed documents to the Contact
            List<String> fileErrors = new List<String>();
            Savepoint sp = Database.setSavepoint();

            try {
                String maslakaDoc = str(payload, 'maslakaDocument');
                if (String.isNotBlank(maslakaDoc)) {
                    attachFile(c.Id, 'נספח א - מסלקה פנסיונית.pdf', maslakaDoc);
                }

                String harDoc = str(payload, 'harDocument');
                if (String.isNotBlank(harDoc)) {
                    attachFile(c.Id, 'נספח ה - הר הביטוח.pdf', harDoc);
                }

                String policiesDoc = str(payload, 'policiesDocument');
                if (String.isNotBlank(policiesDoc)) {
                    attachFile(c.Id, 'נספח ב - פוליסות ביטוח.pdf', policiesDoc);
                }
            } catch (Exception fileEx) {
                Database.rollback(sp);
                fileErrors.add(fileEx.getMessage());
                attachFileSafe(
                    c.Id,
                    'נספח א - מסלקה פנסיונית.pdf',
                    str(payload, 'maslakaDocument'),
                    fileErrors
                );
                attachFileSafe(
                    c.Id,
                    'נספח ה - הר הביטוח.pdf',
                    str(payload, 'harDocument'),
                    fileErrors
                );
                attachFileSafe(
                    c.Id,
                    'נספח ב - פוליסות ביטוח.pdf',
                    str(payload, 'policiesDocument'),
                    fileErrors
                );
            }

            // Verify files
            Integer fileCount = [
                SELECT COUNT()
                FROM Attachment
                WHERE ParentId = :c.Id
            ];

            // Create Request_Log__c signing records so the signed docs appear under Power of Attorney
            createSigningLogs(c.Id, payload);

            Map<String, Object> result = new Map<String, Object>{
                'success' => true,
                'contactId' => c.Id,
                'accountId' => accountId,
                'recordId' => c.Id,
                'filesAttached' => fileCount,
                'message' => 'איש הקשר נוצר בהצלחה'
            };
            if (!fileErrors.isEmpty()) {
                result.put('fileWarnings', fileErrors);
            }

            res.statusCode = 200;
            res.responseBody = Blob.valueOf(JSON.serialize(result));
        } catch (Exception e) {
            res.statusCode = 500;
            res.responseBody = Blob.valueOf(
                JSON.serialize(
                    new Map<String, Object>{
                        'success' => false,
                        'error' => e.getMessage()
                    }
                )
            );
        }
    }

    private static void attachFile(
        Id parentId,
        String fileName,
        String base64Data
    ) {
        if (base64Data.contains(',')) {
            base64Data = base64Data.substringAfter(',');
        }

        // Use Attachment API to bypass ContentDocumentLink trigger
        Attachment att = new Attachment();
        att.ParentId = parentId;
        att.Name = fileName;
        att.Body = EncodingUtil.base64Decode(base64Data);
        att.ContentType = 'application/pdf';
        insert att;
    }

    private static void attachFileSafe(
        Id parentId,
        String fileName,
        String base64Data,
        List<String> errors
    ) {
        if (String.isBlank(base64Data))
            return;
        try {
            attachFile(parentId, fileName, base64Data);
        } catch (Exception e) {
            errors.add(fileName + ': ' + e.getMessage());
        }
    }

    private static String str(Map<String, Object> m, String key) {
        Object val = m.get(key);
        return val != null ? String.valueOf(val) : '';
    }

    private static Date parseDate(String dateStr) {
        if (String.isBlank(dateStr))
            return null;
        try {
            List<String> parts = dateStr.split('/');
            if (parts.size() == 3) {
                return Date.newInstance(
                    Integer.valueOf(parts[2]),
                    Integer.valueOf(parts[1]),
                    Integer.valueOf(parts[0])
                );
            }
        } catch (Exception e) {
            // ignore parse errors
        }
        return null;
    }

    // Document type → Power_Of_Attorney_Type__c mapping:
    //   maslakaDocument = '3' (נספח א - מסלקה)
    //   harDocument     = '4' (נספח ה - הר הביטוח)
    //   policiesDocument= '2' (נספח ב - פוליסות)
    private static void createSigningLogs(Id contactId, Map<String, Object> payload) {
        try {
            Id rtId = SObjectType.Request_Log__c
                .getRecordTypeInfosByDeveloperName()
                .get('Signing_Documents')
                .getRecordTypeId();

            List<Request_Log__c> logs = new List<Request_Log__c>();
            Date today = Date.today();

            Map<String, String> docToType = new Map<String, String>{
                'maslakaDocument'  => '3',
                'harDocument'      => '4',
                'policiesDocument' => '2'
            };

            for (String docKey : docToType.keySet()) {
                if (String.isNotBlank(str(payload, docKey))) {
                    Request_Log__c log = new Request_Log__c();
                    log.RecordTypeId             = rtId;
                    log.Insured_Person__c        = contactId;
                    log.Signing_Document_Status__c = 'Signed';
                    log.Signature_date__c        = today;
                    log.Power_Of_Attorney_Type__c = docToType.get(docKey);
                    log.Source__c                = 'Forms';
                    logs.add(log);
                }
            }

            if (!logs.isEmpty()) {
                insert logs;
            }
        } catch (Exception e) {
            // Log creation is best-effort; do not fail the main submission
        }
    }
}