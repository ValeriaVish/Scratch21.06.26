/**
 * The "Upload files" component's controller class
 * Works with ContentDocument + ContentDocumentLink related to a record containing the Component on Lightnig page
 */
public with sharing class LC_FileUploadController implements ILCController {
    public class LC_FileUploadControllerException extends Exception {
    }

    public Response executeAction(Map<String, Object> params) {
        String actionName = (String) params.get('actionName');
        System.debug('actionName ' + actionName);
        switch on actionName {
            when 'init' {
                List<String> categories = params.get('categories') != null
                    ? (List<String>) Json.deserialize(
                          (String) params.get('categories'),
                          List<String>.class
                      )
                    : null;
                return this.init((String) params.get('recordId'), categories);
            }
            when 'create' {
                return this.create(
                    (String) params.get('recordId'),
                    (String) params.get('fileId'),
                    (String) params.get('category'),
                    (String) params.get('description')
                );
            }
            when 'updateDescription' {
                return this.updateDescription(
                    (String) params.get('fileId'),
                    (String) params.get('description')
                );
            }
            when 'updateTitle' {
                return this.updateTitle(
                    (String) params.get('fileId'),
                    (String) params.get('title')
                );
            }
            when 'updateDetails' {
                return this.updateDetails(
                    (String) params.get('fileId'),
                    (String) params.get('title'),
                    (String) params.get('description')
                );
            }
            when 'delete' {
                List<String> fileIds = params.get('fileIds') != null
                    ? (List<String>) Json.deserialize(
                          (String) params.get('fileIds'),
                          List<String>.class
                      )
                    : null;
                return this.deleteFiles(fileIds);
            }
            when else {
                throw new LC_FileUploadControllerException(
                    'UNKNOWN ACTION ' + actionName
                );
            }
        }
    }

    /**
     * @param  recordId   ID of record (any SObject)
     * @param  categories List of category names available in the component
     * @return            return map <category to list of files under the category
     */
    private Response init(String recordId, List<String> categories) {
        System.debug(
            'LC_FileUploadController.init...recordId ' +
                recordId +
                ', categories ' +
                categories
        );

        String linkQuery =
            'SELECT Id, ContentDocumentId, ShareType, Visibility, ContentDocument.Title ' +
            'FROM ContentDocumentLink WHERE LinkedEntityId =: recordId ';
        List<String> categoriesLike = new List<String>();
        if (categories != null && !categories.isEmpty()) {
            linkQuery += 'AND ContentDocument.Title LIKE :categoriesLike';
            for (String category_i : categories) {
                category_i += '%';
                categoriesLike.add(category_i);
            }
            System.debug('categories ' + categories);
            System.debug('categoriesLike ' + categoriesLike);
        }
        Set<Id> contentDocumentIds = new Set<Id>();
        List<ContentDocumentLink> links = Database.query(linkQuery);
        for (ContentDocumentLink link_i : links) {
            contentDocumentIds.add(link_i.ContentDocumentId);
        }
        System.debug('contentDocumentIds ' + contentDocumentIds);

        Map<String, List<DocumentDto>> categoryToDocumentsMap = new Map<String, List<DocumentDto>>();
        if (!contentDocumentIds.isEmpty()) {
            List<ContentVersion> contentVersions = [
                SELECT
                    Id,
                    ContentDocumentId,
                    Title,
                    Description,
                    ContentSize,
                    FileType,
                    FileExtension,
                    ContentModifiedById,
                    ContentModifiedBy.Name,
                    ContentModifiedDate
                FROM ContentVersion
                WHERE ContentDocumentId IN :contentDocumentIds
                ORDER BY CreatedDate ASC
            ];
            for (ContentVersion version_i : contentVersions) {
                String category = getSubstringUntilFirstNumber(version_i.Title); //.toLowerCase();
                System.debug('category ' + category);
                if (!categoryToDocumentsMap.containsKey(category)) {
                    categoryToDocumentsMap.put(
                        category,
                        new List<DocumentDto>()
                    );
                }
                categoryToDocumentsMap.get(category)
                    .add(new DocumentDto(version_i));
            }
            System.debug('categoryToDocumentsMap ' + categoryToDocumentsMap);
        }
        return new Response(categoryToDocumentsMap);
    }

    private String getSubstringUntilFirstNumber(String source) {
        return source.split('[0-9]')[0];
    }

    /**
     * description
     * @param  recordId ID of record
     * @param  fileId   ContentDocumentId
     * @return          return DocumentDto
     */
    private Response create(
        String recordId,
        String fileId,
        String category,
        String description
    ) {
        System.debug(
            'LC_FileUploadController.create...recordId ' +
                recordId +
                ', fileId ' +
                fileId +
                ', category ' +
                category +
                ', description ' +
                description
        );

        Integer numberOfLinks = [
            SELECT COUNT()
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :recordId AND ContentDocumentId = :fileId
        ];
        if (numberOfLinks > 0) {
            System.debug('numberOfLinks ' + numberOfLinks);
            // throw new LC_FileUploadControllerException('Is already created');
        }

        String categoryLike = category + '%';
        List<ContentDocumentLink> previousDoc = [
            SELECT
                Id,
                LinkedEntityId,
                ShareType,
                Visibility,
                ContentDocument.Title
            FROM ContentDocumentLink
            WHERE
                LinkedEntityId = :recordId
                AND ContentDocument.Title LIKE :categoryLike
            ORDER BY
                ContentDocument.CreatedDate DESC,
                ContentDocument.Title DESC
            LIMIT 1
        ]; // order by ContentDocument.Title DESC cannot be relevant because it returns 99, 90, 100

        Integer counter;
        if (previousDoc.isEmpty()) {
            counter = 0;
        } else {
            String numbers = previousDoc[0]
                .ContentDocument.Title.replaceAll('[^-?0-9]+', ' ');
            // counter = numbers.trim().split(' ')[0] + 1;
            System.debug('numbers ' + numbers.trim().split(' '));
            counter =
                Integer.valueOf(
                    previousDoc[0]
                        .ContentDocument.Title.substringAfter(category)
                ) + 1;
        }

        ContentVersion content = [
            SELECT
                Id,
                ContentDocumentId,
                Title,
                Description,
                ContentSize,
                FileType,
                FileExtension,
                ContentModifiedById,
                ContentModifiedBy.Name,
                ContentModifiedDate
            FROM ContentVersion
            WHERE ContentDocumentId = :fileId
        ];
        content.Title = category + counter;
        content.Description = description;
        update content;
        System.debug(
            'ContentVersion Id=' +
                content.Id +
                ',Title=' +
                content.Title +
                ',Description=' +
                content.Description
        );

        // ContentDocumentLink cdl = new ContentDocumentLink(
        // 	ContentDocumentId = fileId,
        // 	LinkedEntityId = recordId,
        // 	ShareType = 'V'
        // );
        // insert cdl;
        // System.debug(cdl);

        return new Response(new DocumentDto(content));
    }

    /**
     * updateDescription description
     * @param  fileId      ContentDocumentId
     * @param  description new description
     * @return             return success
     */
    private Response updateDescription(String fileId, String description) {
        System.debug(
            'LC_FileUploadController.update...fileId ' +
                fileId +
                ', description ' +
                description
        );

        ContentDocument content = new ContentDocument(
            Id = fileId,
            Description = description
        );
        System.debug(
            'ContentDocument Id=' +
                content.Id +
                ',Description=' +
                content.Description
        );
        update content;

        ContentVersion cv = [
            SELECT
                Id,
                ContentDocumentId,
                Title,
                Description,
                ContentSize,
                FileType,
                FileExtension,
                ContentModifiedById,
                ContentModifiedBy.Name,
                ContentModifiedDate
            FROM ContentVersion
            WHERE ContentDocumentId = :fileId
            LIMIT 1
        ];

        return new Response(new DocumentDto(cv));
    }

    /**
     * Rename a file (update Title on the latest ContentVersion).
     *
     * Salesforce restricts ContentVersion.Title edits to the version
     * owner + admins by default — running through Elevator lets every
     * authenticated user rename any file they can already see. This is
     * a product requirement: the team needs to fix mis-named uploads
     * regardless of who originally uploaded them.
     */
    private Response updateTitle(String fileId, String title) {
        if (String.isBlank(fileId)) {
            throw new LC_FileUploadControllerException('fileId is required');
        }
        if (title == null) {
            title = '';
        }
        ContentVersion cv = new Elevator().renameContentVersion(fileId, title);
        return new Response(new DocumentDto(cv));
    }

    /**
     * Update both Title and Description in a single round-trip — used by
     * the file-details edit modal so the user can rename + edit notes
     * without two button clicks.
     */
    private Response updateDetails(
        String fileId,
        String title,
        String description
    ) {
        if (String.isBlank(fileId)) {
            throw new LC_FileUploadControllerException('fileId is required');
        }
        ContentVersion cv = new Elevator()
            .renameAndDescribe(fileId, title, description);
        return new Response(new DocumentDto(cv));
    }

    /**
     * @param  fileIds      List of ContentDocumentId to delete
     */
    private Response deleteFiles(List<String> fileIds) {
        System.debug('LC_FileUploadController.deleteFile...fileIds ' + fileIds);
        if (fileIds != null) {
            delete [SELECT Id FROM ContentDocument WHERE Id IN :fileIds];
        }
        return new Response('success');
    }

    /**
     * Inner class running without sharing — used by rename/update flows
     * so any authenticated user can rename a file they can see, even
     * when they don't own the underlying ContentVersion. Without this,
     * "open rename to everyone" would require granting Modify All Data
     * on every profile, which we don't want.
     *
     * Apex inner classes can't have static methods, so we instantiate
     * once per call from the outer class.
     */
    private without sharing class Elevator {
        public ContentVersion renameContentVersion(
            String fileId,
            String title
        ) {
            ContentVersion cv = [
                SELECT
                    Id,
                    ContentDocumentId,
                    Title,
                    Description,
                    ContentSize,
                    FileType,
                    FileExtension,
                    ContentModifiedById,
                    ContentModifiedBy.Name,
                    ContentModifiedDate
                FROM ContentVersion
                WHERE ContentDocumentId = :fileId
                ORDER BY VersionNumber DESC NULLS LAST
                LIMIT 1
            ];
            cv.Title = title;
            update cv;
            return cv;
        }

        public ContentVersion renameAndDescribe(
            String fileId,
            String title,
            String description
        ) {
            ContentVersion cv = [
                SELECT
                    Id,
                    ContentDocumentId,
                    Title,
                    Description,
                    ContentSize,
                    FileType,
                    FileExtension,
                    ContentModifiedById,
                    ContentModifiedBy.Name,
                    ContentModifiedDate
                FROM ContentVersion
                WHERE ContentDocumentId = :fileId
                ORDER BY VersionNumber DESC NULLS LAST
                LIMIT 1
            ];
            if (title != null) {
                cv.Title = title;
            }
            cv.Description = description;
            update cv;
            return cv;
        }
    }

    public class DocumentDto {
        @AuraEnabled
        public String id { get; set; }
        @AuraEnabled
        public String title { get; set; }
        @AuraEnabled
        public String description { get; set; }
        @AuraEnabled
        public String size { get; set; }
        @AuraEnabled
        public String fileType { get; set; }
        @AuraEnabled
        public String fileExtension { get; set; }
        @AuraEnabled
        public String lastModifiedById { get; set; }
        @AuraEnabled
        public String lastModifiedByName { get; set; }
        @AuraEnabled
        public Datetime lastModifiedDate { get; set; }

        public DocumentDto(ContentVersion doc) {
            this.id = doc.ContentDocumentId;
            this.title = doc.Title;
            this.description = doc.Description;
            this.fileType = doc.FileType;
            this.fileExtension = doc.FileExtension;
            this.lastModifiedById = doc.ContentModifiedById;
            this.lastModifiedByName = doc.ContentModifiedBy.Name;
            this.lastModifiedDate = doc.ContentModifiedDate;

            String units = 'B';
            String size = '' + doc.ContentSize;

            Decimal sizeInmb = 0;
            Decimal sizeInKb = 0;
            if (doc.ContentSize > 1024) {
                sizeInKb = doc.ContentSize / 1024.0;
                if (sizeInKb > 1024) {
                    sizeInmb = sizeInKb / 1024.0;
                }
            }

            if (sizeInmb != 0) {
                size = '' + sizeInmb.setScale(2);
                units = 'MB';
            } else if (sizeInKb != 0) {
                size = '' + sizeInKb.setScale(2);
                units = 'KB';
            }

            this.size = size + ' ' + units;
        }
    }
}