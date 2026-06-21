/**
 * @description Parses raw encoded pension fund track strings into structured identity values.
 *
 * Pension fund identity (VAT, KerenNo, InsuranceRoute) is encoded as a 30-character
 * numeric string stored across two Salesforce fields:
 *   - Life_Policy__c.Insurance_Track_In_The_Pension_Fund__c
 *   - Policy_Coverage__c.Code_Coverage_Appendix__c
 *
 * The two strings are merged char-by-char (non-zero wins), then fixed positions are parsed:
 *   [0-8]   VAT (9 chars)
 *   [18-26] KerenNo raw (9 chars, divide by 10000)
 *   [27-29] InsuranceRoute (3 chars)
 *
 * See: documents/calculator/vat_kerenNo_insuranceTrack-EXTRACTION.md
 */
public without sharing class PensionFundIdentityParser {
    /**
     * @description Merges track and coverage strings and extracts VAT, KerenNo, InsuranceRoute.
     * @param track  Insurance_Track_In_The_Pension_Fund__c value
     * @param coverage  Code_Coverage_Appendix__c value (may be blank)
     * @return Map with keys: 'VAT', 'KerenNo', 'InsuranceRoute'
     */
    public static Map<String, String> extractInsuranceRouteIdentity(
        String track,
        String coverage
    ) {
        Map<String, String> result = new Map<String, String>{
            'VAT' => '',
            'KerenNo' => '',
            'InsuranceRoute' => ''
        };
        try {
            if (String.isBlank(track)) {
                return result;
            }
            track = track.trim();
            Integer trackLen = track.length();

            // Pad coverage on the right with '0' to match track length
            String paddedCoverage = String.isBlank(coverage)
                ? ''
                : coverage.trim();
            while (paddedCoverage.length() < trackLen) {
                paddedCoverage += '0';
            }

            // Merge char by char: non-zero wins
            String merged = '';
            for (Integer i = 0; i < trackLen; i++) {
                String tc = track.substring(i, i + 1);
                String cc = paddedCoverage.substring(i, i + 1);
                merged += (tc != '0') ? tc : cc;
            }

            // Ensure at least 30 chars (right-pad if shorter)
            while (merged.length() < 30) {
                merged += '0';
            }

            String vat = merged.substring(0, 9);
            result.put('VAT', vat);

            // Check if everything after position 8 is zero (all-zeros edge case)
            String afterVat = merged.substring(9);
            Boolean allZeros = true;
            for (Integer i = 0; i < afterVat.length(); i++) {
                if (afterVat.substring(i, i + 1) != '0') {
                    allZeros = false;
                    break;
                }
            }

            if (allZeros) {
                // Edge case: no fund/route data -> InsuranceRoute = '0' (Not relevant)
                result.put('KerenNo', '');
                result.put('InsuranceRoute', '0');
                return result;
            }

            // KerenNo: positions 18-26 (9 chars), divide by 10000 to remove trailing zeros
            Long kerenNoRaw = Long.valueOf(merged.substring(18, 27));
            Long kerenNoVal = kerenNoRaw / 10000;
            result.put('KerenNo', String.valueOf(kerenNoVal));

            // InsuranceRoute: positions 27-29 (3 chars), parse as integer (strips leading zeros)
            Integer insuranceRouteVal = Integer.valueOf(
                merged.substring(27, 30)
            );
            result.put('InsuranceRoute', String.valueOf(insuranceRouteVal));
        } catch (Exception e) {
            System.debug(
                'PensionFundIdentityParser.extractInsuranceRouteIdentity error: ' +
                e.getMessage()
            );
        }
        return result;
    }
}