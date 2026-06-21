/**
 * @description Unit tests for PensionFundIdentityParser.
 *
 * The parser is a pure function of two raw strings
 * (Insurance_Track_In_The_Pension_Fund__c and Code_Coverage_Appendix__c).
 * It never queries the database, so no DML or factory setup is needed.
 * Test data is constructed via buildTrackString() to make the encoding
 * transparent and verifiable without magic literals.
 *
 * The 30-character layout:
 *   [0-8]   VAT (9 chars)
 *   [9-17]  zeros (9 chars)
 *   [18-26] KerenNo × 10000, left-padded to 9 chars
 *   [27-29] InsuranceRoute, zero-padded to 3 chars
 */
@IsTest
private class PensionFundIdentityParserTest {
    // ─── String builders ────────────────────────────────────────────────────

    /**
     * Builds a 30-char encoded string from its logical parts.
     *
     * @param vat           9-char VAT number
     * @param kerenNo       fund number (multiplied by 10000, placed at [18-26])
     * @param insuranceRoute 0-999 route code (zero-padded to 3 digits at [27-29])
     */
    private static String buildTrackString(
        String vat,
        Integer kerenNo,
        Integer insuranceRoute
    ) {
        String kerenRaw = String.valueOf(kerenNo * 10000).leftPad(9, '0');
        String routeStr = String.valueOf(insuranceRoute).leftPad(3, '0');
        return vat + '000000000' + kerenRaw + routeStr;
    }

    private static Map<String, String> parse(String track, String coverage) {
        return PensionFundIdentityParser.extractInsuranceRouteIdentity(
            track,
            coverage
        );
    }

    // ─── Happy-path: three verified examples from the extraction spec ────────

    /**
     * Ex 1 — both fields together supply all data.
     * track carries VAT + InsuranceRoute; coverage carries VAT + KerenNo.
     * After merge: VAT=512245812, KerenNo=168, InsuranceRoute=101.
     */
    @IsTest
    static void testExample1_kerenNo168_route101() {
        String track = buildTrackString('512245812', 0, 101);
        String coverage = buildTrackString('512245812', 168, 0);

        Map<String, String> result = parse(track, coverage);

        System.assertEquals('512245812', result.get('VAT'), 'VAT mismatch');
        System.assertEquals('168', result.get('KerenNo'), 'KerenNo mismatch');
        System.assertEquals(
            '101',
            result.get('InsuranceRoute'),
            'InsuranceRoute mismatch'
        );
    }

    /**
     * Ex 2 — same split pattern; KerenNo=665, InsuranceRoute=113.
     */
    @IsTest
    static void testExample2_kerenNo665_route113() {
        String track = buildTrackString('512245812', 0, 113);
        String coverage = buildTrackString('512245812', 665, 0);

        Map<String, String> result = parse(track, coverage);

        System.assertEquals('512245812', result.get('VAT'), 'VAT mismatch');
        System.assertEquals('665', result.get('KerenNo'), 'KerenNo mismatch');
        System.assertEquals(
            '113',
            result.get('InsuranceRoute'),
            'InsuranceRoute mismatch'
        );
    }

    /**
     * Ex 3 — track carries only VAT (positions 18-29 all zeros);
     * coverage carries both KerenNo and InsuranceRoute.
     * KerenNo=1329, InsuranceRoute=100.
     */
    @IsTest
    static void testExample3_kerenNo1329_route100() {
        String track = buildTrackString('513173393', 0, 0);
        String coverage = buildTrackString('513173393', 1329, 100);

        Map<String, String> result = parse(track, coverage);

        System.assertEquals('513173393', result.get('VAT'), 'VAT mismatch');
        System.assertEquals('1329', result.get('KerenNo'), 'KerenNo mismatch');
        System.assertEquals(
            '100',
            result.get('InsuranceRoute'),
            'InsuranceRoute mismatch'
        );
    }

    // ─── InsuranceRoute = 000 ────────────────────────────────────────────────

    /**
     * InsuranceRoute encoded as 000 — Integer.valueOf('000') = 0.
     * KerenNo is non-zero so the all-zeros early-return branch is NOT taken.
     * Result should be InsuranceRoute = '0', KerenNo = '168'.
     */
    @IsTest
    static void testInsuranceRoute_000() {
        String track = buildTrackString('512245812', 168, 0);

        Map<String, String> result = parse(track, track);

        System.assertEquals('512245812', result.get('VAT'), 'VAT mismatch');
        System.assertEquals('168', result.get('KerenNo'), 'KerenNo mismatch');
        System.assertEquals(
            '0',
            result.get('InsuranceRoute'),
            'InsuranceRoute should be 0 for encoded 000'
        );
    }

    // ─── All-zeros edge case → no fund data ─────────────────────────────────

    /**
     * Everything after position 8 is zero — no fund or route data.
     * Parser early-returns with InsuranceRoute = '0', KerenNo = ''.
     */
    @IsTest
    static void testAllZerosAfterVat_noFundData() {
        String track = buildTrackString('512245812', 0, 0);
        String coverage = buildTrackString('000000000', 0, 0);

        Map<String, String> result = parse(track, coverage);

        System.assertEquals('512245812', result.get('VAT'), 'VAT mismatch');
        System.assertEquals(
            '',
            result.get('KerenNo'),
            'KerenNo should be empty'
        );
        System.assertEquals(
            '0',
            result.get('InsuranceRoute'),
            'InsuranceRoute should be 0'
        );
    }

    // ─── Blank / null inputs ─────────────────────────────────────────────────

    @IsTest
    static void testBlankTrack_returnsEmptyMap() {
        Map<String, String> result = parse('', null);

        System.assertEquals('', result.get('VAT'), 'VAT should be empty');
        System.assertEquals(
            '',
            result.get('KerenNo'),
            'KerenNo should be empty'
        );
        System.assertEquals(
            '',
            result.get('InsuranceRoute'),
            'InsuranceRoute should be empty'
        );
    }

    @IsTest
    static void testNullTrack_returnsEmptyMap() {
        Map<String, String> result = parse(null, null);

        System.assertEquals('', result.get('VAT'), 'VAT should be empty');
        System.assertEquals(
            '',
            result.get('KerenNo'),
            'KerenNo should be empty'
        );
        System.assertEquals(
            '',
            result.get('InsuranceRoute'),
            'InsuranceRoute should be empty'
        );
    }

    // ─── Coverage shorter than track → right-padded ──────────────────────────

    /**
     * Coverage is shorter than track — the parser pads it with '0' on the right.
     * Only the track's non-zero digits contribute to the merged result.
     */
    @IsTest
    static void testCoverageShorterThanTrack_paddedCorrectly() {
        String track = buildTrackString('512245812', 168, 101);
        String coverage = '512245812';

        Map<String, String> result = parse(track, coverage);

        System.assertEquals('512245812', result.get('VAT'), 'VAT mismatch');
        System.assertEquals('168', result.get('KerenNo'), 'KerenNo mismatch');
        System.assertEquals(
            '101',
            result.get('InsuranceRoute'),
            'InsuranceRoute mismatch'
        );
    }

    // ─── Null coverage treated as all-zeros ──────────────────────────────────

    @IsTest
    static void testNullCoverage_trackAloneIsEnough() {
        String track = buildTrackString('512245812', 168, 101);

        Map<String, String> result = parse(track, null);

        System.assertEquals('512245812', result.get('VAT'), 'VAT mismatch');
        System.assertEquals('168', result.get('KerenNo'), 'KerenNo mismatch');
        System.assertEquals(
            '101',
            result.get('InsuranceRoute'),
            'InsuranceRoute mismatch'
        );
    }

    // ─── Schema contract: guard against field definition changes ────────────

    /**
     * Asserts that the two fields the parser depends on still exist in the org,
     * are Text type, and are at least 30 characters wide.
     *
     * This test will fail if someone:
     *   - renames or deletes either field
     *   - changes the field type away from Text
     *   - shrinks the length below the 30-char minimum the encoding requires
     */
    @IsTest
    static void testFieldSchemaContract() {
        // Use typed field tokens — namespace-safe in both scratch orgs and subscriber orgs.
        // getMap() keys include the namespace prefix in a namespace-linked org, so we
        // avoid string lookups entirely and describe each field directly.
        Schema.DescribeFieldResult trackDesc = Life_Policy__c.Insurance_Track_In_The_Pension_Fund__c.getDescribe();

        Schema.DescribeFieldResult coverageDesc = Policy_Coverage__c.Code_Coverage_Appendix__c.getDescribe();

        // ── Life_Policy__c.Insurance_Track_In_The_Pension_Fund__c ─────────────
        System.assertEquals(
            Schema.DisplayType.String,
            trackDesc.getType(),
            'Insurance_Track_In_The_Pension_Fund__c must remain a Text field'
        );
        System.assert(
            trackDesc.getLength() >= 30,
            'Insurance_Track_In_The_Pension_Fund__c length must be >= 30 (encoded string is 30 chars). Current: ' +
            trackDesc.getLength()
        );

        // ── Policy_Coverage__c.Code_Coverage_Appendix__c ─────────────────────
        System.assertEquals(
            Schema.DisplayType.String,
            coverageDesc.getType(),
            'Code_Coverage_Appendix__c must remain a Text field'
        );
        System.assert(
            coverageDesc.getLength() >= 30,
            'Code_Coverage_Appendix__c length must be >= 30 (encoded string is 30 chars). Current: ' +
            coverageDesc.getLength()
        );
    }
}