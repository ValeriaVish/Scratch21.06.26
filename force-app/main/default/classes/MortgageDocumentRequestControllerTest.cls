@isTest
public class MortgageDocumentRequestControllerTest {
    @TestSetup
    static void makeData() {
        Mortgage_Document_Callout__c customSettings = new Mortgage_Document_Callout__c();
        customSettings.Endpoint__c = 'https://eu.1.make.com/adufhadfhadfgdkhdgfa';
        insert customSettings;
    }

    @isTest
    static void TestMortgageDocumentRequest() {
        string recordId = TestUtility.getFakeId(
            Mortgage_Consult__c.SobjectType
        );
        Mortgage_Consult__c consult = SelectorFactory.getInstance()
            .getMortgageConsultSelector()
            .getRecordById(new Set<string>{ recordId })
            .get(0);

        ApexPages.StandardController standardController = new ApexPages.StandardController(
            consult
        );
        MortgageDocumentRequestVFController controller = new MortgageDocumentRequestVFController(
            standardController
        );

        Test.setMock(
            System.HttpCalloutMock.class,
            new MortgageDocumentCalloutMock()
        );
        Test.startTest();
        controller.initializeDocumentSendAction();
        Test.stopTest();
    }
    @IsTest
    static void TestMortgageProcessUtilGetDateString() {
        Test.startTest();
        MortgageProcessUtil.getDateString(Datetime.now());

        Test.stopTest();
    }
}