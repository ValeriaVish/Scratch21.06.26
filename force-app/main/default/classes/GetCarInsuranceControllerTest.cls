@isTest
private class GetCarInsuranceControllerTest {
    private class MockResponse implements HttpCalloutMock {
        Integer status;
        String body;
        MockResponse(Integer s, String b) {
            this.status = s;
            this.body = b;
        }
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(status);
            res.setBody(body);
            res.setHeader('Content-Type', 'application/json');
            return res;
        }
    }

    private static Offer__c buildOfferWithCar() {
        Account household = new Account(
            Name = 'Test Household',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId()
        );
        insert household;

        Contact insured = new Contact(
            FirstName = 'cust',
            LastName = 'ab',
            AccountId = household.Id,
            National_ID__c = '203022264',
            Birthdate = Date.newInstance(1992, 5, 8),
            ID_Issue_Date__c = Date.newInstance(2020, 12, 17),
            RecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                .get('Client')
                .getRecordTypeId()
        );
        insert insured;

        Offer__c offer = new Offer__c(
            Client__c = household.Id,
            Insured_Person__c = insured.Id,
            Vehicle_Number__c = '57842503'
        );
        insert offer;
        return offer;
    }

    @isTest
    static void callGetCarInsurance_success_persistsResponseOnOffer() {
        Offer__c offer = buildOfferWithCar();
        String mockBody = '{"premium": 1234, "currency": "ILS"}';
        Test.setMock(HttpCalloutMock.class, new MockResponse(200, mockBody));

        Test.startTest();
        GetCarInsuranceController.GetCarInsuranceResult result = GetCarInsuranceController.callGetCarInsurance(
            offer.Id
        );
        Test.stopTest();

        System.assertEquals(true, result.success, 'Expected success on HTTP 200');
        System.assertEquals(200, result.statusCode);
        System.assertEquals(mockBody, result.responseBody);

        Offer__c reloaded = [
            SELECT Car_Insurance_Result__c
            FROM Offer__c
            WHERE Id = :offer.Id
        ];
        System.assert(
            reloaded.Car_Insurance_Result__c != null &&
                reloaded.Car_Insurance_Result__c.contains('premium') &&
                reloaded.Car_Insurance_Result__c.contains('status=200'),
            'Response body and status must be persisted on Offer'
        );
        System.assert(
            reloaded.Car_Insurance_Result__c.contains('203022264') &&
            reloaded.Car_Insurance_Result__c.contains('08/05/1992') &&
            reloaded.Car_Insurance_Result__c.contains('17/12/2020') &&
            reloaded.Car_Insurance_Result__c.contains('57842503'),
            'Request payload (ID, dates, car number) must be logged for audit'
        );
    }

    @isTest
    static void callGetCarInsurance_endpointFails_recordsFailureOnOffer() {
        Offer__c offer = buildOfferWithCar();
        Test.setMock(
            HttpCalloutMock.class,
            new MockResponse(500, '{"error":"upstream"}')
        );

        Test.startTest();
        GetCarInsuranceController.GetCarInsuranceResult result = GetCarInsuranceController.callGetCarInsurance(
            offer.Id
        );
        Test.stopTest();

        System.assertEquals(false, result.success, 'Non-2xx must report failure');
        System.assertEquals(500, result.statusCode);

        Offer__c reloaded = [
            SELECT Car_Insurance_Result__c
            FROM Offer__c
            WHERE Id = :offer.Id
        ];
        System.assert(
            reloaded.Car_Insurance_Result__c != null &&
            reloaded.Car_Insurance_Result__c.contains('status=500'),
            'Failure status must still be logged on Offer'
        );
    }

    @isTest
    static void callGetCarInsurance_missingFields_throwsBeforeCallout() {
        // Build offer with no Insured_Person — should fail validation
        Account household = new Account(
            Name = 'Test Household',
            RecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Household')
                .getRecordTypeId()
        );
        insert household;
        Offer__c offer = new Offer__c(
            Client__c = household.Id,
            Vehicle_Number__c = '57842503'
        );
        insert offer;

        Boolean threw = false;
        Test.startTest();
        try {
            GetCarInsuranceController.callGetCarInsurance(offer.Id);
        } catch (AuraHandledException e) {
            threw = true;
        }
        Test.stopTest();
        System.assert(threw, 'Missing Insured_Person must throw AuraHandledException');
    }

    @isTest
    static void callGetCarInsurance_nullOfferId_throws() {
        Boolean threw = false;
        try {
            GetCarInsuranceController.callGetCarInsurance(null);
        } catch (AuraHandledException e) {
            threw = true;
        }
        System.assert(threw, 'Null offerId must throw');
    }
}