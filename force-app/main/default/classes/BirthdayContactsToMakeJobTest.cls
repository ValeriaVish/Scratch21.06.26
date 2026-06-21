@IsTest
private class BirthdayContactsToMakeJobTest {
    // These must be on the top-level test class (not inside inner classes)
    private static HttpRequest lastRequest;

    @IsTest
    static void testJobSendsBirthdayContacts_Success() {
        // Arrange
        Date today = Date.today();

        // Contact with birthday today (year doesn't matter)
        Contact cBirthday = new Contact(
            LastName = 'Birthday Today',
            Email = 'today@example.com',
            MobilePhone = '050-1234567',
            Birthdate = Date.newInstance(2000, today.month(), today.day())
        );

        // Contact with different birthday (should NOT be included)
        Contact cOther = new Contact(
            LastName = 'Not Today',
            Email = 'other@example.com',
            Birthdate = today.addDays(1)
        );

        insert new List<Contact>{ cBirthday, cOther };

        // Reset captured request and set mock
        BirthdayContactsToMakeJobTest.lastRequest = null;
        Test.setMock(HttpCalloutMock.class, new SuccessCalloutMock());

        // Act
        Test.startTest();
        System.enqueueJob(new BirthdayContactsToMakeJob());
        Test.stopTest();

        // Assert – callout happened
        System.assertNotEquals(
            null,
            BirthdayContactsToMakeJobTest.lastRequest,
            'Expected a callout to be made when there are birthday contacts.'
        );

        HttpRequest req = BirthdayContactsToMakeJobTest.lastRequest;
        System.assertEquals('POST', req.getMethod(), 'Method should be POST');
        System.assert(
            req.getEndpoint().startsWith('callout:'),
            'Endpoint should use callout: prefix for Named Credential.'
        );

        String body = req.getBody();
        // Only one birthday contact should be counted
        System.assert(
            body.contains('"contactCount":1'),
            'Body should indicate exactly one birthday contact.'
        );
        System.assert(
            body.contains(cBirthday.Email),
            'Body should contain birthday contact email.'
        );
        System.assert(
            !body.contains(cOther.Email),
            'Body should not contain non-birthday contact email.'
        );
    }

    @IsTest
    static void testJobWithNoBirthdays_NoCallout() {
        // Arrange: contact whose birthday is NOT today
        Date today = Date.today();
        Contact c = new Contact(
            LastName = 'No Birthday Today',
            Email = 'nobday@example.com',
            Birthdate = today.addDays(1)
        );
        insert c;

        BirthdayContactsToMakeJobTest.lastRequest = null;
        Test.setMock(HttpCalloutMock.class, new SuccessCalloutMock());

        // Act
        Test.startTest();
        System.enqueueJob(new BirthdayContactsToMakeJob());
        Test.stopTest();

        // Assert – since there are no birthday contacts, no callout expected
        System.assertEquals(
            null,
            BirthdayContactsToMakeJobTest.lastRequest,
            'No callout should be made when there are no birthday contacts.'
        );
    }

    @IsTest
    static void testJobHandlesErrorStatusCodeGracefully() {
        // Arrange – have a birthday contact so we trigger the callout
        Date today = Date.today();
        Contact cBirthday = new Contact(
            LastName = 'Error Case Birthday',
            Email = 'error@example.com',
            Birthdate = Date.newInstance(2000, today.month(), today.day())
        );
        insert cBirthday;

        Test.setMock(HttpCalloutMock.class, new ErrorCalloutMock());

        // Act + Assert – just make sure no exception is thrown
        Test.startTest();
        System.enqueueJob(new BirthdayContactsToMakeJob());
        Test.stopTest();

        System.assert(
            true,
            'Job should complete without unhandled exception on error response.'
        );
    }

    // =======================
    //  Inner mock classes
    // =======================

    // Mock for successful callout, captures the last request
    private class SuccessCalloutMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            BirthdayContactsToMakeJobTest.lastRequest = req;

            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody('OK');
            return res;
        }
    }

    // Mock for error callout (to hit the error branch)
    private class ErrorCalloutMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(500);
            res.setBody('Server error');
            return res;
        }
    }
}