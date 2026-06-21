@IsTest
private class LC_FileUploadControllerTest {
    /** Utility: create a real ContentVersion and return the freshly-reloaded row (with ContentDocumentId). */
    private static ContentVersion makeFile(String title, String pathOnClient) {
        Blob body = Blob.valueOf('Test Body ' + title);
        ContentVersion cv = new ContentVersion(
            Title = title,
            PathOnClient = pathOnClient,
            VersionData = body
        );
        insert cv;

        // Reload to get the generated ContentDocumentId
        return [
            SELECT Id, Title, Description, ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
            LIMIT 1
        ];
    }

    /** Utility: link a ContentDocument to any SObject record. */
    private static void linkDoc(Id contentDocumentId, Id linkedEntityId) {
        insert new ContentDocumentLink(
            ContentDocumentId = contentDocumentId,
            LinkedEntityId = linkedEntityId,
            ShareType = 'V', // Viewer
            Visibility = 'AllUsers'
        );
    }

    /** Utility: call executeAction with a param map. */
    private static void call(
        LC_FileUploadController ctrl,
        Map<String, Object> params
    ) {
        // We don't rely on the Response type; we validate DB state after the call.
        ctrl.executeAction(params);
    }

    @IsTest
    static void test_full_happy_flow() {
        // --- Setup: parent record to host files ---
        Account acc = new Account(Name = 'Test Parent');
        insert acc;

        // --- Setup: an existing category doc ("Invoice0") linked to the parent ---
        ContentVersion existing = makeFile('Invoice0', 'invoice0.pdf');
        linkDoc(existing.ContentDocumentId, acc.Id);

        // --- Setup: another, unrelated file linked to the parent (for init filtering) ---
        ContentVersion otherCat = makeFile('Report5', 'report5.pdf');
        linkDoc(otherCat.ContentDocumentId, acc.Id);

        // --- Setup: a newly uploaded doc (not linked yet) that we'll "create" (rename + describe) ---
        ContentVersion newUpload = makeFile('tempUpload', 'temp.pdf');

        Test.startTest();
        LC_FileUploadController ctrl = new LC_FileUploadController();

        // 1) INIT: categories filter should be provided as JSON string
        //    We mainly assert it runs without error (response type is opaque),
        //    and we’ll validate downstream effects in other steps.
        call(
            ctrl,
            new Map<String, Object>{
                'actionName' => 'init',
                'recordId' => acc.Id,
                'categories' => JSON.serialize(new List<String>{ 'Invoice' })
            }
        );

        // 2) CREATE: should rename the newUpload from tempUpload -> "Invoice1" (because "Invoice0" exists) and set description
        String desiredCategory = 'Invoice';
        String desiredDescCreate = 'Created via controller';
        call(
            ctrl,
            new Map<String, Object>{
                'actionName' => 'create',
                'recordId' => acc.Id,
                'fileId' => newUpload.ContentDocumentId,
                'category' => desiredCategory,
                'description' => desiredDescCreate
            }
        );

        // Re-query the version to assert title/description changes
        ContentVersion afterCreate = [
            SELECT Id, Title, Description, ContentDocumentId
            FROM ContentVersion
            WHERE ContentDocumentId = :newUpload.ContentDocumentId
            ORDER BY CreatedDate DESC
            LIMIT 1
        ];
        System.assertEquals(
            desiredCategory + '1',
            afterCreate.Title,
            'New file should be renamed to next category counter.'
        );
        System.assertEquals(
            desiredDescCreate,
            afterCreate.Description,
            'Description should be updated on ContentVersion by create().'
        );

        // 3) UPDATE DESCRIPTION: this method updates ContentDocument.Description (not ContentVersion.Description)
        String desiredDocDesc = 'Updated on ContentDocument';
        call(
            ctrl,
            new Map<String, Object>{
                'actionName' => 'updateDescription',
                'fileId' => newUpload.ContentDocumentId,
                'description' => desiredDocDesc
            }
        );

        ContentDocument cdAfterUpdate = [
            SELECT Id, Description
            FROM ContentDocument
            WHERE Id = :newUpload.ContentDocumentId
            LIMIT 1
        ];
        System.assertEquals(
            desiredDocDesc,
            cdAfterUpdate.Description,
            'updateDescription() should set the Description on ContentDocument.'
        );

        // 4) DELETE: create an extra file and then delete it through the controller
        ContentVersion toDelete = makeFile('Invoice2', 'invoice2.pdf');
        // No link required for deletion by Id; but creating a link mirrors real life
        linkDoc(toDelete.ContentDocumentId, acc.Id);

        call(
            ctrl,
            new Map<String, Object>{
                'actionName' => 'delete',
                'fileIds' => JSON.serialize(
                    new List<String>{ toDelete.ContentDocumentId }
                )
            }
        );

        // Assert the ContentDocument is gone
        Integer docsLeft = [
            SELECT COUNT()
            FROM ContentDocument
            WHERE Id = :toDelete.ContentDocumentId
        ];
        System.assertEquals(
            0,
            docsLeft,
            'ContentDocument should be deleted by deleteFiles().'
        );

        Test.stopTest();
    }

    @IsTest
    static void test_unknown_action_throws() {
        Test.startTest();
        LC_FileUploadController ctrl = new LC_FileUploadController();
        Boolean threw = false;
        try {
            call(
                ctrl,
                new Map<String, Object>{ 'actionName' => 'not-a-real-action' }
            );
        } catch (LC_FileUploadController.LC_FileUploadControllerException ex) {
            threw = true;
            System.assert(
                ex.getMessage().contains('UNKNOWN ACTION'),
                'Should throw UNKNOWN ACTION for invalid actionName.'
            );
        }
        System.assertEquals(
            true,
            threw,
            'Controller must throw for unknown action.'
        );
        Test.stopTest();
    }
}