/**
 * @description Factory to get appropriate builder based on policy type
 */
public without sharing class FormsSnapshotBuilderFactory {
    /**
     * @description Get builder instance based on policy type
     * @param policyType 'Risk' or 'Pension'
     * @return IFormsSnapshotBuilder implementation
     */
    public static IFormsSnapshotBuilder getBuilder(String policyType) {
        if (policyType == 'Risk') {
            return new FormsRiskSnapshotBuilder();
        } else if (policyType == 'Pension') {
            return new FormsPensionSnapshotBuilder();
        } else if (
            policyType == 'ProvidentFund' ||
            policyType == 'InvestmentProvidentFund'
        ) {
            return new FormsProvidentFundSnapshotBuilder();
        } else if (policyType == 'EducationFund') {
            return new FormsEducationFundSnapshotBuilder();
        }
        throw new FormsException('Unknown policy type: ' + policyType);
    }
}