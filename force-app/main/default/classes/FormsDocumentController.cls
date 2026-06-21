public class FormsDocumentController {
    public String fullName { get; set; }
    public String nationalId { get; set; }
    public String phone { get; set; }
    public String agencyName { get; set; }
    public String companyId { get; set; }
    public String signatureDataUrl { get; set; }
    public String signDate { get; set; }
    public Boolean hasSignature { get; set; }

    public FormsDocumentController() {
        fullName = '';
        nationalId = '';
        phone = '';
        agencyName = '';
        companyId = '';
        signatureDataUrl = '';
        signDate = '';
        hasSignature = false;
    }

    public PageReference init() {
        Map<String, String> params = ApexPages.currentPage().getParameters();

        fullName = params.containsKey('fullName') ? params.get('fullName') : '';
        nationalId = params.containsKey('nationalId')
            ? params.get('nationalId')
            : '';
        phone = params.containsKey('phone') ? params.get('phone') : '';
        agencyName = params.containsKey('agencyName')
            ? params.get('agencyName')
            : '';
        companyId = params.containsKey('companyId')
            ? params.get('companyId')
            : '';
        signatureDataUrl = params.containsKey('signature')
            ? params.get('signature')
            : '';
        signDate = params.containsKey('signDate')
            ? params.get('signDate')
            : Date.today().format();
        hasSignature = String.isNotBlank(signatureDataUrl);

        return null;
    }
}