@isTest
public class FormsDocumentControllerTest {
    @isTest
    static void test_constructor_initializesDefaults() {
        Test.startTest();
        FormsDocumentController ctrl = new FormsDocumentController();
        Test.stopTest();

        System.assertEquals(
            '',
            ctrl.fullName,
            'fullName should default to empty string'
        );
        System.assertEquals(
            '',
            ctrl.nationalId,
            'nationalId should default to empty string'
        );
        System.assertEquals(
            '',
            ctrl.phone,
            'phone should default to empty string'
        );
        System.assertEquals(
            '',
            ctrl.agencyName,
            'agencyName should default to empty string'
        );
        System.assertEquals(
            '',
            ctrl.companyId,
            'companyId should default to empty string'
        );
        System.assertEquals(
            '',
            ctrl.signatureDataUrl,
            'signatureDataUrl should default to empty string'
        );
        System.assertEquals(
            '',
            ctrl.signDate,
            'signDate should default to empty string'
        );
        System.assertEquals(
            false,
            ctrl.hasSignature,
            'hasSignature should default to false'
        );
    }

    @isTest
    static void test_init_withAllParams_populatesFields() {
        PageReference pageRef = new PageReference('/apex/NispahA');
        pageRef.getParameters().put('fullName', 'יוסי כהן');
        pageRef.getParameters().put('nationalId', '123456789');
        pageRef.getParameters().put('phone', '050-1234567');
        pageRef.getParameters().put('agencyName', 'Test Agency');
        pageRef.getParameters().put('companyId', 'COMP001');
        pageRef.getParameters()
            .put('signature', 'data:image/png;base64,abc123');
        pageRef.getParameters().put('signDate', '01/04/2026');
        Test.setCurrentPage(pageRef);

        FormsDocumentController ctrl = new FormsDocumentController();

        Test.startTest();
        PageReference result = ctrl.init();
        Test.stopTest();

        System.assertEquals(null, result, 'init() should return null');
        System.assertEquals(
            'יוסי כהן',
            ctrl.fullName,
            'fullName should be populated from params'
        );
        System.assertEquals(
            '123456789',
            ctrl.nationalId,
            'nationalId should be populated from params'
        );
        System.assertEquals(
            '050-1234567',
            ctrl.phone,
            'phone should be populated from params'
        );
        System.assertEquals(
            'Test Agency',
            ctrl.agencyName,
            'agencyName should be populated from params'
        );
        System.assertEquals(
            'COMP001',
            ctrl.companyId,
            'companyId should be populated from params'
        );
        System.assertEquals(
            'data:image/png;base64,abc123',
            ctrl.signatureDataUrl,
            'signatureDataUrl should be populated'
        );
        System.assertEquals(
            '01/04/2026',
            ctrl.signDate,
            'signDate should be populated from params'
        );
        System.assertEquals(
            true,
            ctrl.hasSignature,
            'hasSignature should be true when signature provided'
        );
    }

    @isTest
    static void test_init_withNoParams_usesDefaults() {
        PageReference pageRef = new PageReference('/apex/NispahA');
        Test.setCurrentPage(pageRef);

        FormsDocumentController ctrl = new FormsDocumentController();

        Test.startTest();
        PageReference result = ctrl.init();
        Test.stopTest();

        System.assertEquals(null, result, 'init() should return null');
        System.assertEquals(
            '',
            ctrl.fullName,
            'fullName should be empty when no param'
        );
        System.assertEquals(
            '',
            ctrl.nationalId,
            'nationalId should be empty when no param'
        );
        System.assertEquals(
            false,
            ctrl.hasSignature,
            'hasSignature should be false when no signature param'
        );
        System.assertNotEquals(
            '',
            ctrl.signDate,
            'signDate should fall back to today\'s date'
        );
    }

    @isTest
    static void test_init_withEmptySignature_hasSignatureIsFalse() {
        PageReference pageRef = new PageReference('/apex/NispahA');
        pageRef.getParameters().put('signature', '');
        Test.setCurrentPage(pageRef);

        FormsDocumentController ctrl = new FormsDocumentController();

        Test.startTest();
        ctrl.init();
        Test.stopTest();

        System.assertEquals(
            false,
            ctrl.hasSignature,
            'hasSignature should be false for empty signature'
        );
    }
}