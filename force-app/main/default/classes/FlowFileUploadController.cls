/**
 * @description Controller for Flow File Upload
 * Handles moving files between records with timestamp filtering
 */
public with sharing class FlowFileUploadController {
    /**
     * @description Moves files uploaded after a specified timestamp from source to target record
     * @param requests List of move requests containing source/target IDs and timestamp
     */
    @InvocableMethod(
        label='Move New Files to Application'
        description='Moves files uploaded after flow start time from source to target record'
    )
    public static void moveNewFilesToTarget(List<MoveFilesRequest> requests) {
        System.debug('=== moveNewFilesToTarget START ===');
        System.debug('Number of requests: ' + requests.size());

        List<ContentDocumentLink> linksToDelete = new List<ContentDocumentLink>();
        List<ContentDocumentLink> newLinks = new List<ContentDocumentLink>();

        for (MoveFilesRequest req : requests) {
            System.debug('--- Processing Request ---');
            System.debug('sourceRecordId: ' + req.sourceRecordId);
            System.debug('targetRecordId: ' + req.targetRecordId);
            System.debug('flowStartTime: ' + req.flowStartTime);

            if (
                String.isBlank(req.sourceRecordId) ||
                String.isBlank(req.targetRecordId) ||
                req.flowStartTime == null
            ) {
                System.debug('SKIPPING: Missing required parameters');
                continue;
            }

            // First, get all documents linked to source record
            List<ContentDocumentLink> sourceLinks = [
                SELECT ContentDocumentId
                FROM ContentDocumentLink
                WHERE LinkedEntityId = :req.sourceRecordId
            ];
            System.debug(
                'Total documents on source record: ' + sourceLinks.size()
            );

            Set<Id> sourceDocumentIds = new Set<Id>();
            for (ContentDocumentLink cdl : sourceLinks) {
                sourceDocumentIds.add(cdl.ContentDocumentId);
                System.debug('Source Document ID: ' + cdl.ContentDocumentId);
            }

            // Then, find which of those documents were created after flow start time
            List<ContentVersion> recentVersions = [
                SELECT ContentDocumentId, CreatedDate
                FROM ContentVersion
                WHERE
                    ContentDocumentId IN :sourceDocumentIds
                    AND IsLatest = TRUE
                    AND CreatedDate > :req.flowStartTime
            ];
            System.debug(
                'ContentVersions created after flowStartTime: ' +
                recentVersions.size()
            );

            Set<Id> recentDocumentIds = new Set<Id>();
            for (ContentVersion cv : recentVersions) {
                recentDocumentIds.add(cv.ContentDocumentId);
                System.debug(
                    'Recent Document ID: ' +
                        cv.ContentDocumentId +
                        ', CreatedDate: ' +
                        cv.CreatedDate
                );
            }

            if (recentDocumentIds.isEmpty()) {
                System.debug(
                    'WARNING: No recent documents found! All files were created before flowStartTime.'
                );
            }

            // Finally, get the ContentDocumentLinks for those recent documents
            List<ContentDocumentLink> recentLinks = [
                SELECT Id, ContentDocumentId
                FROM ContentDocumentLink
                WHERE
                    LinkedEntityId = :req.sourceRecordId
                    AND ContentDocumentId IN :recentDocumentIds
            ];
            System.debug('ContentDocumentLinks to move: ' + recentLinks.size());

            // Create new links to target record
            for (ContentDocumentLink cdl : recentLinks) {
                System.debug(
                    'Creating link for document: ' + cdl.ContentDocumentId
                );
                newLinks.add(
                    new ContentDocumentLink(
                        ContentDocumentId = cdl.ContentDocumentId,
                        LinkedEntityId = req.targetRecordId,
                        ShareType = 'V', // Viewer access
                        Visibility = 'AllUsers'
                    )
                );
                linksToDelete.add(cdl);
            }
        }

        System.debug('Total new links to create: ' + newLinks.size());
        System.debug('Total old links to delete: ' + linksToDelete.size());

        // Insert new links first
        if (!newLinks.isEmpty()) {
            insert newLinks;
            System.debug('Successfully created new links');
        } else {
            System.debug('WARNING: No new links to create!');
        }

        // Delete old links from source (files remain, just unlinked from source)
        if (!linksToDelete.isEmpty()) {
            delete linksToDelete;
            System.debug('Successfully deleted old links');
        }

        System.debug('=== moveNewFilesToTarget END ===');
    }

    /**
     * @description Input wrapper for moveNewFilesToTarget invocable method
     */
    public class MoveFilesRequest {
        @InvocableVariable(
            required=true
            label='Source Record ID'
            description='ID of the record files are currently linked to (e.g., Offer)'
        )
        public String sourceRecordId;

        @InvocableVariable(
            required=true
            label='Target Record ID'
            description='ID of the record to move files to (e.g., Application)'
        )
        public String targetRecordId;

        @InvocableVariable(
            required=true
            label='Flow Start Time'
            description='Datetime when flow started - only files created after this will be moved'
        )
        public Datetime flowStartTime;
    }

    /**
     * @description Retrieves list of files linked to a record, optionally filtered by creation time
     * @param recordId ID of the record to query files for
     * @param flowStartTime Optional DateTime to filter files created after this time
     * @return List of FileInfo wrapper objects
     */
    @AuraEnabled
    public static List<FileInfo> getFilesForRecord(
        Id recordId,
        Datetime flowStartTime
    ) {
        // Security check
        if (
            !Schema.sObjectType.ContentDocumentLink.isAccessible() ||
            !Schema.sObjectType.ContentDocument.isAccessible()
        ) {
            throw new AuraHandledException(
                'Insufficient permissions to view files.'
            );
        }

        // First, get all document IDs linked to the record
        List<ContentDocumentLink> links = [
            SELECT ContentDocumentId
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :recordId
        ];

        Set<Id> documentIds = new Set<Id>();
        for (ContentDocumentLink cdl : links) {
            documentIds.add(cdl.ContentDocumentId);
        }

        if (documentIds.isEmpty()) {
            return new List<FileInfo>();
        }

        // If flowStartTime is provided, filter by ContentVersion.CreatedDate
        Set<Id> filteredDocumentIds = documentIds;
        if (flowStartTime != null) {
            List<ContentVersion> recentVersions = [
                SELECT ContentDocumentId
                FROM ContentVersion
                WHERE
                    ContentDocumentId IN :documentIds
                    AND IsLatest = TRUE
                    AND CreatedDate > :flowStartTime
            ];

            filteredDocumentIds = new Set<Id>();
            for (ContentVersion cv : recentVersions) {
                filteredDocumentIds.add(cv.ContentDocumentId);
            }

            if (filteredDocumentIds.isEmpty()) {
                return new List<FileInfo>();
            }
        }

        // Query ContentDocumentLink with related ContentDocument fields for filtered docs
        List<ContentDocumentLink> filteredLinks = [
            SELECT
                ContentDocumentId,
                ContentDocument.Title,
                ContentDocument.FileExtension,
                ContentDocument.ContentSize,
                ContentDocument.CreatedDate
            FROM ContentDocumentLink
            WHERE
                LinkedEntityId = :recordId
                AND ContentDocumentId IN :filteredDocumentIds
            ORDER BY ContentDocument.CreatedDate DESC
        ];

        // Map to FileInfo wrapper
        List<FileInfo> result = new List<FileInfo>();
        for (ContentDocumentLink cdl : filteredLinks) {
            result.add(new FileInfo(cdl));
        }
        return result;
    }

    /**
     * @description Deletes a file by its ContentDocumentId
     * @param contentDocumentId ID of the ContentDocument to delete
     */
    @AuraEnabled
    public static void deleteFile(Id contentDocumentId) {
        // Security check
        if (!Schema.sObjectType.ContentDocument.isDeletable()) {
            throw new AuraHandledException(
                'Insufficient permissions to delete files.'
            );
        }

        // Delete the ContentDocument itself (NOT just the link)
        // This cascades to delete:
        //   - All ContentDocumentLink records
        //   - All ContentVersion records
        delete new ContentDocument(Id = contentDocumentId);
    }

    /**
     * @description Wrapper class for file information
     */
    public class FileInfo {
        @AuraEnabled
        public Id contentDocumentId;
        @AuraEnabled
        public String title;
        @AuraEnabled
        public String fileExtension;
        @AuraEnabled
        public Integer contentSize;
        @AuraEnabled
        public Datetime createdDate;

        public FileInfo(ContentDocumentLink cdl) {
            this.contentDocumentId = cdl.ContentDocumentId;
            this.title = cdl.ContentDocument.Title;
            this.fileExtension = cdl.ContentDocument.FileExtension;
            this.contentSize = cdl.ContentDocument.ContentSize;
            this.createdDate = cdl.ContentDocument.CreatedDate;
        }
    }
}