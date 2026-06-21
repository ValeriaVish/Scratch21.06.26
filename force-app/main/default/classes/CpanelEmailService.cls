public with sharing class CpanelEmailService {
    private static final String NAMED_CREDENTIAL = 'callout:ProFin__Easydoc_API_Getaway';

    public Integer createEmail(String clientId) {
        return this.createEmail(clientId, clientId);
    }

    public Integer createEmail(String clientId, String password) {
        if (String.isBlank(clientId)) {
            System.debug('Client ID is blank. Skipping email creation.');
            return null;
        }
        // Create Email Account
        String createEmailEndpoint = NAMED_CREDENTIAL + '/create_email';

        HttpRequest req = new HttpRequest();
        req.setEndpoint(createEmailEndpoint);
        req.setMethod('POST'); // Use POST to send JSON body
        req.setHeader('Content-Type', 'application/json');

        // Prepare JSON payload
        Map<String, String> payload = new Map<String, String>();
        payload.put('email', clientId);
        payload.put('password', password);

        String requestBody = JSON.serialize(payload);
        req.setBody(requestBody);

        // Send the request
        Http http = new Http();
        HTTPResponse res;

        try {
            res = http.send(req);
            System.debug('Response: ' + res.getBody());
            System.debug('Status Code: ' + res.getStatusCode());

            return res.getStatusCode(); // Return status code
        } catch (Exception e) {
            System.debug('Error sending request: ' + e.getMessage());
            return 500; // Internal Server Error
        }
    }

    public Integer attachForwarderEmail(String email, String forwardTo) {
        // Validate inputs
        if (String.isBlank(email) || String.isBlank(forwardTo)) {
            System.debug('Invalid input: Email or ForwardTo is blank.');
            return 400; // Bad Request
        }
        // Construct API request
        String attachForwarderEndpoint =
            NAMED_CREDENTIAL + '/attach_forwarder_email';

        HttpRequest req = new HttpRequest();
        req.setEndpoint(attachForwarderEndpoint);
        req.setMethod('POST'); // Use POST to send JSON body
        req.setHeader('Content-Type', 'application/json');

        // Prepare JSON payload
        Map<String, String> payload = new Map<String, String>{
            'email' => email,
            'forward_to' => forwardTo
        };

        String requestBody = JSON.serialize(payload);
        req.setBody(requestBody);

        // Send the request
        Http http = new Http();

        try {
            HTTPResponse res = http.send(req);
            System.debug('Response Body: ' + res.getBody());
            System.debug('Status Code: ' + res.getStatusCode());

            return res.getStatusCode(); // Return HTTP status code
        } catch (Exception e) {
            System.debug('Error sending request: ' + e.getMessage());
            return 500; // Internal Server Error
        }
    }

    public Integer deleteEmail(String email) {
        // Validate input
        if (String.isBlank(email)) {
            System.debug('Invalid input: Email is blank.');
            return 400; // Bad Request
        }

        // Construct API request
        String deleteEmailEndpoint = NAMED_CREDENTIAL + '/delete_email';

        HttpRequest req = new HttpRequest();
        req.setEndpoint(deleteEmailEndpoint);
        req.setMethod('POST'); // Use POST to send JSON body
        req.setHeader('Content-Type', 'application/json');

        // Prepare JSON payload
        Map<String, String> payload = new Map<String, String>{
            'email' => email
        };

        String requestBody = JSON.serialize(payload);
        req.setBody(requestBody);

        // Send the request
        Http http = new Http();

        try {
            HTTPResponse res = http.send(req);
            System.debug('Response Body: ' + res.getBody());
            System.debug('Status Code: ' + res.getStatusCode());

            return res.getStatusCode(); // Return HTTP status code
        } catch (Exception e) {
            System.debug('Error sending request: ' + e.getMessage());
            return 500; // Internal Server Error
        }
    }

    public Integer deleteEmailForwarder(String email, String forwarder) {
        // Validate inputs
        if (String.isBlank(email) || String.isBlank(forwarder)) {
            System.debug('Invalid input: Email or Forwarder is blank.');
            return 400; // Bad Request
        }

        // Construct API request
        String deleteForwarderEndpoint =
            NAMED_CREDENTIAL + '/delete_email_forwarder';

        HttpRequest req = new HttpRequest();
        req.setEndpoint(deleteForwarderEndpoint);
        req.setMethod('POST'); // Use POST to send JSON body
        req.setHeader('Content-Type', 'application/json');

        // Prepare JSON payload
        Map<String, String> payload = new Map<String, String>{
            'email' => email,
            'forwarder' => forwarder
        };

        String requestBody = JSON.serialize(payload);
        req.setBody(requestBody);

        // Send the request
        Http http = new Http();

        try {
            HTTPResponse res = http.send(req);
            System.debug('Response Body: ' + res.getBody());
            System.debug('Status Code: ' + res.getStatusCode());

            return res.getStatusCode(); // Return HTTP status code
        } catch (Exception e) {
            System.debug('Error sending request: ' + e.getMessage());
            return 500; // Internal Server Error
        }
    }

    public Map<String, Object> listEmailForwards() {
        // Construct API request
        String listForwardsEndpoint = NAMED_CREDENTIAL + '/list_email_forwards';

        HttpRequest req = new HttpRequest();
        req.setEndpoint(listForwardsEndpoint);
        req.setMethod('GET'); // Using GET method

        // Send the request
        Http http = new Http();

        try {
            HTTPResponse res = http.send(req);
            System.debug('Response Body: ' + res.getBody());

            // Deserialize response into a generic Map<String, Object>
            Map<String, Object> parsedResponse = (Map<String, Object>) JSON.deserializeUntyped(
                res.getBody()
            );
            return parsedResponse;
        } catch (Exception e) {
            System.debug('Error retrieving email forwards: ' + e.getMessage());
            return new Map<String, Object>{
                'error' => 'Failed to retrieve email forwards'
            };
        }
    }

    public Map<String, Object> sendEmailWithAttachments(
        String email,
        String password,
        String toEmail,
        String subject,
        String body,
        List<String> attachmentUrls
    ) {
        // Construct API request
        String sendEmailEndpoint = NAMED_CREDENTIAL + '/send_email';

        // Prepare request body
        Map<String, Object> requestBody = new Map<String, Object>();
        requestBody.put('email', email);
        requestBody.put('password', password);
        requestBody.put('to_email', toEmail);
        requestBody.put('subject', subject);
        requestBody.put('body', body);
        requestBody.put('attachments', attachmentUrls); // Pass the URLs, Lambda will download

        // Convert request body to JSON
        String requestBodyJson = JSON.serialize(requestBody);

        HttpRequest req = new HttpRequest();
        req.setEndpoint(sendEmailEndpoint);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setBody(requestBodyJson);

        Http http = new Http();

        try {
            HTTPResponse res = http.send(req);
            System.debug('Response Body: ' + res.getBody());

            // Deserialize response into a generic Map<String, Object>
            Map<String, Object> parsedResponse = (Map<String, Object>) JSON.deserializeUntyped(
                res.getBody()
            );
            return parsedResponse;
        } catch (Exception e) {
            System.debug('Error sending email: ' + e.getMessage());
            return new Map<String, Object>{
                'error' => 'Failed to send email',
                'details' => e.getMessage()
            };
        }
    }

    public class FamilyMember {
        public String name;
        public String id;
        public FamilyMember(String name, String id) {
            this.name = name;
            this.id = id;
        }
    }

    public String sendSignPdfRequest(
        String base64Content,
        String carrierName,
        List<String> policies,
        List<FamilyMember> familyMembers
    ) {
        String pdfEditEndpoint = NAMED_CREDENTIAL + '/sign-pdf';

        Map<String, Object> payload = new Map<String, Object>{
            'fileContent' => base64Content,
            'carrierName' => carrierName,
            'policies' => policies,
            'familyMembers' => familyMembers
        };

        HttpRequest req = new HttpRequest();
        req.setEndpoint(pdfEditEndpoint);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setTimeout(120000);
        req.setBody(JSON.serialize(payload));

        Http http = new Http();
        try {
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                Map<String, Object> respMap = (Map<String, Object>) JSON.deserializeUntyped(
                    res.getBody()
                );
                if (respMap.containsKey('signedFile')) {
                    return (String) respMap.get('signedFile');
                }
            } else {
                System.debug(
                    'PDF signing failed: ' +
                        res.getStatusCode() +
                        ': ' +
                        res.getBody()
                );
                return null;
            }
        } catch (Exception e) {
            System.debug('Error sending email: ' + e.getMessage());
            return null;
        }
        return null;
    }
}