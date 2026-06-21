public class EasyDoc {
    private String baseUrl = 'https://api.easydoc.co.il/api/';
    private String userKey = '9de700f2-6aec-425a-b84a-a9e7c0789b77';
    private String secret = 'uyATWzrKPZKZUVgorU7plIHwIjOo62CMphjdtv8K';
    private String accessToken;

    public EasyDoc() {
        this.accessToken = this.getAccessToken();
    }

    public String getAccessToken() {
        try {
            HttpRequest req = new HttpRequest();
            req.setEndpoint(baseUrl + 'auth/token');
            req.setMethod('POST');
            req.setHeader('client-id', userKey);
            req.setHeader('client-secret', secret);
            req.setHeader('Content-Type', 'application/json');

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(
                    res.getBody()
                );
                return (String) responseMap.get('access_token');
            } else {
                System.debug('Error: ' + res.getBody());
                return null;
            }
        } catch (Exception e) {
            return null;
        }
    }

    public String searchProfile(String value) {
        try {
            if (String.isEmpty(value)) {
                value = '/';
            }

            HttpRequest req = new HttpRequest();
            req.setEndpoint(baseUrl + 'entity/me/profiles/external/dt');
            //req.setEndpoint('callout:EasydocNamedCredentials/api/entity/me/profiles/external/dt');
            req.setMethod('POST');
            req.setHeader('Authorization', 'Bearer ' + accessToken);
            req.setHeader('Content-Type', 'application/json');
            req.setBody('{"search":{"value":"' + value + '"}}');

            Http http = new Http();
            System.Debug('req: ' + req);
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                System.Debug('sucsess in request to easy doc');
                Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(
                    res.getBody()
                );

                // Check if 'recordsFiltered' is 1 (meaning we found a profile)
                Integer recordsFiltered = (Integer) responseMap.get(
                    'recordsFiltered'
                );
                if (recordsFiltered == 1) {
                    List<Object> dataList = (List<Object>) responseMap.get(
                        'data'
                    );

                    if (dataList != null && !dataList.isEmpty()) {
                        Map<String, Object> profile = (Map<String, Object>) dataList[0];
                        String profileId = (String) String.valueOf(
                            profile.get('id')
                        );
                        return profileId;
                    } else {
                        System.debug('No profile found.');
                        return null;
                    }
                } else {
                    System.debug('Profile not found with email: ' + value);
                    return null;
                }
            } else {
                System.debug('Error: ' + res.getBody());
                return null;
            }
        } catch (Exception e) {
            return null;
        }
    }

    public String createProfile(
        String email,
        String firstname,
        String lastname,
        String phone
    ) {
        try {
            HttpRequest req = new HttpRequest();
            req.setEndpoint(baseUrl + 'entity/me/contact');
            req.setMethod('POST');
            req.setHeader('Authorization', 'Bearer ' + accessToken);
            req.setHeader('Content-Type', 'application/json');
            req.setBody(
                '{"email":"' + email + '", "first_name":"' + firstname + '"}'
            );
            System.debug(
                '{"email":"' + email + '", "first_name":"' + firstname + '"}'
            );

            Http http = new Http();
            HttpResponse res = http.send(req);
            System.debug('request' + req);
            if (res.getStatusCode() < 400) {
                if (String.isNotBlank(res.getBody())) {
                    Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(
                        res.getBody()
                    );
                    String profileId = (String) String.valueOf(
                        responseMap.get('id')
                    );
                    System.debug('Profile created: ' + profileId);
                    return profileId;
                } else {
                    System.debug('Empty response body for createProfile');
                    return null;
                }
            } else {
                System.debug('Error: ' + res.getBody());
                return null;
            }
        } catch (Exception e) {
            return null;
        }
    }

    public Boolean updateProfile(String key, String value, Decimal profileId) {
        try {
            HttpRequest req = new HttpRequest();
            req.setEndpoint(
                'https://api.easydoc.co.il/api/profile/' +
                String.valueOf(profileId)
            );
            req.setMethod('PUT');
            req.setHeader('Authorization', 'Bearer ' + accessToken);
            req.setHeader('Content-Type', 'application/json');

            Map<String, Object> body = new Map<String, Object>();
            body.put(key, key);
            req.setBody(JSON.serialize(body));
            Http http = new Http();
            HttpResponse response = http.send(req);
            // Check if the response status code is 200
            if (response.getStatusCode() == 200) {
                // Parse the response body
                Map<String, Object> responseBody = (Map<String, Object>) JSON.deserializeUntyped(
                    response.getBody()
                );

                // Check if the 'id' field exists and is not null
                if (
                    responseBody.containsKey('id') &&
                    responseBody.get('id') != null
                ) {
                    return true;
                }
            }
        } catch (Exception e) {
            System.debug('Error while updating profile: ' + e.getMessage());
        }

        return false;
    }

    public Boolean deleteProfile(String profileId) {
        try {
            HttpRequest req = new HttpRequest();
            req.setEndpoint(baseUrl + 'profile/' + profileId);
            req.setMethod('DELETE');
            req.setHeader('Authorization', 'Bearer ' + accessToken);
            req.setHeader('Accept', 'application/json');
            req.setHeader('Content-Type', 'application/json');
            Http http = new Http();
            HttpResponse res = http.send(req);

            Integer code = res.getStatusCode();
            System.Debug('code: ' + code);
            if (code == 204) {
                // No content but successful deletion
                return true;
            }
            if (code == 200) {
                // API returns body "1" on success
                String b = (res.getBody() == null) ? '' : res.getBody().trim();
                // handle 1, "1" (with or without quotes)
                return b == '1' || b == '"1"' || b == '\'1\'';
            }
            System.debug('Delete failed: ' + code + ' body=' + res.getBody());
            return false;
        } catch (Exception e) {
            System.debug('Error while deleting profile: ' + e.getMessage());
            return false;
        }
    }

    public List<Map<String, Object>> getTemplates() {
        try {
            HttpRequest req = new HttpRequest();
            req.setEndpoint(baseUrl + 'entity/me/templates');
            req.setMethod('GET');
            req.setHeader('Authorization', 'Bearer ' + accessToken);

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                // Deserialize the response body into a Map
                Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(
                    res.getBody()
                );
                System.debug('Response Map: ' + responseMap);

                // Get the 'data' field from the map, which is a List<Object>
                List<Object> data = (List<Object>) responseMap.get('data');

                // Create a list of maps and cast each object in the data list to a Map<String, Object>
                List<Map<String, Object>> templates = new List<Map<String, Object>>();
                for (Object obj : data) {
                    templates.add((Map<String, Object>) obj);
                }

                // Return the list of templates
                System.debug('templates: ' + templates);
                return templates;
            } else {
                System.debug('Error: ' + res.getBody());
                return null;
            }
        } catch (Exception e) {
            return null;
        }
    }

    public Map<String, Object> sendDocument(
        String templateId,
        List<Map<String, Object>> assignees,
        List<Map<String, Object>> prefillData
    ) {
        try {
            HttpRequest req = new HttpRequest();
            req.setEndpoint(
                baseUrl + 'entity/me/templates/' + templateId + '/send'
            );
            req.setMethod('POST');
            req.setHeader('Authorization', 'Bearer ' + accessToken);
            req.setHeader('Content-Type', 'application/json');

            String body =
                '{"assignees":' +
                JSON.serialize(assignees) +
                ',"prefill_data":' +
                JSON.serialize(prefillData) +
                '}';
            req.setBody(body);

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200 || res.getStatusCode() == 201) {
                Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(
                    res.getBody()
                );
                return responseMap;
            } else {
                System.debug('Error: ' + res.getBody());
                return null;
            }
        } catch (Exception e) {
            return null;
        }
    }

    public Map<String, Object> getTemplate(String templateId) {
        try {
            HttpRequest req = new HttpRequest();
            req.setEndpoint(baseUrl + 'entity/me/templates/' + templateId);
            req.setMethod('GET');
            req.setHeader('Authorization', 'Bearer ' + accessToken);

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                return (Map<String, Object>) JSON.deserializeUntyped(
                    res.getBody()
                );
            } else {
                System.debug('Error: ' + res.getBody());
                return null;
            }
        } catch (Exception e) {
            return null;
        }
    }

    public String getDraftForm(String formId) {
        try {
            HttpRequest req = new HttpRequest();
            req.setEndpoint(baseUrl + 'entity/me/forms/' + formId + '/preview');
            req.setMethod('GET');
            req.setHeader('Authorization', 'Bearer ' + accessToken);

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                // Convert the file content to Base64
                return EncodingUtil.base64Encode(res.getBodyAsBlob());
            } else {
                System.debug('Error: ' + res.getBody());
                return null;
            }
        } catch (Exception e) {
            return null;
        }
    }

    public String getFormFile(String formId) {
        try {
            HttpRequest req = new HttpRequest();
            req.setEndpoint(
                baseUrl + 'entity/me/forms/' + formId + '/download'
            );
            req.setMethod('GET');
            req.setHeader('Authorization', 'Bearer ' + accessToken);

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                // Convert the file content to Base64
                return EncodingUtil.base64Encode(res.getBodyAsBlob());
            } else {
                System.debug('Error: ' + res.getBody());
                return null;
            }
        } catch (Exception e) {
            return null;
        }
    }

    public Map<String, Object> getForm(String formId) {
        try {
            HttpRequest req = new HttpRequest();
            req.setEndpoint(baseUrl + 'entity/me/forms/' + formId);
            req.setMethod('GET');
            req.setHeader('Authorization', 'Bearer ' + accessToken);

            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                return (Map<String, Object>) JSON.deserializeUntyped(
                    res.getBody()
                );
            } else {
                System.debug('Error: ' + res.getBody());
                return null;
            }
        } catch (Exception e) {
            return null;
        }
    }

    public Map<String, Object> fillForm(String slug) {
        try {
            HttpRequest req = new HttpRequest();
            req.setEndpoint(baseUrl + 'forms/fill/' + slug);
            req.setMethod('PUT');
            req.setHeader('Authorization', 'Bearer ' + accessToken);
            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200) {
                return (Map<String, Object>) JSON.deserializeUntyped(
                    res.getBody()
                );
            } else {
                System.debug('Error: ' + res.getBody());
                return null;
            }
        } catch (Exception e) {
            return null;
        }
    }

    public Map<String, Object> createEnvelope(
        List<String> templates,
        String title
    ) {
        try {
            if (title == null) {
                title = 'בדיקה'; // Default title if none provided
            }

            HttpRequest req = new HttpRequest();
            req.setEndpoint(baseUrl + 'entity/me/envelopes/templates');
            req.setMethod('POST');
            req.setHeader('Authorization', 'Bearer ' + accessToken);
            req.setHeader('Content-Type', 'application/json');

            // Prepare the body payload for the envelope creation
            Map<String, Object> body = new Map<String, Object>();
            List<Map<String, Object>> templatesList = new List<Map<String, Object>>();

            for (Integer i = 0; i < templates.size(); i++) {
                templatesList.add(
                    new Map<String, Object>{
                        'id' => templates[i],
                        'sequence' => i + 1
                    }
                );
            }

            body.put('templates', templatesList);
            body.put('title', title);
            body.put('status', 'active');
            body.put('assignments', '');

            req.setBody(JSON.serialize(body));

            Http http = new Http();
            HttpResponse res = http.send(req);
            if (res.getStatusCode() == 200) {
                return (Map<String, Object>) JSON.deserializeUntyped(
                    res.getBody()
                );
            } else {
                System.debug('Error: ' + res.getBody());
                return null;
            }
        } catch (Exception e) {
            return null;
        }
    }

    public Map<String, Object> sendEnvelope(
        String envelopeId,
        Map<String, Object> clientData,
        String notifyPlatform,
        List<Map<String, Object>> templateData
    ) {
        try {
            HttpRequest req = new HttpRequest();
            req.setEndpoint(
                baseUrl + 'entity/me/envelopes/' + envelopeId + '/send'
            );
            req.setMethod('POST');
            req.setHeader('Authorization', 'Bearer ' + accessToken);
            req.setHeader('Content-Type', 'application/json');

            Map<String, Object> body = new Map<String, Object>();
            Map<String, Object> recipient = new Map<String, Object>();
            recipient.put('name', clientData.get('name'));
            if (notifyPlatform == 'email') {
                recipient.put('email', clientData.get('email'));
            } else if (clientData.get('phone') != null) {
                recipient.put('phone', clientData.get('phone'));
            } else if (clientData.get('email') != null) {
                recipient.put('email', clientData.get('email'));
            }
            body.put('recipient', recipient);
            body.put('notify_platform', notifyPlatform);
            body.put('templates', templateData);

            req.setBody(JSON.serialize(body));
            Http http = new Http();
            HttpResponse res = http.send(req);

            if (res.getStatusCode() == 200 || res.getStatusCode() == 201) {
                return (Map<String, Object>) JSON.deserializeUntyped(
                    res.getBody()
                );
            } else {
                throw new EasyDocException(
                    'EasyDoc API error (' +
                        res.getStatusCode() +
                        '): ' +
                        res.getBody()
                );
            }
        } catch (EasyDocException e) {
            throw e;
        } catch (Exception e) {
            System.debug('Error while fill form: ' + e.getMessage());
            return null;
        }
    }

    public class EasyDocException extends Exception {
    }
}