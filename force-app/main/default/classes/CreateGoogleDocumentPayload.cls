public without sharing class CreateGoogleDocumentPayload {
    public string name { get; set; }
    public string record_id { get; set; }
    public List<FieldValue> values { get; set; }

    public CreateGoogleDocumentPayload(MortgageConsult consult) {
        values = new List<FieldValue>();
        this.name = consult.ownerName;
        this.record_id = consult.recordId;
        addValue(
            '!contractPrice',
            consult?.contractPrice <= 0
                ? null
                : String.valueOf(consult?.contractPrice) ?? null
        );
        addValue(
            '!Obligationtotal',
            consult?.allObligationSum <= 0
                ? null
                : String.valueOf(consult?.allObligationSum) ?? null
        );
        addValue(
            '!mortgageAllIncome',
            consult?.allIncomeSum <= 0
                ? null
                : String.valueOf(consult?.allIncomeSum) ?? null
        );
        addValue('!mortgageAssetCity', consult?.mortgageAssetCity ?? null);
        addValue('!mortgageOwnerName', consult?.ownerName ?? null);
        addValue(
            '!mortgageSumNeeded',
            consult?.mortgageSumNeeded <= 0
                ? null
                : String.valueOf(consult?.mortgageSumNeeded) ?? null
        );
        addValue('!mortgageOwnerEmail', consult?.ownerEmail ?? null);
        addValue(
            '!ObligationTotalFreeIncome',
            consult?.freeIncomeSum <= 0
                ? null
                : String.valueOf(consult?.freeIncomeSum) ?? null
        );
        addValue('!mortgageOwnerName', consult?.ownerName ?? null);
        addValue('!mortgageOwnerPhone', consult?.ownerPhoneNumber ?? null);
        addValue('!dealType', consult?.mortgageDealType ?? null);
        addValue(
            '!financingPercentage',
            String.valueOf(consult?.mortgageSumByContractPrice) == '0'
                ? null
                : String.valueOf(consult?.mortgageSumByContractPrice) ?? null
        );
    }

    public void addValue(Object key, Object value) {
        values.add(new FieldValue(key, value));
    }

    public CreateGoogleDocumentPayload populateBorrowers(
        List<MortgageBorrowerOrFamily> borrowers
    ) {
        integer loopLength = 1;
        for (integer i = 0; i <= loopLength; i++) {
            integer suffix = i + 1;
            MortgageBorrowerOrFamily borrower = borrowers.size() > i
                ? borrowers[i]
                : null;
            addValue('!fullNameBorrower' + suffix, borrower?.fullName ?? null);
            addValue(
                '!borrowerIdNumber' + suffix,
                borrower?.identificationNumber ?? null
            );
            addValue(
                '!borrowerIdIssueDate' + suffix,
                MortgageProcessUtil.getDateString(borrower?.idIssueDate) ?? null
            );
            addValue('!borrowergender' + suffix, borrower?.gender ?? null);
            addValue('!borrowerPhone' + suffix, borrower?.phone ?? null);
            addValue(
                '!borrowerBirthDate' + suffix,
                MortgageProcessUtil.getDateString(borrower?.birthDate) ?? null
            );
            addValue('!borrowerCity' + suffix, borrower?.borrowerCity ?? '');
            addValue(
                '!borrowerMertialStatus' + suffix,
                borrower?.maritalStatus ?? null
            );
            addValue(
                '!borrowerNoOfChildren' + suffix,
                String.valueOf(borrower?.numberOfChildren ?? null)
            );
            addValue('!borrowerEmail' + suffix, borrower?.email ?? '');
            addValue(
                '!borrowerStreet' + suffix,
                borrower?.borrowerStreet ?? null
            );
            addValue('!borrowerCity' + suffix, borrower?.borrowerCity ?? null);
        }
        return this;
    }

    public CreateGoogleDocumentPayload populateEmployments(
        List<MortgageEmploymentOrIncome> employments
    ) {
        integer loopLength = 2;

        for (integer i = 0; i <= loopLength; i++) {
            integer suffix = i + 1;
            MortgageEmploymentOrIncome empl = employments.size() > i
                ? employments[i]
                : null;
            addValue(
                '!familyMembername' + suffix,
                empl?.familyMembersName ?? null
            );
            addValue('!RecordType' + suffix, empl?.recordTypeName ?? null);
            addValue('!Employer' + suffix, empl?.employer ?? null);
            addValue('!role' + suffix, empl?.role ?? null);
            addValue(
                '!monthlyIncome' + suffix,
                String.valueOf(empl?.monthlyIncome ?? null)
            );
            addValue(
                '!startWorkDay' + suffix,
                MortgageProcessUtil.getDateString(empl?.startWorkDate) ?? null
            );
        }
        return this;
    }

    public CreateGoogleDocumentPayload populateBankAccounts(
        List<MortgageBankAccount> bankAccounts
    ) {
        integer loopLength = 2;

        for (integer i = 0; i <= loopLength; i++) {
            integer suffix = i + 1;
            MortgageBankAccount bank = (bankAccounts.size() > i)
                ? bankAccounts[i]
                : null;
            addValue(
                '!borrowerBankOwnerName' + suffix,
                bank?.bankAccountOwner ?? null
            );
            addValue(
                '!borrowerBankName' + suffix,
                bank?.bankAccountName ?? null
            );
            addValue('!borrowerBankBranch' + suffix, bank?.bankBranch ?? null);
        }
        return this;
    }

    public CreateGoogleDocumentPayload populateExistingObligation(
        List<MortgageExistingObligation> obligations
    ) {
        integer loopLength = 2;
        for (integer i = 0; i <= loopLength; i++) {
            MortgageExistingObligation obl = obligations.size() > i
                ? obligations[i]
                : null;
            integer suffix = i + 1;
            addValue(
                '!borrowerObligationType' + suffix,
                obl?.obligationType ?? null
            );
            addValue(
                '!borrowerObligationDescription' + suffix,
                obl?.description ?? ''
            );
            addValue(
                '!borrowerBalance' + suffix,
                String.valueOf(obl?.balanceSum ?? null)
            );
            addValue(
                '!borrowerObligationMonthlyPayment' + suffix,
                String.valueOf(obl?.monthlyPayment ?? null)
            );
            addValue(
                '!borrowerObligationEndDate' + suffix,
                MortgageProcessUtil.getDateString(obl?.obligationEndDate) ??
                    null
            );
        }
        return this;
    }
}