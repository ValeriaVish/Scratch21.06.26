public without sharing class PdfFlattenQueueable implements Queueable, Database.AllowsCallouts {
    @TestVisible
    private static final Integer MAX_PDF_BYTES = 10000000;

    // Belt-and-suspenders recursion guard. ReasonForChange='FLATTENED_PDF' on the
    // inserted flattened version is the primary guard, but the ReasonForChange
    // field is historically only honored on UPDATE (version > 1) and may be
    // silently dropped on first INSERT. This Set tracks IDs we have produced in
    // the current transaction so the post-insert trigger refire is a no-op.
    public static Set<Id> processedInTx = new Set<Id>();

    // sObject API names (unqualified) of parents whose PDFs we rasterize.
    // Matched via endsWith so it works whether the org returns the namespaced
    // name (ProFin__Load_Identifier__c) or the bare name (Load_Identifier__c).
    @TestVisible
    private static final Set<String> ALLOWED_PARENT_OBJECTS = new Set<String>{
        'Load_Identifier__c',
        'Life_Policy__c',
        'Elementary_Policy__c',
        'Mortgage_Document__c',
        'Application__c',
        'Offer__c',
        'Contact',
        'Account'
    };

    @TestVisible
    private static Boolean isAllowedParent(Id parentId) {
        if (parentId == null) {
            return false;
        }
        String parentName = parentId.getSObjectType().getDescribe().getName();
        for (String allowed : ALLOWED_PARENT_OBJECTS) {
            if (parentName == allowed || parentName.endsWith('__' + allowed)) {
                return true;
            }
        }
        return false;
    }

    private List<Id> contentVersionIds;

    public PdfFlattenQueueable(List<Id> contentVersionIds) {
        this.contentVersionIds = contentVersionIds;
    }

    public void execute(QueueableContext context) {
        List<ContentVersion> meta = [
            SELECT
                Id,
                ContentDocumentId,
                Title,
                PathOnClient,
                Description,
                ContentSize,
                CreatedById,
                FirstPublishLocationId
            FROM ContentVersion
            WHERE Id IN :contentVersionIds
        ];

        List<Id> processable = new List<Id>();
        for (ContentVersion cv : meta) {
            if (!isAllowedParent(cv.FirstPublishLocationId)) {
                continue;
            }
            if (cv.ContentSize == null || cv.ContentSize <= MAX_PDF_BYTES) {
                processable.add(cv.Id);
            } else {
                notifyFileTooLarge(cv);
            }
        }
        if (processable.isEmpty()) {
            return;
        }

        Map<Id, ContentVersion> fullById = new Map<Id, ContentVersion>(
            [
                SELECT
                    Id,
                    ContentDocumentId,
                    Title,
                    PathOnClient,
                    Description,
                    VersionData,
                    CreatedById
                FROM ContentVersion
                WHERE Id IN :processable
            ]
        );

        for (ContentVersion cv : fullById.values()) {
            try {
                Blob flattened = PdfFlattenService.flattenPdf(
                    cv.VersionData,
                    cv.Title + '.pdf'
                );

                ContentVersion flatCv = new ContentVersion();
                flatCv.ContentDocumentId = cv.ContentDocumentId;
                flatCv.Title = cv.Title;
                flatCv.PathOnClient = cv.PathOnClient;
                flatCv.Description = cv.Description;
                flatCv.VersionData = flattened;
                flatCv.ReasonForChange = 'FLATTENED_PDF';
                insert flatCv;
                processedInTx.add(flatCv.Id);
            } catch (Exception e) {
                String detail =
                    'PdfFlattenQueueable: failed for "' +
                    cv.Title +
                    '" (' +
                    cv.Id +
                    ') | type=' +
                    e.getTypeName() +
                    ' | msg=' +
                    e.getMessage();
                System.debug(LoggingLevel.ERROR, detail);
                notifyFlattenFailed(cv, e.getMessage());
            }
        }
    }

    private static void notifyFlattenFailed(ContentVersion cv, String reason) {
        try {
            NotificationPublisher pub = new NotificationPublisher(
                'PDF_Flatten_Failed'
            );
            String body =
                'הקובץ "' +
                cv.Title +
                '" לא עובד בהצלחה. ' +
                'אם בוצעו שינויים בקובץ לפני ההעלאה, הם לא יופיעו בתצוגה של Salesforce. ' +
                'סיבה: ' +
                (reason == null ? '' : reason);
            // Target the file so the click navigates the user to it.
            pub.publishNotification(
                body,
                cv.ContentDocumentId,
                null,
                cv.CreatedById
            );
        } catch (Exception e) {
            // NotificationPublisher constructor throws if the type isn't deployed.
            // Log only — a notification-publish failure must NOT propagate up
            // and tank the rest of the batch.
            System.debug(
                LoggingLevel.ERROR,
                'notifyFlattenFailed: ' + e.getMessage()
            );
        }
    }

    private static void notifyFileTooLarge(ContentVersion cv) {
        try {
            List<CustomNotificationType> notifTypes = [
                SELECT Id
                FROM CustomNotificationType
                WHERE DeveloperName = 'PDF_Too_Large'
                LIMIT 1
            ];
            if (notifTypes.isEmpty()) {
                return;
            }
            Messaging.CustomNotification notif = new Messaging.CustomNotification();
            notif.setNotificationTypeId(notifTypes[0].Id);
            notif.setTargetId(cv.ContentDocumentId);
            notif.setTitle('הקובץ גדול מדי לעיבוד');
            notif.setBody(
                'הקובץ "' +
                    cv.Title +
                    '" גדול מדי (מעל 10MB). ' +
                    'אם בוצעו שינויים בקובץ לפני ההעלאה, הם לא יופיעו בתצוגה של Salesforce.'
            );
            notif.send(new Set<String>{ cv.CreatedById });
        } catch (Exception e) {
            System.debug(
                LoggingLevel.WARN,
                'notifyFileTooLarge: ' + e.getMessage()
            );
        }
    }
}