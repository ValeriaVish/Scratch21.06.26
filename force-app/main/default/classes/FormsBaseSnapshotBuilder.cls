/**
 * @description Base class with shared logic for building snapshots
 * Handles ContactInfo, Employer, RelatedPersons, and AdditionalBeneficiaries
 */
public abstract without sharing class FormsBaseSnapshotBuilder implements IFormsSnapshotBuilder {
    protected FormsIdGenerator idGenerator;

    /** Set by buildCurrentPolicySnapshot (CHANGE ops) so buildNewPolicySnapshot can read SF fields */
    protected Life_Policy__c existingPolicy;

    /** Set by FormsSnapshotService before building so buildNewPolicySnapshot can query Contact fields */
    public Id contactId;

    /**
     * Set by FormsSnapshotService before snapshot building begins (SOQL-free in builders).
     * Resolved via one of two paths:
     *   - VAT lookup: Pension sets formData.VAT from PENSION_FUND_DATA[kerenNo].vat
     *   - Account ID lookup: Risk stores the carrier Account ID in formData.ProducerID
     */
    public Account resolvedCarrier;

    /** Set by FormsSnapshotService for CHANGE ops: existed policy form data with MixPlans */
    public Map<String, Object> existedPolicyForm;

    /** Set by FormsSnapshotService: 'CHANGE' or 'TRANSFER' (null for NEW/ADD ops) */
    public String detectedChangeType;

    /** Set by FormsSnapshotService for TRANSFER ops: '11' = Cancelled, '3' = Cleared (null otherwise) */
    public String transferPolicyStatusId;

    public FormsBaseSnapshotBuilder() {
        this.idGenerator = new FormsIdGenerator();
    }

    /**
     * @description Evaluate TemporaryRisk boolean from Life_Policy__c date fields
     * - Both populated AND expiration not passed => true
     * - Only one populated => throw FormsException
     * - Neither populated => false
     */
    protected Boolean evaluateTemporaryRisk(
        Date effectiveDate,
        Date expirationDate
    ) {
        Boolean hasStart = effectiveDate != null;
        Boolean hasEnd = expirationDate != null;
        if (hasStart && hasEnd) {
            return expirationDate >= Date.today();
        }
        if (hasStart || hasEnd) {
            throw new FormsException(
                'TemporaryRisk: Both Effective Date and Expiration Date must be populated, or neither. ' +
                    'Effective: ' +
                    effectiveDate +
                    ', Expiration: ' +
                    expirationDate
            );
        }
        return false;
    }

    /**
     * @description Resolve ProducerId from the pre-loaded resolvedCarrier.
     *
     * No SOQL is executed here — resolvedCarrier is pre-loaded by FormsSnapshotService
     * via VAT (Pension) or carrier Account ID (Risk) before snapshot building begins.
     *
     * Always resolves from the NEW policy's carrier, which is correct for both
     * NEW and CHANGE operations (including fund migration where the carrier changes).
     */
    protected Integer resolveProducerId() {
        if (
            this.resolvedCarrier != null &&
            String.isNotBlank(this.resolvedCarrier.ProducerID_2TEAM__c)
        ) {
            return Integer.valueOf(this.resolvedCarrier.ProducerID_2TEAM__c);
        }

        throw new FormsException(
            'ProducerId could not be resolved: carrier not found. ' +
                'For Pension, ensure formData.VAT matches an Account with Vat_Number__c and ProducerID_2TEAM__c. ' +
                'For Risk, ensure formData.ProducerID is a valid carrier Account ID with ProducerID_2TEAM__c.'
        );
    }

    /**
     * @description Get PensionFundRoute (integer) from a policy form map.
     *
     * Reads the 'InsuranceRoute' key — the string value the LWC sends for both
     * newPolicyForm and existedPolicyForm (e.g. '101', '108', '113').
     * Returns null when the key is absent or blank, which tells callers to omit
     * the field entirely (API requirement: never send null).
     *
     * @param policyForm Form map containing InsuranceRoute (new or existed)
     * @return Integer Pension Fund Route, or null if not available
     */
    protected Integer getPensionFundRoute(Map<String, Object> policyForm) {
        if (policyForm == null) {
            return null;
        }
        Object routeValue = policyForm.get('InsuranceRoute');
        if (routeValue == null) {
            return null;
        }
        String routeStr = String.valueOf(routeValue).trim();
        if (String.isBlank(routeStr)) {
            return null;
        }
        try {
            return Integer.valueOf(routeStr);
        } catch (Exception e) {
            return null;
        }
    }

    /**
     * @description Resolve PolicyStatusId for the old/current policy in a CHANGE operation.
     * Reads the SF Policy_Status__c value from existedPolicyForm and maps it to the API enum.
     * Throws if existedPolicyForm is null — that indicates a broken call chain.
     */
    protected Integer resolveCurrentPolicyStatusId() {
        if (this.existedPolicyForm == null) {
            throw new FormsException(
                'existedPolicyForm is required to resolve PolicyStatusId for the current policy'
            );
        }
        String sfStatus = FormsEnumMapper.toStringOrDefault(
            this.existedPolicyForm.get('PolicyStatus'),
            null
        );
        return FormsEnumMapper.mapSfPolicyStatusToApiStatusId(sfStatus);
    }

    /**
     * @description Read a Decimal from existedPolicyForm with a 0.0 default.
     * Centralises the null-guard + toDecimalOrDefault pattern used across builders.
     */
    protected Decimal getExistedFormDecimal(String key) {
        if (this.existedPolicyForm == null) {
            return 0.0;
        }
        return FormsEnumMapper.toDecimalOrDefault(
            this.existedPolicyForm.get(key),
            0.0
        );
    }

    // Abstract methods for policy-specific logic
    public abstract Map<String, Object> buildNewPolicySnapshot(
        Map<String, Object> newPolicyForm,
        Map<String, Object> calculatorResults,
        String operationType,
        Integer parentPolicyId
    );

    public abstract Map<String, Object> buildCurrentPolicySnapshot(Id policyId);

    public abstract Integer getPolicyPresetId();

    public abstract Integer getPlanType();

    /**
     * @description Build client snapshot - shared implementation
     */
    public virtual Map<String, Object> buildClientSnapshot(
        Id contactId,
        Map<String, Object> newPolicyForm
    ) {
        Contact client = queryClientWithRelations(contactId);

        Map<String, Object> clientMap = new Map<String, Object>();
        clientMap.put('PersonId', 0);
        clientMap.put(
            'FirstName',
            FormsEnumMapper.toStringOrDefault(client.FirstName, '0')
        );
        clientMap.put(
            'LastName',
            FormsEnumMapper.toStringOrDefault(client.LastName, '0')
        );
        clientMap.put(
            'PID',
            FormsEnumMapper.toStringOrDefault(client.National_ID__c, '0')
        );

        // Birthdate: Required - throw error if null
        if (client.Birthdate == null) {
            throw new FormsException('Client birthdate is required for forms');
        }
        clientMap.put(
            'Birthdate',
            FormsEnumMapper.formatDateISO(client.Birthdate)
        );

        clientMap.put(
            'IsMale',
            FormsEnumMapper.mapGenderToIsMale(client.Gender__c)
        );
        clientMap.put(
            'FamilyStatus',
            FormsEnumMapper.mapFamilyStatus(client.Marital_Status__c)
        );
        clientMap.put(
            'IsSmoking',
            FormsEnumMapper.mapSmokerToIsSmoking(client.Smoker_Mandatory__c)
        );
        // FatherName: V1 field not yet created - omit entirely

        clientMap.put('MonthlyIncome', 0.0);
        clientMap.put('BaseSalary', 0.0);
        clientMap.put('AdditionalSalary', 0.0);
        clientMap.put('OtherSalary', 0.0);
        clientMap.put('AdditionalSalaryOption', 0);
        clientMap.put('OtherSalaryOption', 0);
        clientMap.put('DangerousHobbiesId', 0);
        clientMap.put('DangerousHobbies', '0');
        clientMap.put(
            'RetirementAge',
            FormsEnumMapper.toIntegerOrDefault(
                newPolicyForm.get('RetireAge'),
                0
            )
        );

        // Nested objects
        clientMap.put('ContactInfo', buildContactInfo(client));
        // BankDetailsData: V1 returns null - omit entirely

        // Employer: Always include (even if null, send the key)
        clientMap.put('Employer', buildEmployer(client.Account));

        // Use exactly what the agent saw and edited in the calculator form.
        // No silent SF queries — the form is the single source of truth for RelatedPersons.
        clientMap.put(
            'RelatedPersons',
            buildRelatedPersonsFromForm(newPolicyForm)
        );
        clientMap.put('AdditionalBeneficiaries', new List<Object>()); // Populated later from policy

        return clientMap;
    }

    /**
     * @description Build ContactInfo nested object - always include all fields
     */
    protected Map<String, Object> buildContactInfo(Contact c) {
        Map<String, Object> contactInfo = new Map<String, Object>();

        // Always add all fields (use "0" if not available)
        contactInfo.put(
            'StreetName',
            FormsEnumMapper.toStringOrDefault(c.MailingStreet, '0')
        );
        contactInfo.put(
            'HouseNumber',
            FormsEnumMapper.toStringOrDefault(c.House_Number__c, '0')
        );
        // POBox: V1 field not yet created - omit entirely
        contactInfo.put(
            'City',
            FormsEnumMapper.toStringOrDefault(c.MailingCity, '0')
        );
        // CityCode: V1 field not yet created - omit entirely
        contactInfo.put(
            'ZipCode',
            FormsEnumMapper.toStringOrDefault(c.MailingPostalCode, '0')
        );
        contactInfo.put(
            'HomePhoneNumber',
            FormsEnumMapper.toStringOrDefault(c.Phone, '0')
        );
        contactInfo.put(
            'WorkPhoneNumber',
            FormsEnumMapper.toStringOrDefault(c.OtherPhone, '0')
        );
        contactInfo.put(
            'CellPhoneNumber',
            FormsEnumMapper.toStringOrDefault(c.MobilePhone, '0')
        );
        contactInfo.put(
            'EmailAddress',
            FormsEnumMapper.toStringOrDefault(c.Email, '0')
        );
        contactInfo.put('EmailWorkAddress', '0');

        return contactInfo;
    }

    /**
     * @description Build ContactInfo from minimal Contact data (for related persons) - always include all fields
     */
    protected Map<String, Object> buildContactInfoFromContact(Contact c) {
        Map<String, Object> contactInfo = new Map<String, Object>();

        // Always add all available fields (use "0" if not available)
        contactInfo.put(
            'StreetName',
            FormsEnumMapper.toStringOrDefault(c.MailingStreet, '0')
        );
        // HouseNumber: Not queried for related persons - omit
        // POBox: V1 field not yet created - omit
        contactInfo.put(
            'City',
            FormsEnumMapper.toStringOrDefault(c.MailingCity, '0')
        );
        // CityCode: V1 field not yet created - omit
        // ZipCode: Not queried for related persons - omit
        contactInfo.put(
            'HomePhoneNumber',
            FormsEnumMapper.toStringOrDefault(c.Phone, '0')
        );
        // WorkPhoneNumber: Not queried for related persons - omit
        contactInfo.put(
            'CellPhoneNumber',
            FormsEnumMapper.toStringOrDefault(c.MobilePhone, '0')
        );
        contactInfo.put(
            'EmailAddress',
            FormsEnumMapper.toStringOrDefault(c.Email, '0')
        );
        // EmailWorkAddress: Not queried for related persons - omit

        return contactInfo;
    }

    /**
     * @description Build Employer nested object - always include all fields
     */
    protected Map<String, Object> buildEmployer(Account employer) {
        Map<String, Object> emp = new Map<String, Object>();

        if (employer == null) {
            // Return empty map with "0" values - no nulls allowed in payload
            emp.put('Name', '0');
            emp.put('CompanyNumber', '0');
            emp.put('CompanyContactInfo', new Map<String, Object>());
            return emp;
        }

        // Always include all fields
        emp.put('Name', FormsEnumMapper.toStringOrDefault(employer.Name, '0'));
        emp.put(
            'CompanyNumber',
            FormsEnumMapper.toStringOrDefault(employer.National_ID__c, '0')
        );
        // CollectiveNumber: V1 field not available - omit entirely

        // Company address - always include
        Map<String, Object> companyContactInfo = new Map<String, Object>();
        companyContactInfo.put(
            'StreetName',
            FormsEnumMapper.toStringOrDefault(employer.BillingStreet, '0')
        );
        // HouseNumber: V1 field not yet created - omit
        // POBox: V1 field not yet created - omit
        companyContactInfo.put(
            'City',
            FormsEnumMapper.toStringOrDefault(employer.BillingCity, '0')
        );
        // CityCode: V1 field not yet created - omit
        companyContactInfo.put(
            'ZipCode',
            FormsEnumMapper.toStringOrDefault(employer.BillingPostalCode, '0')
        );
        // HomePhoneNumber: Not applicable for company - omit
        companyContactInfo.put(
            'WorkPhoneNumber',
            FormsEnumMapper.toStringOrDefault(employer.Phone, '0')
        );
        // CellPhoneNumber: Not applicable for company - omit
        // EmailAddress: Not applicable for company - omit
        // EmailWorkAddress: Not applicable for company - omit

        emp.put('CompanyContactInfo', companyContactInfo);

        // V1: HR Contact not available - omit entirely

        return emp;
    }

    /**
     * @description Build BankDetailsData nested object
     * V1: Bank fields not yet created in SF - return null
     */
    protected Map<String, Object> buildBankDetails() {
        return null;
    }

    /**
     * @description Build RelatedPersons from the calculator form data.
     *
     * The LWC pre-populates RelatedPersons with the spouse (from Secondary_Insured__c)
     * and children (from Family_Member__c) before the agent opens the form.
     * The agent can edit, add, or remove entries. What is sent here is exactly
     * what the agent confirmed — no silent SF re-queries.
     *
     * Children have no linked SF Contact, so ContactInfo uses all-zeros.
     * Spouse ContactInfo is also simplified to zeros (agent-entered data only).
     *
     * @param newPolicyForm Form data from the calculator, keyed as LWC sends it
     * @return List of RelatedPerson maps in 2Team API structure
     */
    protected List<Map<String, Object>> buildRelatedPersonsFromForm(
        Map<String, Object> newPolicyForm
    ) {
        List<Map<String, Object>> result = new List<Map<String, Object>>();

        if (newPolicyForm == null) {
            return result;
        }

        Object rawList = newPolicyForm.get('RelatedPersons');
        if (rawList == null) {
            return result;
        }

        List<Object> formPersons = (List<Object>) rawList;
        for (Object entry : formPersons) {
            // When newPolicyForm arrives via @AuraEnabled, Apex deserializes nested
            // maps as Map<Object,Object> (Map<ANY,ANY>), not Map<String,Object>.
            // Re-serializing through JSON gives us a clean Map<String,Object>.
            Map<String, Object> src = (Map<String, Object>) JSON.deserializeUntyped(
                JSON.serialize(entry)
            );

            String birthdateStr = FormsEnumMapper.toStringOrDefault(
                src.get('Birthdate'),
                null
            );

            Map<String, Object> person = new Map<String, Object>();
            person.put('PersonId', 0);
            person.put(
                'FirstName',
                FormsEnumMapper.toStringOrDefault(src.get('FirstName'), '0')
            );
            person.put(
                'LastName',
                FormsEnumMapper.toStringOrDefault(src.get('LastName'), '0')
            );
            person.put(
                'PID',
                FormsEnumMapper.toStringOrDefault(src.get('Pid'), '0')
            );
            // Birthdate arrives as YYYY-MM-DD from lightning-input type="date"
            person.put(
                'Birthdate',
                FormsEnumMapper.convertISODateFormat(birthdateStr)
            );
            // isMale is a Boolean in LWC; Apex deserialises it as Boolean
            Object isMaleRaw = src.get('isMale');
            person.put(
                'IsMale',
                isMaleRaw instanceof Boolean ? (Boolean) isMaleRaw : true
            );
            // RelationToClient: '1' = Spouse, '2' = Child (string from LWC combobox)
            person.put(
                'RelationToClient',
                FormsEnumMapper.toIntegerOrDefault(
                    src.get('RelationToClient'),
                    0
                )
            );
            // ContactInfo: all-zeros — no linked SF Contact for children;
            // spouse ContactInfo is not required by the API at this stage.
            person.put('ContactInfo', buildZeroContactInfo());
            person.put('BaseSalary', 0.0);
            person.put('AdditionalSalary', 0.0);
            person.put('OtherSalary', 0.0);
            person.put('AdditionalSalaryOption', 0);
            person.put('OtherSalaryOption', 0);
            person.put('DangerousHobbiesId', 0);
            person.put('DangerousHobbies', '0');

            result.add(person);
        }

        return result;
    }

    /**
     * @description Build an all-zeros ContactInfo map for related persons.
     * Used when no SF Contact is linked (e.g. children, or form-only entries).
     */
    private Map<String, Object> buildZeroContactInfo() {
        return new Map<String, Object>{
            'StreetName' => '0',
            'HouseNumber' => '0',
            'City' => '0',
            'ZipCode' => '0',
            'HomePhoneNumber' => '0',
            'WorkPhoneNumber' => '0',
            'CellPhoneNumber' => '0',
            'EmailAddress' => '0',
            'EmailWorkAddress' => '0'
        };
    }

    /**
     * @description Build AdditionalBeneficiaries array from Insured_Person_on_Policy__c junction
     */
    protected List<Map<String, Object>> buildAdditionalBeneficiaries(
        Id policyId,
        Id mainContactId,
        Integer policyIdGenerated
    ) {
        List<Map<String, Object>> beneficiaries = new List<Map<String, Object>>();

        List<Insured_Person_on_Policy__c> insuredPersons = [
            SELECT
                Insured_Person__c,
                Insured_Person__r.FirstName,
                Insured_Person__r.LastName,
                Insured_Person__r.National_ID__c,
                Insured_Person__r.Birthdate,
                Insured_Person__r.GenderIdentity,
                Insured_Person__r.MailingStreet,
                Insured_Person__r.MailingCity,
                Insured_Person__r.Phone,
                Insured_Person__r.MobilePhone,
                Insured_Person__r.Email,
                Benefit_Share__c
            FROM Insured_Person_on_Policy__c
            WHERE
                Life_Policy__c = :policyId
                AND Insured_Person__c != :mainContactId
        ];

        for (Insured_Person_on_Policy__c ip : insuredPersons) {
            Contact beneficiary = ip.Insured_Person__r;
            Map<String, Object> ben = new Map<String, Object>();
            ben.put('AdditionalBeneficiaryId', idGenerator.nextBeneficiaryId());
            ben.put('PersonId', 0); // Main client
            ben.put('BeneficiaryPersonId', 0); // The beneficiary
            ben.put('PolicyId', policyIdGenerated); // The policy this beneficiary belongs to
            ben.put('PersonalRelationTypeId', 5); // Beneficiary enum
            ben.put('OtherRelationType', '0');
            ben.put('PercentageOfInsurancePayment', ip.Benefit_Share__c);
            ben.put('IsLegalBeneficiaries', true);

            // Nested Person object
            Map<String, Object> personObj = new Map<String, Object>();
            personObj.put('PersonId', 0);
            personObj.put(
                'FirstName',
                FormsEnumMapper.toStringOrDefault(beneficiary.FirstName, '0')
            );
            personObj.put(
                'LastName',
                FormsEnumMapper.toStringOrDefault(beneficiary.LastName, '0')
            );
            personObj.put(
                'PID',
                FormsEnumMapper.toStringOrDefault(
                    beneficiary.National_ID__c,
                    '0'
                )
            );
            personObj.put(
                'Birthdate',
                FormsEnumMapper.formatDateISO(beneficiary.Birthdate)
            );
            personObj.put(
                'IsMale',
                FormsEnumMapper.mapGenderToIsMale(beneficiary.GenderIdentity)
            );
            personObj.put(
                'ContactInfo',
                buildContactInfoFromContact(beneficiary)
            );

            ben.put('Person', personObj);

            beneficiaries.add(ben);
        }

        return beneficiaries;
    }

    /**
     * @description Query client with all needed relationships
     */
    protected Contact queryClientWithRelations(Id contactId) {
        return [
            SELECT
                Id,
                FirstName,
                LastName,
                National_ID__c,
                Birthdate,
                Gender__c,
                Marital_Status__c,
                Smoker_Mandatory__c,
                MailingStreet,
                House_Number__c,
                MailingCity,
                MailingPostalCode,
                Phone,
                OtherPhone,
                MobilePhone,
                Email,
                // V1: Bank fields and Father Name not queried (fields don't exist yet)
                Account.Id,
                Account.Name,
                Account.National_ID__c,
                Account.BillingStreet,
                Account.BillingCity,
                Account.BillingPostalCode,
                Account.Phone
            // V1: HR Contact not queried (field doesn't exist yet)
            FROM Contact
            WHERE Id = :contactId
            LIMIT 1
        ];
    }
}