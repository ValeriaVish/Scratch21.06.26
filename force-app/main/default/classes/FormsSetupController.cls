public with sharing class FormsSetupController {
    private static final String FORMS_BASE_URL = 'https://produtivefinance-forms.vercel.app';
    private static final String APEX_REST_PATH = '/services/apexrest/ProFin/lead/submit';

    @TestVisible
    private static String testSiteUrlOverride;
    @TestVisible
    private static Boolean testSimulateNoSite = false;

    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getSetupStatus() {
        Map<String, Object> result = new Map<String, Object>();

        String orgName = [SELECT Name FROM Organization LIMIT 1].Name;
        result.put('orgName', orgName);
        String configured = getConfiguredSlug();
        result.put('slug', configured);
        // Dynamic suggestion from My Domain subdomain (e.g. customization-fun-5221.my.salesforce.com → customization-fun-5221)
        // Used by the LWC to prefill the input when no slug is configured yet.
        result.put(
            'suggestedSlug',
            String.isNotBlank(configured) ? configured : getMyDomainSubdomain()
        );

        List<Site> sites = [
            SELECT Id, Name, Subdomain, Status
            FROM Site
            WHERE Status = 'Active'
            LIMIT 1
        ];
        if (!sites.isEmpty()) {
            result.put('siteActive', true);
            result.put('siteName', sites[0].Name);
        } else {
            result.put('siteActive', false);
        }

        String siteUrl = resolveSiteUrl();
        if (String.isNotBlank(siteUrl)) {
            result.put('siteUrl', siteUrl);
            result.put('apiEndpoint', siteUrl + APEX_REST_PATH);
        }

        result.put('guestPermissionReady', isGuestPermissionAssigned());

        return result;
    }

    private static Boolean isGuestPermissionAssigned() {
        List<Site> sites = [
            SELECT Id, GuestUserId
            FROM Site
            WHERE Name = :FormsSiteSetupService.SITE_NAME
            LIMIT 1
        ];
        if (sites.isEmpty() || sites[0].GuestUserId == null) {
            return false;
        }
        Integer c = [
            SELECT COUNT()
            FROM PermissionSetAssignment
            WHERE
                AssigneeId = :sites[0].GuestUserId
                AND PermissionSet.Name = :FormsSiteSetupService.PERMISSION_SET_NAME
        ];
        return c > 0;
    }

    @AuraEnabled
    public static Map<String, Object> connectFormsAgency() {
        Map<String, Object> result = new Map<String, Object>();

        try {
            // Get Site URL
            List<SiteDetail> siteDetails = [
                SELECT Id, SecureUrl
                FROM SiteDetail
                LIMIT 1
            ];
            if (siteDetails.isEmpty()) {
                result.put('success', false);
                result.put('error', 'לא נמצא Site פעיל. יש להגדיר Site קודם.');
                return result;
            }

            String siteUrl = siteDetails[0].SecureUrl;
            String apiEndpoint = siteUrl + APEX_REST_PATH;
            String slug = getConfiguredSlug();
            if (String.isBlank(slug)) {
                result.put('success', false);
                result.put(
                    'error',
                    'לא הוגדר Slug עבור הסוכנות. יש לשמור Slug קודם.'
                );
                return result;
            }

            // Find agency by slug
            HttpRequest findReq = new HttpRequest();
            findReq.setEndpoint(FORMS_BASE_URL + '/api/agencies');
            findReq.setMethod('GET');
            findReq.setHeader('Content-Type', 'application/json');
            findReq.setTimeout(15000);

            Http http = new Http();
            HttpResponse findRes = http.send(findReq);

            if (findRes.getStatusCode() != 200) {
                result.put('success', false);
                result.put(
                    'error',
                    'שגיאה בחיבור לשרת הטפסים: ' + findRes.getStatusCode()
                );
                return result;
            }

            Map<String, Object> agenciesResponse = (Map<String, Object>) JSON.deserializeUntyped(
                findRes.getBody()
            );
            List<Object> agencies = (List<Object>) agenciesResponse.get('data');

            String agencyId = null;
            for (Object agencyObj : agencies) {
                Map<String, Object> agency = (Map<String, Object>) agencyObj;
                if (slug.equals((String) agency.get('slug'))) {
                    agencyId = (String) agency.get('_id');
                    break;
                }
            }

            if (agencyId == null) {
                result.put('success', false);
                result.put(
                    'error',
                    'לא נמצאה סוכנות עם slug "' +
                        slug +
                        '" באפליקציית הטפסים. יש ליצור סוכנות קודם.'
                );
                return result;
            }

            // Update agency with salesforceApiUrl
            HttpRequest updateReq = new HttpRequest();
            updateReq.setEndpoint(FORMS_BASE_URL + '/api/agencies/' + agencyId);
            updateReq.setMethod('PUT');
            updateReq.setHeader('Content-Type', 'application/json');
            updateReq.setTimeout(15000);
            updateReq.setBody(
                JSON.serialize(
                    new Map<String, String>{ 'salesforceApiUrl' => apiEndpoint }
                )
            );

            HttpResponse updateRes = http.send(updateReq);

            if (updateRes.getStatusCode() == 200) {
                result.put('success', true);
                result.put('message', 'החיבור בוצע בהצלחה!');
                result.put('siteUrl', siteUrl);
                result.put('apiEndpoint', apiEndpoint);
                result.put('slug', slug);
            } else {
                result.put('success', false);
                result.put(
                    'error',
                    'שגיאה בעדכון הסוכנות: ' + updateRes.getBody()
                );
            }
        } catch (Exception e) {
            result.put('success', false);
            result.put('error', 'שגיאה: ' + e.getMessage());
        }

        return result;
    }

    /**
     * Saves the slug for the running Salesforce org and registers it in the Forms app (Vercel).
     * Registration is required before the Custom Setting is written — if Vercel rejects the slug
     * (e.g. it's already taken by another org), the setting is NOT saved and the caller sees the error.
     */
    @AuraEnabled
    public static Map<String, Object> saveSlug(String slug) {
        Map<String, Object> result = new Map<String, Object>();

        if (String.isBlank(slug)) {
            result.put('success', false);
            result.put('error', 'יש להזין Slug');
            return result;
        }
        slug = slug.trim();

        try {
            String siteUrl = resolveSiteUrl();
            if (String.isBlank(siteUrl)) {
                result.put('success', false);
                result.put('error', 'לא נמצא Site פעיל. יש להגדיר Site קודם.');
                return result;
            }
            String apiEndpoint = siteUrl + APEX_REST_PATH;

            String orgName = [SELECT Name FROM Organization LIMIT 1].Name;
            String companyId = UserInfo.getOrganizationId().left(15);

            HttpRequest req = new HttpRequest();
            req.setEndpoint(FORMS_BASE_URL + '/api/agencies');
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setTimeout(15000);
            req.setBody(
                JSON.serialize(
                    new Map<String, Object>{
                        'name' => orgName,
                        'slug' => slug,
                        'salesforceApiUrl' => apiEndpoint,
                        'companyId' => companyId
                    }
                )
            );

            HttpResponse res = new Http().send(req);
            Integer status = res.getStatusCode();

            if (status >= 200 && status < 300) {
                Forms_Config__c cfg = Forms_Config__c.getOrgDefaults();
                if (cfg != null && cfg.Id != null) {
                    cfg.Slug__c = slug;
                    update cfg;
                } else {
                    insert new Forms_Config__c(
                        SetupOwnerId = UserInfo.getOrganizationId(),
                        Slug__c = slug
                    );
                }
                result.put('success', true);
                result.put('slug', slug);
                result.put('message', 'ה-Slug נרשם בהצלחה עבור הסביבה הזו');
            } else {
                // Try to surface Vercel's own message when possible
                String vercelMessage = null;
                try {
                    Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(
                        res.getBody()
                    );
                    vercelMessage = (String) body.get('message');
                } catch (Exception ignore) {
                    // body was not JSON — fall back to raw
                }
                result.put('success', false);
                result.put(
                    'error',
                    String.isNotBlank(vercelMessage)
                        ? vercelMessage
                        : 'שגיאה מ-Vercel (' + status + '): ' + res.getBody()
                );
            }
        } catch (Exception e) {
            result.put('success', false);
            result.put('error', 'שגיאה: ' + e.getMessage());
        }

        return result;
    }

    /**
     * Source-deployed orgs (scratch / direct deploy) call this to mimic what the InstallHandler
     * does automatically on a managed-package install: grant the Site Guest User the PermissionSet
     * that opens up FormsIntegrationApi access.
     */
    @AuraEnabled
    public static Map<String, Object> completeSetup() {
        return FormsSiteSetupService.assignGuestPermissionSet();
    }

    private static String getConfiguredSlug() {
        Forms_Config__c cfg = Forms_Config__c.getOrgDefaults();
        return (cfg != null) ? cfg.Slug__c : null;
    }

    private static String getMyDomainSubdomain() {
        String host = URL.getOrgDomainUrl().getHost();
        if (String.isBlank(host)) {
            return null;
        }
        return host.split('\\.')[0].toLowerCase();
    }

    private static String resolveSiteUrl() {
        if (Test.isRunningTest()) {
            if (testSimulateNoSite) {
                return null;
            }
            if (String.isNotBlank(testSiteUrlOverride)) {
                return testSiteUrlOverride;
            }
        }
        try {
            List<Site> sites = [
                SELECT Id
                FROM Site
                WHERE Name = :FormsSiteSetupService.SITE_NAME
                LIMIT 1
            ];
            if (sites.isEmpty()) {
                return null;
            }
            List<SiteDetail> siteDetails = [
                SELECT SecureUrl
                FROM SiteDetail
                WHERE DurableId = :sites[0].Id
                LIMIT 1
            ];
            return siteDetails.isEmpty() ? null : siteDetails[0].SecureUrl;
        } catch (QueryException e) {
            return null;
        }
    }
}