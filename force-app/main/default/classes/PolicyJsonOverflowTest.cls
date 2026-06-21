/**
 * Coverage for the Policy_Json__c suppressApexObjectNulls fix.
 * Spec: docs/superpowers/specs/2026-05-26-policy-json-overflow-design.md
 *
 * The integration test below drives the production change at
 * PoliciesBatchProcessorService.cls:338 (handleElementary). The four
 * contract tests added in a later chunk cover the suppress semantics
 * independently of the production call sites.
 */
@isTest
private class PolicyJsonOverflowTest {
    @isTest
    static void test_handleElementary_writesSuppressedJsonToStaging() {
        // ---- Arrange ----
        Load_Identifier__c lid = new Load_Identifier__c(
            Name = 'TEST-POLICY-JSON-OVERFLOW-LID'
        );
        insert lid;

        ProdukziaWrapper.PoliciesRequest req = new ProdukziaWrapper.PoliciesRequest();
        req.loadIdentifierId = lid.Id;
        req.carrierId = '520004078'; // any VAT — no Account fixture, getCarrierId returns null; carrier is unused before stopTest
        req.chunkId = 'TEST-CHUNK-POLICY-JSON-OVERFLOW-001';
        req.payloadData = new List<ProdukziaWrapper.PolicyPayload>();

        ProdukziaWrapper.PolicyPayload p = new ProdukziaWrapper.PolicyPayload();
        p.MISPAR_POLISA_O_HESHBON = '12345';
        p.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        p.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '987654321';
        p.YeshutLakoach.SHEM_PRATI = ''; // parser-tried-empty: must be PRESERVED
        p.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        p.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = '987654321';
        req.payloadData.add(p);

        RestRequest restReq = new RestRequest();
        restReq.requestURI = '/services/apexrest/PoliciesProcessJSON/elementary';
        restReq.httpMethod = 'POST';
        restReq.requestBody = Blob.valueOf(JSON.serialize(req));
        RestResponse restResp = new RestResponse();
        RestContext.request = restReq;
        RestContext.response = restResp;

        // ---- Act ----
        // Assertions run BEFORE Test.stopTest() so they survive any failure in
        // PoliciesBatchProcessor.execute() (the async batch enqueued by
        // handleElementary). The insert into Policy_Staging__c happens
        // synchronously inside processJSON() before the batch is enqueued.
        Test.startTest();
        String responseBody = PoliciesBatchProcessorService.processJSON();

        // ---- Assert (BEFORE Test.stopTest) ----
        Policy_Staging__c staging = [
            SELECT Id, Policy_Json__c
            FROM Policy_Staging__c
            WHERE Load_Identifier__c = :lid.Id
            LIMIT 1
        ];

        System.assert(
            !staging.Policy_Json__c.contains(':null'),
            'After suppress fix, Policy_Json__c must carry NO :null markers. Got: ' +
            staging.Policy_Json__c
        );
        System.assert(
            staging.Policy_Json__c.contains('"SHEM_PRATI":""'),
            'Diagnostic preservation: parser-tried-empty SHEM_PRATI ("") must survive suppress. Got: ' +
            staging.Policy_Json__c
        );
        System.assert(
            staging.Policy_Json__c.contains(
                '"MISPAR_POLISA_O_HESHBON":"12345"'
            ),
            'Real value must survive. Got: ' + staging.Policy_Json__c
        );

        // Drain the batch queue. If execute() errors here from missing fixtures
        // unrelated to this test's bug-fix focus, that's a separate concern —
        // the assertions above already proved the suppress fix is wired right.
        Test.stopTest();
    }

    @isTest
    static void test_emptyPayload_suppressNullsCollapsesToBraces() {
        ProdukziaWrapper.PolicyPayload empty = new ProdukziaWrapper.PolicyPayload();
        String suppressed = JSON.serialize(empty, true);

        System.assertEquals(
            '{}',
            suppressed,
            'Empty payload under suppress must collapse to {}'
        );
        System.assertEquals(
            2,
            suppressed.length(),
            'Length must be exactly 2 for the all-null floor'
        );

        // Sanity contrast: default serialize emits every Apex field as :null
        String defaultSerialize = JSON.serialize(empty);
        System.assert(
            defaultSerialize.length() > 1000,
            'Default serialize must be substantially larger than suppress (anchor: ~1,249 chars). Got: ' +
            defaultSerialize.length()
        );
        System.assert(
            defaultSerialize.contains(':null'),
            'Default serialize must include :null markers on empty payload (regression guard). Got: ' +
            defaultSerialize
        );
    }

    @isTest
    static void test_suppressDropsNullFieldsButKeepsEmptyStrings() {
        ProdukziaWrapper.PolicyPayload p = new ProdukziaWrapper.PolicyPayload();
        p.MISPAR_POLISA_O_HESHBON = '12345';
        p.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        p.YeshutMevutach.SHEM_PRATI = ''; // parser-tried-empty
        p.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = '987654321'; // populated

        String result = JSON.serialize(p, true);

        System.assert(
            result.contains('"SHEM_PRATI":""'),
            'Parser-tried-empty diagnostic must survive suppress. Got: ' +
            result
        );
        System.assert(
            !result.contains('"YOM_GVIA"'),
            'Apex-default null YOM_GVIA must be dropped under suppress. Got: ' +
            result
        );
        System.assert(
            !result.contains(':null'),
            'No :null markers should appear under suppress. Got: ' + result
        );
        System.assert(
            result.contains('"MISPAR_POLISA_O_HESHBON":"12345"'),
            'Real value must survive. Got: ' + result
        );
    }

    @isTest
    static void test_serializeRoundTripIsIdempotent() {
        ProdukziaWrapper.PolicyPayload p = new ProdukziaWrapper.PolicyPayload();
        p.MISPAR_POLISA_O_HESHBON = '12345';
        p.PREMIUM = '1500';
        p.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        p.YeshutLakoach.SHEM_PRATI = 'דוד';
        p.Kisuim = new List<ProdukziaWrapper.Kisui>();
        ProdukziaWrapper.Kisui k = new ProdukziaWrapper.Kisui();
        k.SHEM_KISUI_YATZRAN = 'כיסוי בסיסי';
        p.Kisuim.add(k);

        String first = JSON.serialize(p, true);
        ProdukziaWrapper.PolicyPayload p2 = (ProdukziaWrapper.PolicyPayload) JSON.deserialize(
            first,
            ProdukziaWrapper.PolicyPayload.class
        );
        String second = JSON.serialize(p2, true);

        System.assertEquals(
            first,
            second,
            'suppress(deserialize(suppress(x))) must equal suppress(x)'
        );
    }

    @isTest
    static void test_richPayloadFitsCap_underSuppress() {
        ProdukziaWrapper.PolicyPayload p = new ProdukziaWrapper.PolicyPayload();
        p.MISPAR_POLISA_O_HESHBON = '12345678';
        p.MPR_MEFITZ_BE_YATZRAN = '999';
        p.PREMIUM = '1500';
        p.TAX = '50';
        p.NET_PREMIUM = '1450';
        p.HEADER_BRANCH = '78001';
        p.RECORD_TYPE = 'רכב מקיף';
        p.YeshutLakoach = new ProdukziaWrapper.YeshutLakoach();
        p.YeshutLakoach.MISPAR_ZIHUY_LAKOACH = '123456789';
        p.YeshutLakoach.SHEM_PRATI = 'דוד';
        p.YeshutLakoach.SHEM_MISHPACHA = 'כהן';
        p.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
        p.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = '123456789';
        p.YeshutMevutach.SHEM_PRATI = 'דוד';
        p.YeshutMevutach.SHEM_MISHPACHA = 'כהן';
        p.YeshutMevutach.SHEM_RECHOV = 'רוטשילד';
        p.YeshutMevutach.SHEM_YISHUV = 'תל אביב';
        p.Kisuim = new List<ProdukziaWrapper.Kisui>();
        for (Integer i = 0; i < 20; i++) {
            ProdukziaWrapper.Kisui kk = new ProdukziaWrapper.Kisui();
            kk.SHEM_KISUI_YATZRAN =
                'כיסוי חבילה אקסטרא הראל ' + String.valueOf(i + 1);
            kk.TAARICH_TCHILAT_KISUY = '2026-03-01';
            kk.TAARICH_TOM_KISUY = '2026-12-31';
            kk.SUG_MEVUTACH = '1';
            kk.YeshutMevutach = new ProdukziaWrapper.YeshutMevutach();
            kk.YeshutMevutach.MISPAR_ZIHUY_LAKOACH = '123456789';
            p.Kisuim.add(kk);
        }

        String result = JSON.serialize(p, true);

        System.assert(
            result.length() < 131072,
            'Realistic Harel-like payload (20 Kisuim) MUST fit the 131,072-char cap. Got length: ' +
            result.length()
        );
        // Empirical anchor: probe measured 4,359 on the same shape; allow generous headroom in case the empirical drifts.
        System.assert(
            result.length() < 30000,
            'Realistic 20-Kisui payload should be well under 30KB under suppress. Got: ' +
            result.length()
        );
    }
}