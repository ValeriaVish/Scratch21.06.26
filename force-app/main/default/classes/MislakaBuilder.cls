public class MislakaBuilder {
    @InvocableMethod(
        label='Update Releted - Convert Contact Flow'
        description='Update all releted records to Household&Insured Person when lead converted'
    )
    public static void updateRelated(List<InputWrapper> inputs) {
        if (inputs.isEmpty())
            return;
        Id recordId = inputs[0].recordId;
        Id contactId = inputs[0].contactId;
        Id housholdId = inputs[0].housholdId;

        // For each object, delete all with this policy as parent
        List<SObject> toUpdate = new List<SObject>();

        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Power_of_Attorney_Details__c
                WHERE Potential__c = :recordId AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Other_Balances__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Liquidity_and_Benefit__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Period_Balance_Details__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Balance_Details_for_End_of_Previous_Year__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Reported_Month_Actual_Expenses__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Arrears__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Withdrawal_Transfer__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Deposit_Details_from_Start_of_Year__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Annual_Deposits__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Details_of_Last_Deposit__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Last_Deposit_Details__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Balance_Detail__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Retirement_Balance__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Loan__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Contact__c
                FROM Policy_Coverage__c
                WHERE Potential__c = :recordId AND Contact__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Claim__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Kupa__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Yield__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Collection__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Employment_Detail__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Deposit__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Investment_Route__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Management_Fee__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Balance__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );
        toUpdate.addAll(
            [
                SELECT Id, Insured_Person__c
                FROM Claim__c
                WHERE
                    Finance_Consult__c = :recordId
                    AND Insured_Person__c = NULL
            ]
        );

        for (SObject record : toUpdate) {
            if (record instanceof Policy_Coverage__c) {
                record.put('Contact__c', contactId);
            } else {
                record.put('Insured_Person__c', contactId);
            }
            record.put('Household__c', housholdId);
        }

        handleUpdate(toUpdate);
    }

    private static void handleUpdate(List<SObject> records) {
        if (!records.isEmpty()) {
            // Uniqueness: only one instance per Id!
            Map<String, Map<Id, SObject>> groupedByTypeAndId = new Map<String, Map<Id, SObject>>();
            for (SObject sobj : records) {
                String typeName = String.valueOf(sobj.getSObjectType());
                if (!groupedByTypeAndId.containsKey(typeName)) {
                    groupedByTypeAndId.put(typeName, new Map<Id, SObject>());
                }
                groupedByTypeAndId.get(typeName).put(sobj.Id, sobj);
            }

            // Now for each SObject type, do the delete
            for (String typeName : groupedByTypeAndId.keySet()) {
                List<SObject> uniqueRecordsOfType = new List<SObject>(
                    groupedByTypeAndId.get(typeName).values()
                );
                if (!uniqueRecordsOfType.isEmpty()) {
                    Database.SaveResult[] results = Database.update(
                        uniqueRecordsOfType,
                        false // allOrNone = false
                    );
                    System.Debug(results);
                }
            }
        }
    }

    public class InputWrapper {
        @InvocableVariable(
            label='Record ID(Finance Consult)'
            description='The Record ID that created'
            required=true
        )
        public Id recordId;
        @InvocableVariable(
            label='Contact ID'
            description='The Contact ID that created'
            required=true
        )
        public Id contactId;
        @InvocableVariable(
            label='Houshold ID'
            description='The Houshold ID that created'
            required=true
        )
        public Id housholdId;
    }

    public List<SObject> deleteRelatedPolicyChildren(Set<Id> policyIds) {
        List<SObject> toDelete = new List<SObject>();

        toDelete.addAll(
            [
                SELECT Id
                FROM Insured_Person_on_Policy__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Power_of_Attorney_Details__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Other_Balances__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Liquidity_and_Benefit__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Period_Balance_Details__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Balance_Details_for_End_of_Previous_Year__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Reported_Month_Actual_Expenses__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Arrears__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Withdrawal_Transfer__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Deposit_Details_from_Start_of_Year__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Annual_Deposits__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Details_of_Last_Deposit__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Last_Deposit_Details__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Balance_Detail__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Retirement_Balance__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Loan__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Policy_Coverage__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Claim__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Kupa__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Yield__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Collection__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Employment_Detail__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Deposit__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Investment_Route__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Management_Fee__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );
        toDelete.addAll(
            [
                SELECT Id
                FROM Balance__c
                WHERE Life_Policy__c IN :policyIds AND IsDeleted != TRUE
            ]
        );

        return toDelete;
    }

    public Account createAccountFromContact(Contact contact) {
        if (contact == null || String.isBlank(contact.National_ID__c)) {
            return null;
        }
        Account acc = new Account();

        Id householdRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Household')
            .getRecordTypeId();

        acc.RecordTypeId = householdRecordTypeId;

        // Name from Contact: LastName + FirstName + ' - משק בית' (like PratBuilder)
        String lastName = contact.LastName != null ? contact.LastName : '';
        String firstName = contact.FirstName != null ? contact.FirstName : '';
        if (String.isNotBlank(lastName) || String.isNotBlank(firstName)) {
            acc.Name = lastName + ' ' + firstName + ' - משק בית';
        } else {
            acc.Name = 'משק בית';
        }

        acc.National_ID__c = contact.National_ID__c;
        acc.Batch_External_ID__c = contact.National_ID__c;

        return acc;
    }

    public Account createAccount(MislakaWrapper.YeshutLakoach lakoach) {
        if (
            lakoach.MISPAR_ZIHUY_LAKOACH == null ||
            lakoach.MISPAR_ZIHUY_LAKOACH == ''
        ) {
            return null;
        }
        Account acc = new Account();

        Id householdRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Household')
            .getRecordTypeId();

        acc.RecordTypeId = householdRecordTypeId;

        if (lakoach.SHEM_PRATI != null && lakoach.SHEM_MISHPACHA != null) {
            acc.Name = lakoach.SHEM_MISHPACHA;
        }

        if (lakoach.MISPAR_ZIHUY_LAKOACH != null) {
            acc.National_ID__c = lakoach.MISPAR_ZIHUY_LAKOACH;
            acc.Batch_External_ID__c = lakoach.MISPAR_ZIHUY_LAKOACH;
        }

        return acc;
    }

    public Contact createContact(
        MislakaWrapper.YeshutLakoach lakoach,
        Account account
    ) {
        if (
            lakoach.MISPAR_ZIHUY_LAKOACH == null ||
            lakoach.MISPAR_ZIHUY_LAKOACH == ''
        ) {
            return null;
        }

        Contact insured = new Contact();
        Id clientRecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
            .get('Client')
            .getRecordTypeId();

        insured.RecordTypeId = clientRecordTypeId;

        if (account.Id != null) {
            insured.Household__c = account.Id;
        } else {
            insured.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (lakoach.MISPAR_ZIHUY_LAKOACH != null) {
            insured.Batch_External_ID__c = lakoach.MISPAR_ZIHUY_LAKOACH;
            insured.National_ID__c = lakoach.MISPAR_ZIHUY_LAKOACH;
        }

        if (String.isEmpty(lakoach.SHEM_MISHPACHA)) {
            insured.LastName = ' - ' + lakoach.MISPAR_ZIHUY_LAKOACH;
        } else {
            insured.LastName = lakoach.SHEM_MISHPACHA;
        }

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(lakoach)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'SHEM_PRATI' => 'FirstName',
            'SHEM_MISHPACHA' => 'LastName',
            'MIN' => 'Gender__c',
            'MATZAV_MISHPACHTI' => 'Marital_Status__c',
            'MISPAR_TELEPHONE_KAVI' => 'Mobile__c',
            'SHEM_YISHUV' => 'MailingCity',
            'SHEM_RECHOV' => 'MailingStreet',
            'MIKUD' => 'MailingPostalCode',
            'MISPAR_TELEPHONE_KAVI' => 'MobilePhone'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'MISPAR_BAIT' => 'House_Number__c'
        };

        Map<String, String> dateFields = new Map<String, String>{
            'TAARICH_LEYDA' => 'Birthdate'
        };

        setStringFields(insured, payloadMap, stringFields);
        setDecimalFields(insured, payloadMap, decimalFields);
        setDateFields(insured, payloadMap, dateFields);

        return insured;
    }

    public List<Sobject> handleEmployer(
        MislakaWrapper.YeshutMaasik maasik,
        Contact insured,
        Life_Policy__c policy,
        Load_Identifier__c log,
        Account existEmployer
    ) {
        List<SObject> objectsToReturned = new List<SObject>();
        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(maasik)
        );
        Account employer = new Account();
        if (existEmployer == null) {
            Id employerRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
                .get('Employer')
                .getRecordTypeId();

            employer = new Account();
            if (insured != null) {
                if (String.isNotBlank(insured.Id)) {
                    employer.Employee__c = insured.Id;
                } else if (String.isNotBlank(insured.Batch_External_ID__c)) {
                    employer.Employee__r = new Contact(
                        Batch_External_ID__c = insured.Batch_External_ID__c
                    );
                }
            }
            employer.RecordTypeId = employerRecordTypeId;

            if (maasik.MISPAR_MEZAHE_MAASIK != null) {
                employer.National_ID__c = maasik.MISPAR_MEZAHE_MAASIK;
                employer.Batch_External_ID__c = maasik.MISPAR_MEZAHE_MAASIK;
            }

            employer.Name = (maasik.SHEM_MAASIK != null &&
                !String.isEmpty(maasik.SHEM_MAASIK.trim()))
                ? maasik.SHEM_MAASIK
                : 'מעסיק ללא שם';

            if (!String.isEmpty(maasik.MPR_MAASIK_BE_YATZRAN)) {
                employer.Employer_Number_in_Carrier__c = maasik.MPR_MAASIK_BE_YATZRAN;
            }
            if (!String.isEmpty(maasik.SUG_MEZAHE_MAASIK)) {
                employer.Employer_ID_Type__c = maasik.SUG_MEZAHE_MAASIK;
            }
            if (!String.isEmpty(maasik.MISPAR_TIK_NIKUIIM)) {
                employer.Deductions_File_Number__c = maasik.MISPAR_TIK_NIKUIIM;
            }
            if (!String.isEmpty(maasik.SHEM_RECHOV)) {
                employer.ShippingStreet = maasik.SHEM_RECHOV;
            }
            if (!String.isEmpty(maasik.ERETZ)) {
                employer.ShippingCountry = maasik.ERETZ;
            }
            if (!String.isEmpty(maasik.SHEM_YISHUV)) {
                employer.ShippingStreet = maasik.SHEM_YISHUV;
            }
            if (!String.isEmpty(maasik.MIKUD)) {
                employer.ShippingPostalCode = maasik.MIKUD;
            }

            if (insured != null) {
                if (String.isNotBlank(insured.Id)) {
                    employer.Employee__c = insured.Id;
                } else if (String.isNotBlank(insured.Batch_External_ID__c)) {
                    employer.Employee__r = new Contact(
                        Batch_External_ID__c = insured.Batch_External_ID__c
                    );
                }
            }

            if (employer != null) {
                objectsToReturned.add(employer);
            }
        } else {
            employer = existEmployer;
        }
        Employer_to_Life_Policy__c employerToLifePolicy = new Employer_to_Life_Policy__c();
        if (policy != null && String.isNotBlank(policy.Id)) {
            employerToLifePolicy.Life_Policy__c = policy.Id;
        } else if (
            policy != null && String.isNotBlank(policy.Batch_External_ID__c)
        ) {
            employerToLifePolicy.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }
        if (String.isNotBlank(employer.Id)) {
            employerToLifePolicy.Employer__c = employer.Id;
        } else if (String.isNotBlank(employer.Batch_External_ID__c)) {
            employerToLifePolicy.Employer__r = new Account(
                Batch_External_ID__c = employer.Batch_External_ID__c
            );
        }
        if (employer.Id != null) {
            employerToLifePolicy.Employer__c = employer.Id;
        }

        Map<String, String> stringFields = new Map<String, String>{
            'MISPAR_MEZAHE_MAASIK' => 'Employer_Identifier_Number__c',
            'SUG_MEZAHE_MAASIK' => 'Employer_Identifier_Type__c',
            'MISPAR_TIK_NIKUIIM' => 'Deductions_File_Number__c'
        };
        if (employerToLifePolicy != null) {
            setStringFields(employerToLifePolicy, payloadMap, stringFields);
            objectsToReturned.add(employerToLifePolicy);
        }
        if (log.Potential__c != null) {
            Employer_to_Lead__c employerToLead = new Employer_to_Lead__c();
            employerToLead.Lead__c = log.Potential__c;
            objectsToReturned.add(employerToLead);
        }

        return objectsToReturned;
    }

    public List<Sobject> handleInsuredPersonOnPolicy(
        MislakaWrapper.Mutav mutav,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Load_Identifier__c log
    ) {
        List<SObject> objectsToReturned = new List<SObject>();

        if (mutav == null || String.isBlank(mutav.MISPAR_ZIHUY_MUTAV)) {
            return new List<SObject>();
        }

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(mutav)
        );

        if (contact == null) {
            contact = new Contact();
            Id clientRecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByDeveloperName()
                .get('Client')
                .getRecordTypeId();

            contact.RecordTypeId = clientRecordTypeId;

            if (account.Id != null) {
                contact.Household__c = account.Id;
            } else {
                contact.Household__r = new Account(
                    Batch_External_ID__c = account.Batch_External_ID__c
                );
            }
            if (mutav.MISPAR_ZIHUY_MUTAV != null) {
                contact.Batch_External_ID__c = mutav.MISPAR_ZIHUY_MUTAV;
                contact.National_ID__c = mutav.MISPAR_ZIHUY_MUTAV;
            }

            if (mutav.SHEM_PRATI_MUTAV != null) {
                contact.FirstName = mutav.SHEM_PRATI_MUTAV;
            }

            if (!String.isBlank(mutav.SHEM_MISHPACHA_MUTAV)) {
                contact.LastName = mutav.SHEM_MISHPACHA_MUTAV;
            } else {
                contact.LastName = ' - ' + mutav.MISPAR_ZIHUY_MUTAV;
            }

            objectsToReturned.add(contact);
        }

        Insured_Person_on_Policy__c insuredPersonOnPolicyRecord = new Insured_Person_on_Policy__c();

        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            insuredPersonOnPolicyRecord.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                insuredPersonOnPolicyRecord.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                insuredPersonOnPolicyRecord.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            insuredPersonOnPolicyRecord.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            insuredPersonOnPolicyRecord.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (insuredPersonOnPolicyRecord != null) {
            objectsToReturned.add(insuredPersonOnPolicyRecord);
        }
        return objectsToReturned;
    }

    public Life_Policy__c createPolicy(
        MislakaWrapper.Policy payloadObj,
        Account account,
        Contact contact,
        Life_Policy__c existPolicy,
        Account carrier,
        Id policyRecordTypeId,
        Map<String, Agent_Number__c> agentsByAgentNumber,
        Load_Identifier__c log,
        String source
    ) {
        String agentNumber;
        String policyName = '';
        if (
            policyRecordTypeId != null &&
            Schema.SObjectType.Life_Policy__c.getRecordTypeInfosById()
                .containsKey(policyRecordTypeId)
        ) {
            String policyDevName = Schema.SObjectType.Life_Policy__c.getRecordTypeInfosById()
                .get(policyRecordTypeId)
                .getDeveloperName();
            Map<String, String> hebrewNames = new Map<String, String>{
                'Executive_Insurance' => 'ביטוח מנהלים',
                'Pension_Fund' => 'קרן פנסיה',
                'Provident_Funds' => 'קופת גמל',
                'Education_Fund' => 'קרן השתלמות',
                'Savings_Plan' => 'תכנית חיסכון',
                'Loss_of_Working_Capacity' => 'אובדן כושר עבודה',
                'Mortgage_Risk' => 'ריסק משכנתא',
                'Risk' => 'ריסק',
                'Investment_Provident_Fund' => 'קופת גמל להשקעה'
            };
            policyName = hebrewNames.containsKey(policyDevName)
                ? hebrewNames.get(policyDevName)
                : policyDevName;
        }
        // Plan name from the Mislaka payload is more specific than the record-type
        // category; prefer it when available.
        if (!String.isBlank(payloadObj.SHEM_TOCHNIT)) {
            policyName = payloadObj.SHEM_TOCHNIT;
        }

        Life_Policy__c policy = (existPolicy != null)
            ? existPolicy
            : new Life_Policy__c();

        try {
            agentNumber = String.valueOf(
                Decimal.valueOf(payloadObj.MPR_MEFITZ_BE_YATZRAN)
            );
        } catch (Exception e) {
        }

        Agent_Number__c agentNumberRecord;
        if (agentsByAgentNumber != null) {
            agentNumberRecord = agentsByAgentNumber.get(agentNumber);
        }

        // Set source from caller (e.g., 'Mislaka', 'Mislaka_2100', 'Insurance Company')
        policy.Source__c = source;

        if (agentNumberRecord != null) {
            policy.Agent_Code_In_Carrier__c = String.valueOf(
                agentNumberRecord.Agent_Number_in_the_Insure__c
            );
            policy.Agent__c = agentNumberRecord.Contact_Person_Joint_Agent_Name__c;
            policy.Agent_Number__c = agentNumberRecord.Id;
        } else {
            policy.Agent_Code_In_Carrier__c = payloadObj.MPR_MEFITZ_BE_YATZRAN;
        }

        if (carrier != null) {
            policy.Carrier__c = carrier.Id;
        }

        if (policyRecordTypeId != null) {
            policy.RecordTypeId = policyRecordTypeId;
        }

        policy.Name = policyName;
        if (existPolicy == null) {
            if (log != null && log.Potential__c != null) {
                policy.Potential__c = log.Potential__c;
            }
            if (account != null && String.isNotBlank(account.Id)) {
                if (policy.Household__c == null) {
                    policy.Household__c = account.Id;
                }
            } else if (
                account != null &&
                String.isNotBlank(account.Batch_External_ID__c)
            ) {
                if (policy.Household__c == null) {
                    policy.Household__r = new Account(
                        Batch_External_ID__c = account.Batch_External_ID__c
                    );
                }
            }

            if (
                log != null &&
                log.Event_Type__c == '9100' &&
                log.Insured_Person__c != null
            ) {
                if (
                    policy.Insured_Person__c == null &&
                    log.Insured_Person__c != null
                ) {
                    policy.Insured_Person__c = log.Insured_Person__c;
                }
            } else {
                if (contact != null && String.isNotBlank(contact.Id)) {
                    if (policy.Insured_Person__c == null) {
                        policy.Insured_Person__c = contact.Id;
                    }
                } else if (
                    contact != null &&
                    String.isNotBlank(contact.Batch_External_ID__c)
                ) {
                    if (policy.Insured_Person__c == null) {
                        policy.Insured_Person__r = new Contact(
                            Batch_External_ID__c = contact.Batch_External_ID__c
                        );
                    }
                }
            }
        }

        if (payloadObj.MISPAR_POLISA_O_HESHBON != null) {
            policy.Policy_Number__c = payloadObj.MISPAR_POLISA_O_HESHBON;
        }
        if (payloadObj.MISPAR_POLISA_NAKI != null) {
            policy.Batch_External_ID__c = payloadObj.MISPAR_POLISA_NAKI;
            policy.Policy_Number_Normalized__c = payloadObj.MISPAR_POLISA_NAKI;
        }

        // Convert payloadObj to a Map<String, Object>
        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(payloadObj)
        );

        // Mapping string fields
        Map<String, String> stringFields = new Map<String, String>{
            'SHEM_TOCHNIT' => 'Program_Name__c',
            'ASMACHTA_MEKORIT' => 'Reference_No__c',
            'SUG_KEREN_PENSIA' => 'Fund_Type__c',
            'PENSIA_VATIKA_O_HADASHA' => 'Old_Pension_Plan__c',
            'STATUS_POLISA_O_CHESHBON' => 'Policy_Status__c',
            'SUG_POLISA' => 'Policy_Type__c',
            'SUG_TOCHNIT_O_CHESHBON' => 'Program_Type__c',
            'AZMADA_LEALVAHA' => 'Linkage_Loan_Terms__c',
            'KOLEL_ZAKAUT_AGACH' => 'Includes_Eligibility_Bonds__c',
            'TIKUN_190' => 'Amendment_190__c',
            'KAYAM_KISUY_HIZONI' => 'External_Insurance_Coverage__c',
            'KISUY_ISHY_KVOZATI' => 'Individual_Or_Group__c',
            'MISGERET_MAS' => 'Tax_Framework_Code__c',
            'HUTAL_IKUL' => 'Hutal_Ikul__c',
            'HUTAL_SHIABUD' => 'Was_Lien_Imposed__c',
            'AVTACHT_TESOA' => 'Have_Guaranteed_Yield__c',
            'SHEM_MASLUL_HABITUAH' => 'Name_Of_The_Insurance_Route__c',
            'MASLUL_BITUACH_BAKEREN_PENSIA' => 'Insurance_Track_In_The_Pension_Fund__c'
        };

        // Mapping decimal fields
        Map<String, String> decimalFields = new Map<String, String>{
            'MADAD_BASIS' => 'Base_Index__c',
            'SHIOR_AGACH_MEUADOT' => 'Rate_Designated_Bonds__c',
            'MISPAR_GIMLAOT' => 'Number_of_pensions__c'
        };

        // Mapping date fields
        Map<String, String> dateFields = new Map<String, String>{
            'TAARICH_NECHONUT' => 'Data_Validity_Date__c',
            'TAARICH_HITZTARFUT_MUTZAR' => 'First_Joining_Date__c',
            'TAARICH_HITZTARFUT_RISHON' => 'First_Joining_Date__c',
            'TAARICH_IDKUN_STATUS' => 'Date_Status_Updated__c',
            'TAARICH_TCHILA_RISK_ZMANI' => 'Effective_Date_Temporary_Risk__c',
            'TOM_TOKEF_RISK_ZMANI' => 'Expiration_Date_Temporary_Risk__c',
            'TAARICH_ACHRON_MOTAV_MUVET' => 'Last_Date_beneficiaries_In_Death_Case__c',
            'TAARICH_CIUM_AVTACHT_TESOA' => 'Expiration_Date_Guaranteed_Yield__c'
        };

        // Set values using helper methods
        setStringFields(policy, payloadMap, stringFields);
        setDecimalFields(policy, payloadMap, decimalFields);
        setDateFields(policy, payloadMap, dateFields);
        return policy;
    }

    public Policy_Coverage__c createCover(
        MislakaWrapper.Kisui coverData,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log,
        String source
    ) {
        Policy_Coverage__c cover = new Policy_Coverage__c();
        // Set source from caller (e.g., 'Mislaka', 'Mislaka_2100', 'Insurance Company')
        cover.Source__c = source;

        if (log != null && log.Potential__c != null) {
            cover.Potential__c = log.Potential__c;
        }

        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            cover.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            cover.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (
            log != null &&
            log.Event_Type__c == '9100' &&
            log.Insured_Person__c != null
        ) {
            cover.Contact__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                cover.Contact__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                cover.Contact__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            cover.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            cover.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            cover.Carrier__c = carrier.Id;
        }

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(coverData)
        );

        String shortenName = getFirstWords(coverData.SHEM_KISUI_YATZRAN, 4);
        if (shortenName != null && shortenName.length() <= 255) {
            cover.Name = shortenName;
        }

        Map<String, String> stringFields = new Map<String, String>{
            'MISPAR_KISUI_BE_YATZRAN' => 'Code_Coverage_Appendix__c',
            'SHEM_KISUI_YATZRAN' => 'ProFin__Insurance_Plan_Name__c',
            'SUG_KISUI_ETZEL_YATZRAN' => 'Coverage_Type_At_Carrier__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{};

        Map<String, String> dateFields = new Map<String, String>{};

        // Set values using helper methods
        setStringFields(cover, payloadMap, stringFields);
        setDecimalFields(cover, payloadMap, decimalFields);
        setDateFields(cover, payloadMap, dateFields);

        // --- Handle KisuiBKerenPensia OR PirteiKisuiBeMutzar ---
        Map<String, Object> pensiaMap;
        Map<String, Object> mutzarMap;
        if (
            payloadMap.containsKey('KisuiBKerenPensia') &&
            payloadMap.get('KisuiBKerenPensia') != null &&
            coverData.KisuiBKerenPensia != null
        ) {
            pensiaMap = (Map<String, Object>) payloadMap.get(
                'KisuiBKerenPensia'
            );
        }

        if (
            payloadMap.containsKey('PirteiKisuiBeMutzar') &&
            payloadMap.get('PirteiKisuiBeMutzar') != null &&
            coverData.PirteiKisuiBeMutzar != null
        ) {
            mutzarMap = (Map<String, Object>) payloadMap.get(
                'PirteiKisuiBeMutzar'
            );
        }

        // --- Handle KisuiBKerenPensia ---
        if (pensiaMap != null) {
            Map<String, String> pensiaStringFields = new Map<String, String>{
                'SUG_VITOR_SHAERIM' => 'Type_of_Survivor_Waiver__c',
                'NECHUT_MITPATAHAT' => 'Evolving_Disability__c',
                'VITUR_KISUY_BITUCHI' => 'Waiver_of_Disability_Coverage_60__c',
                'HATAVA_BITUCHIT' => 'Is_There_an_Insurance_Benefit__c'
            };

            Map<String, String> pensiaDecimalFields = new Map<String, String>{
                'ALUT_KISUI_NECHUT' => 'The_Cost_of_Disability_Coverage_Cur__c',
                'ALUT_KISUI_PNS_SHRM_NECHE' => 'Coverage_Cost_for_disabled_Kin_Pensi_Cur__c',
                'SHEUR_KISUY_NECHUT' => 'Rate_Of_Disability_Coverage_Per__c',
                'SACHAR_KOVEA_LE_NECHUT_VE_SHEERIM' => 'The_Salary_Account_for_Disab_and_Ki_Cur__c',
                'SACH_PENSIAT_NECHUT' => 'Disability_Pension_Amount_Cur__c',
                'ALUT_KISUY_SHEERIM' => 'Disabled_Survivor_Pension_Coverage_Cost__c',
                'SHIUR_KISUY_YATOM' => 'Rate_Of_Orphan_Coverage_Per__c',
                'KITZBAT_SHEERIM_LEALMAN_O_ALMANA' => 'Widow_Widower_Survivor_Pension_Cur__c',
                'KITZBAT_SHEERIM_LEYATOM' => 'Orphan_s_Survivor_Pension_Insur_Plan_Cur__c',
                'KITZBAT_SHEERIM_LEHORE_NITMACH' => 'Dependent_Parent_Survivor_Pension_Cur__c',
                'SHIUR_KISUY_ALMAN_O_ALMANA' => 'Coverage_Rate_For_Widow_Per__c',
                'SHIUR_KISUY_HORE_NITMACH' => 'Dependent_Parent_Coverage_Rate_Per__c',
                'GIL_PRISHA_LEPENSIYAT_ZIKNA' => 'Old_Age_Pension_Retirement_Age__c',
                'MISPAR_HODSHEI_HAVERUT_BEKEREN_HAPENSIYA' => 'Consecutive_Fund_Membership_Month__c',
                'MISPAR_HODSHEI_HAVERUT_MITZ_BEKEREN_HAPENSIYA' => 'Accumulated_Membership_Months_Old_Fund__c',
                'MENAT_PENSIA_TZVURA' => 'Accumulated_Pension_Amount_Cur__c',
                'AHUZ_PENSIYA_TZVURA' => 'Accumulated_Pension_Percentage_Per__c'
            };

            Map<String, String> pensiaDateFields = new Map<String, String>{
                'TAARICH_MASKORET_NECHUT_VE_SHEERIM' => 'Salary_Date_Acc_for_Disability_and_Kin__c',
                'TAARICH_CIUM_VITOR_SEERIM' => 'Date_of_End_of_Beneficiary_Waiver__c',
                'TAARICH_TCHILAT_HAVERUT' => 'Membership_Start_Date__c',
                'TAARICH_ERECH_LANENTUNIM' => 'Data_Effective_Date__c'
            };

            setStringFields(cover, pensiaMap, pensiaStringFields);
            setDecimalFields(cover, pensiaMap, pensiaDecimalFields);
            setDateFields(cover, pensiaMap, pensiaDateFields);
        }

        if (mutzarMap != null) {
            Map<String, String> pensiaStringFields = new Map<String, String>{
                'KOD_MIUTZAR_LAKISUY' => 'Coverage_Product_Code__c',
                'SUG_MEVUTACH' => 'Insured_Type__c',
                'SUG_KISUY_BITOCHI' => 'Insurance_Product_Type__c',
                'KOD_NISPACH_KISUY' => 'Code_Coverage_Appendix__c',
                'SUG_ISUK' => 'Occupation_Type__c',
                'KOLEL_PRENZISA' => 'Including_Phrenization__c',
                'KOLEL_SIUD' => 'Includes_Nursing__c',
                'KITZBA_ZMUDA_LAMADAD' => 'Index_Linked_Pension__c',
                'NACHUT_MITPATAHAT' => 'Increasing_Disability_Develops__c',
                'BITUL_KIZUZ_MEMSHALTI' => 'Canceling_Government_Offset__c',
                'OFEN_TASHLUM_SCHUM_BITUACH' => 'Payment_Method_Of_Insured_Amount__c',
                'SCHUM_BITUH_KAVOA_MISHTANE' => 'Fixed_Changed_Insurance_Amount__c',
                'SHEUR_BITUH_KAVOA_MISHTANE' => 'Fixed_or_Changing_Insurance_Rate__c',
                'MESHALEM_HAKISUY' => 'Coverage_Payer__c',
                'KOD_ISHUN' => 'Smoking_Status__c',
                'IND_CHITUM' => 'Underwritten__c',
                'HACHRAGA' => 'Exclusion_Status__c',
                'SUG_HACHRAGA' => 'Exclusion_Type__c',
                'HANACHA' => 'Exist_Discount__c',
                'HATNAYA_LAHANACHA_DMEI_BITUAH' => 'Condition_for_Discount_on_Insurance_Prem__c',
                'HANACHA_MEDUREGET' => 'Tiered_Discount__c',
                'TNAEI_HANACHA' => 'Discount_Terms__c'
            };

            Map<String, String> pensiaDecimalFields = new Map<String, String>{
                'ACHUZ_ME_SCM_BTH_YESODI' => 'Percentage_Of_Base_Insurance_Amount__c',
                'ACHUZ_MESACHAR' => 'Percentage_Of_Salary__c',
                'SCHUM_BITUACH' => 'Insured_Amount__c',
                'TIKRAT_GAG_HATAM_LE_O_K_A' => 'Underwriting_Maximum_To_Disability__c',
                'TKUFAT_HAMTANA_CHODASHIM' => 'Waiting_Period_Months__c'
            };

            Map<String, String> pensiaDateFields = new Map<String, String>{
                'TAARICH_TCHILAT_KISUY' => 'Coverage_Starting_Date__c',
                'TAARICH_TOM_KISUY' => 'Coverage_Ending_Date__c',
                'TAARICH_HAFSAKAT_TASHLUM' => 'Stop_Payment_Date__c',
                'MOED_SIUM_TKUFAT_HANACHA' => 'Discount_Period_Expiration_Date__c',
                'TADIRUT_SHINUY_DMEI_HABITUAH_BESHANIM' => 'The_Frequency_Of_Insurance_Payment_Chang__c'
            };

            setStringFields(cover, mutzarMap, pensiaStringFields);
            setDecimalFields(cover, mutzarMap, pensiaDecimalFields);
            setDateFields(cover, mutzarMap, pensiaDateFields);
        }

        return cover;
    }

    public ProFin__Power_of_Attorney_Details__c createPowerOfAttorneyDetails(
        MislakaWrapper.PerutMeyupeKoach powerOfAttorneyDetails,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        if (
            powerOfAttorneyDetails == null ||
            powerOfAttorneyDetails.KAYAM_MEYUPE_KOACH != '1'
        ) {
            return null;
        }

        ProFin__Power_of_Attorney_Details__c powerOfAttorneyDetailsRecord = new ProFin__Power_of_Attorney_Details__c();

        if (log != null && log.Potential__c != null) {
            powerOfAttorneyDetailsRecord.Potential__c = log.Potential__c;
        }

        // Link Household (Account)
        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            powerOfAttorneyDetailsRecord.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            powerOfAttorneyDetailsRecord.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            powerOfAttorneyDetailsRecord.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                powerOfAttorneyDetailsRecord.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                powerOfAttorneyDetailsRecord.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            powerOfAttorneyDetailsRecord.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            powerOfAttorneyDetailsRecord.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            powerOfAttorneyDetailsRecord.Carrier__c = carrier.Id;
        }

        // Deserialize payload into a map
        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(powerOfAttorneyDetails)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'SUG_ZIHUY' => 'Representative_Type__c',
            'MEYOPE_ZIHUY' => 'Attorney_in_Fact_Identification__c',
            'HARSHAA_LEBITZUAE_PEULA' => 'Authorized_to_Perform_Actions__c',
            'MISPAR_ZIHUY' => 'Attorney_in_Fact_ID_Number__c',
            'SHEM_MEYUPE_KOACH' => 'Attorney_in_Fact_Name__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{};

        Map<String, String> dateFields = new Map<String, String>{
            'TAARICH_MINUY_SOCHEN' => 'Agent_Appointment_Date__c',
            'TAARICH_TOM_TOKEF_YEPUI_KOACH' => 'Power_of_Attorney_Expiration_Date__c'
        };

        // Set values using helper methods
        setStringFields(powerOfAttorneyDetailsRecord, payloadMap, stringFields);
        setDateFields(powerOfAttorneyDetailsRecord, payloadMap, dateFields);

        return powerOfAttorneyDetailsRecord;
    }

    public Other_Balances__c createOtherBalance(
        MislakaWrapper.YitrotShonot otherBalance,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Other_Balances__c otherBalanceRecord = new Other_Balances__c();

        otherBalanceRecord.Finance_Consult__c = log.Potential__c;

        // Link Household (Account)
        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            otherBalanceRecord.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            otherBalanceRecord.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            otherBalanceRecord.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                otherBalanceRecord.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                otherBalanceRecord.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            otherBalanceRecord.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            otherBalanceRecord.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            otherBalanceRecord.Carrier__c = carrier.Id;
        }

        // Deserialize payload into a map
        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(otherBalance)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'KAYAM_RETZEF_PITZUIM_KITZBA' => 'Pension_Continuity_Exists__c',
            'KAYAM_RETZEF_ZECHUYOT_PITZUIM' => 'Rights_Continuity_Exists__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'TZVIRAT_PITZUIM_PTURIM_MAAVIDIM_KODMIM' => 'Accumulated_Severance_Previous_Employers__c',
            'ERECH_PIDION_PITZUIM_LEKITZBA_MAAVIDIM_KODMIM' => 'Severance_Redemption_Previous_Employers__c',
            'TZVIRAT_PITZUIM_MAAVIDIM_KODMIM_BERETZEF_KITZBA' => 'Exempt_Severance_from_Previous_Employer__c',
            'TZVIRAT_PITZUIM_MAAVIDIM_KODMIM_BERETZEF_ZECHUYOT' => 'Accumulated_Severance_Rights_P_Employers__c',
            'TZVIRAT_PITZUIM_31_12_1999_LEKITZBA' => 'Severance_Accumulation31121999_Pension__c',
            'ERECH_PIDION_PITZUIM_MAASIK_NOCHECHI' => 'Severance_Redemption_Current_Employer__c',
            'ERECH_PIDION_MARKIV_PITZUIM_LEMAS_NOCHECHI' => 'Severance_Tax_Component_Current_Employer__c',
            'ERECH_PIDION_PITZUIM_MAAVIDIM_KODMIM_RETZEF_ZEHUYUT' => 'Severance_Redemption_Identity_Continuity__c',
            'ERECH_PIDION_PITZUIM_LEHON_MAAVIDIM_KODMIM' => 'Severance_Redemption_to_Capital__c',
            'YITRAT_PITZUIM_LELO_HITCHASHBENOT' => 'Severance_Balance_Without_Reconciliation__c'
        };

        Map<String, String> dateFields = new Map<String, String>{};

        // Set values using helper methods
        setStringFields(otherBalanceRecord, payloadMap, stringFields);
        setDecimalFields(otherBalanceRecord, payloadMap, decimalFields);
        setDateFields(otherBalanceRecord, payloadMap, dateFields);

        return otherBalanceRecord;
    }

    public Liquidity_and_Benefit__c createliquidityBenfit(
        MislakaWrapper.NesilutTag liquidityBenfit,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Liquidity_and_Benefit__c liquidityBenfitRecord = new Liquidity_and_Benefit__c();

        liquidityBenfitRecord.Finance_Consult__c = log.Potential__c;

        // Link Household (Account)
        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            liquidityBenfitRecord.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            liquidityBenfitRecord.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            liquidityBenfitRecord.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                liquidityBenfitRecord.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                liquidityBenfitRecord.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            liquidityBenfitRecord.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            liquidityBenfitRecord.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            liquidityBenfitRecord.Carrier__c = carrier.Id;
        }

        // Deserialize payload into a map
        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(liquidityBenfit)
        );

        Map<String, String> stringFields = new Map<String, String>{};

        Map<String, String> decimalFields = new Map<String, String>{
            'YITRAT_KASPEY_TAGMULIM' => 'Available_Benefit_Funds_Balance__c'
        };

        Map<String, String> dateFields = new Map<String, String>{
            'MOED_NEZILUT_TAGMULIM' => 'Payout_Liquidity_Date__c'
        };

        // Set values using helper methods
        setStringFields(liquidityBenfitRecord, payloadMap, stringFields);
        setDecimalFields(liquidityBenfitRecord, payloadMap, decimalFields);
        setDateFields(liquidityBenfitRecord, payloadMap, dateFields);
        return liquidityBenfitRecord;
    }

    public Period_Balance_Details__c createPeriodBalance(
        MislakaWrapper.PerutYitraLeTkufa periodBalance,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Period_Balance_Details__c periodBalanceRecord = new Period_Balance_Details__c();
        periodBalanceRecord.Finance_Consult__c = log.Potential__c;

        // Link Household (Account)
        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            periodBalanceRecord.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            periodBalanceRecord.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            periodBalanceRecord.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                periodBalanceRecord.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                periodBalanceRecord.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            periodBalanceRecord.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            periodBalanceRecord.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            periodBalanceRecord.Carrier__c = carrier.Id;
        }

        // Deserialize payload into a map
        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(periodBalance)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'KOD_TECHULAT_SHICHVA' => 'Layer_Start_Code__c',
            'TIKRAT_HAFKADA_MUTEVET' => 'Adjusted_Deposit_Ceiling__c',
            'REKIV_ITRA_LETKUFA' => 'Balance_Component_for_Period__c',
            'SUG_ITRA_LETKUFA' => 'Balance_Type_for_Period__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'SACH_ITRA_LESHICHVA_BESHACH' => 'Total_Layer_Balance_NIS__c'
        };

        Map<String, String> dateFields = new Map<String, String>{};

        // Set values using helper methods
        setStringFields(periodBalanceRecord, payloadMap, stringFields);
        setDecimalFields(periodBalanceRecord, payloadMap, decimalFields);
        setDateFields(periodBalanceRecord, payloadMap, dateFields);

        return periodBalanceRecord;
    }

    public Balance_Details_for_End_of_Previous_Year__c createPerutLesofShana(
        MislakaWrapper.PerutYitrotLesofShanaKodemet perutLesofShana,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Balance_Details_for_End_of_Previous_Year__c perutLesofShanaRecord = new Balance_Details_for_End_of_Previous_Year__c();

        perutLesofShanaRecord.Finance_Consult__c = log.Potential__c;

        // Link Household (Account)
        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            perutLesofShanaRecord.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            perutLesofShanaRecord.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            perutLesofShanaRecord.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                perutLesofShanaRecord.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                perutLesofShanaRecord.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            perutLesofShanaRecord.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            perutLesofShanaRecord.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            perutLesofShanaRecord.Carrier__c = carrier.Id;
        }

        // Deserialize payload into a map
        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(perutLesofShana)
        );

        Map<String, String> stringFields = new Map<String, String>{};

        Map<String, String> decimalFields = new Map<String, String>{
            'YITRAT_SOF_SHANA' => 'End_of_Year_Balance__c',
            'ERECH_PIDYON_SOF_SHANA' => 'End_of_Year_Paid_Up_Value__c',
            'ERECH_MESOLAK_SOF_SHANA' => 'End_of_Year_Redemption_Value__c',
            'YISKON_YITRAT_KESAFIM' => 'Financial_Risk_of_Fund_Balance__c'
        };

        Map<String, String> dateFields = new Map<String, String>{};

        // Set values using helper methods
        setStringFields(perutLesofShanaRecord, payloadMap, stringFields);
        setDecimalFields(perutLesofShanaRecord, payloadMap, decimalFields);
        setDateFields(perutLesofShanaRecord, payloadMap, dateFields);

        return perutLesofShanaRecord;
    }

    public Reported_Month_Actual_Expenses__c createReportActualExpense(
        MislakaWrapper.HotzaotBafoalLehodeshDivoach hotzaBafoal,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Reported_Month_Actual_Expenses__c hotzaBafoalRecord = new Reported_Month_Actual_Expenses__c();

        hotzaBafoalRecord.Finance_Consult__c = log.Potential__c;
        // Link Household (Account)
        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            hotzaBafoalRecord.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            hotzaBafoalRecord.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }
        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            hotzaBafoalRecord.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                hotzaBafoalRecord.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                hotzaBafoalRecord.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            hotzaBafoalRecord.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            hotzaBafoalRecord.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            hotzaBafoalRecord.Carrier__c = carrier.Id;
        }

        // Deserialize payload into a map
        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(hotzaBafoal)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'OFEN_GEVIAT_DMEI_BITUACH' => 'Insurance_Fee_Collection_Method__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'SHEUR_DMEI_NIHUL_HAFKADA' => 'Management_Fee_Rate_from_Deposits__c',
            'TOTAL_DMEI_NIHUL_HAFKADA' => 'Total_Management_Fees_from_Deposits__c',
            'SHEUR_DMEI_NIHUL_TZVIRA' => 'Management_Fee_Rate_from_Savings__c',
            'TOTAL_DMEI_NIHUL_TZVIRA' => 'Total_Management_Fees_from_Savings__c',
            'SACH_DMEI_NIHUL_ACHERIM' => 'Total_Other_Management_Fees__c',
            'HOTZOT_NIHUL_ASHKAOT' => 'Investment_Management_Expenses__c',
            'TOTAL_DMEI_NIHUL_POLISA_O_HESHBON' => 'Total_Policy_or_Account_Management_Fees__c',
            'DEMI_AAVARAT_MASLOL' => 'Track_Switching_Fees__c',
            'DMEI_NIUL_MENAEL_TIKIM' => 'Portfolio_Manager_Fees__c',
            'MEMOTZA_SHEUR_DMEI_NIHUL_HAFKADA' => 'Avg_Management_Fee_Rate_from_Deposits__c',
            'MEMOTZA_TOTAL_DMEI_NIHUL_HAFKADA' => 'Avg_Total_Management_Fees_from_Deposits__c',
            'SACH_DMEI_BITUAH_SHENIGBOO' => 'Total_Collected_Insurance_Fees__c'
        };

        Map<String, String> dateFields = new Map<String, String>{};

        // Set values using helper methods
        setStringFields(hotzaBafoalRecord, payloadMap, stringFields);
        setDecimalFields(hotzaBafoalRecord, payloadMap, decimalFields);
        setDateFields(hotzaBafoalRecord, payloadMap, dateFields);

        return hotzaBafoalRecord;
    }

    public Arrears__c createArrears(
        MislakaWrapper.ChovPigur chovPigur,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        if (chovPigur == null || chovPigur.KAYAM_CHOV_O_PIGUR != '1') {
            return null;
        }
        Arrears__c chovPigurRecord = new Arrears__c();
        chovPigurRecord.Finance_Consult__c = log.Potential__c;

        // Link Household (Account)
        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            chovPigurRecord.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            chovPigurRecord.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            chovPigurRecord.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                chovPigurRecord.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                chovPigurRecord.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            chovPigurRecord.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            chovPigurRecord.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            chovPigurRecord.Carrier__c = carrier.Id;
        }

        // Deserialize payload into a map
        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(chovPigur)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'KAYAM_CHOV_O_PIGUR' => 'Debt_or_Arrears_Exists__c',
            'MISPAR_CHODSHEI_PIGUR' => 'Number_of_Arrears_Months__c',
            'SUG_HOV' => 'Debt_Type__c',
            'KSAFIM_LO_MESHUYACHIM_MAASIK' => 'Employer_Unlinked_Funds__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'TOTAL_CHOVOT_O_PIGURIM' => 'Total_Debts_or_Arrears__c'
        };

        Map<String, String> dateFields = new Map<String, String>{
            'TAARICH_TECHILAT_PIGUR' => 'Arrears_Start_Date__c',
            'TAARICH_TECHILAT_PIGUR_NOCHECHI' => 'Current_Arrears_Start_Date__c'
        };

        // Set values using helper methods
        setStringFields(chovPigurRecord, payloadMap, stringFields);
        setDecimalFields(chovPigurRecord, payloadMap, decimalFields);
        setDateFields(chovPigurRecord, payloadMap, dateFields);

        return chovPigurRecord;
    }

    public Withdrawal_Transfer__c createWithdrawlTransfer(
        MislakaWrapper.MeshichaNiud meshicaNiud,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Withdrawal_Transfer__c meshicaNiudRecord = new Withdrawal_Transfer__c();

        meshicaNiudRecord.Finance_Consult__c = log.Potential__c;

        // Link Household (Account)
        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            meshicaNiudRecord.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            meshicaNiudRecord.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            meshicaNiudRecord.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                meshicaNiudRecord.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                meshicaNiudRecord.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            meshicaNiudRecord.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            meshicaNiudRecord.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            meshicaNiudRecord.Carrier__c = carrier.Id;
        }

        // Deserialize payload into a map
        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(meshicaNiud)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'KOD_SUG_PEULA' => 'Action_Type_Code__c',
            'RACHIV_NIMSHACH_NUYAD' => 'Ported_Component__c',
            'KOD_MEZAHE_KOPA_MEKABELET' => 'Receiving_Fund_Identifier_Code__c',
            'SHEM_KOPA_MEKABELET' => 'Receiving_Fund_Name__c',
            'ILAT_HAAVARA' => 'Transfer_Reason__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'SCHOOM_MESHICHA_NIUD' => 'Portability_Withdrawal_Amount__c',
            'KNAS_MESHICHA_NIUD' => 'Portability_Withdrawal_Penalty__c'
        };

        Map<String, String> dateFields = new Map<String, String>{
            'TAARICH_BIZOA' => 'Execution_Date__c',
            'TAARICH_ERECH' => 'Value_Date__c',
            'MOED_KOVEA' => 'Determining_Date__c'
        };

        // Set values using helper methods
        setStringFields(meshicaNiudRecord, payloadMap, stringFields);
        setDecimalFields(meshicaNiudRecord, payloadMap, decimalFields);
        setDateFields(meshicaNiudRecord, payloadMap, dateFields);

        return meshicaNiudRecord;
    }

    public Deposit_Details_from_Start_of_Year__c createStartYearDeposite(
        MislakaWrapper.PerutHafkadotMetchilatShana startYearDeposit,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Deposit_Details_from_Start_of_Year__c startYearDepositRecord = new Deposit_Details_from_Start_of_Year__c();

        if (log != null) {
            startYearDepositRecord.Finance_Consult__c = log.Potential__c;
        }

        // Link Household (Account)
        if (account != null && String.isNotBlank(account.Id)) {
            startYearDepositRecord.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            startYearDepositRecord.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (
            log != null &&
            log.Event_Type__c == '9100' &&
            log.Insured_Person__c != null
        ) {
            startYearDepositRecord.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                startYearDepositRecord.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                startYearDepositRecord.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (policy != null && String.isNotBlank(policy.Id)) {
            startYearDepositRecord.Life_Policy__c = policy.Id;
        } else if (
            policy != null && String.isNotBlank(policy.Batch_External_ID__c)
        ) {
            startYearDepositRecord.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            startYearDepositRecord.Carrier__c = carrier.Id;
        }

        // Deserialize payload into a map
        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(startYearDeposit)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'KOD_SUG_HAFKADA' => 'Deposit_Type_Code__c',
            'SUG_HAFRASHA' => 'Contribution_Type__c',
            'SUG_MAFKID' => 'Contributor_Type__c',
            'KOD_MEZAHE_KOPA_MAAVIRA' => 'Transferring_Fund_Identifier_Code__c',
            'SHEM_KOPA_MAAVIRA' => 'Transferring_Fund_Name__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'SCHUM_HAFKADA_SHESHULAM' => 'Paid_Deposit_Amount__c',
            'SACHAR_BERAMAT_HAFKADA' => 'Salary_at_Deposit_Level__c'
        };

        Map<String, String> dateFields = new Map<String, String>{
            'TAARICH_ERECH_HAFKADA' => 'Deposit_Value_Date__c',
            'CHODESH_SACHAR' => 'Salary_Month__c',
            'ZMAN_PERAON' => 'Payment_Time__c',
            'MOED_KOVEA_NIUD' => 'Mobility_Effective_Date__c'
        };

        setStringFields(startYearDepositRecord, payloadMap, stringFields);
        setDecimalFields(startYearDepositRecord, payloadMap, decimalFields);
        setDateFields(startYearDepositRecord, payloadMap, dateFields);

        return startYearDepositRecord;
    }

    public Annual_Deposits__c createAnnualDeposit(
        MislakaWrapper.HafkadotShnatiyot annualDeposit,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Annual_Deposits__c annualDepositRecord = new Annual_Deposits__c();

        annualDepositRecord.Finance_Consult__c = log.Potential__c;

        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            annualDepositRecord.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            annualDepositRecord.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            annualDepositRecord.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                annualDepositRecord.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                annualDepositRecord.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            annualDepositRecord.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            annualDepositRecord.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            annualDepositRecord.Carrier__c = carrier.Id;
        }

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(annualDeposit)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'KOD_SUG_HAFKADA' => 'Deposit_Type_Code__c',
            'SUG_HAFRASHA' => 'Contribution_Type__c',
            'SUG_MAFKID' => 'Contributor_Type__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'SACHAR_BERAMAT_HAFKADA' => 'Salary_at_Deposit_Level__c',
            'SCHUM_HAFKADA_SHESHULAM' => 'Paid_Deposit_Amount__c'
        };

        Map<String, String> dateFields = new Map<String, String>{
            'CHODESH_SACHAR' => 'Salary_Month__c'
        };

        setStringFields(annualDepositRecord, payloadMap, stringFields);
        setDecimalFields(annualDepositRecord, payloadMap, decimalFields);
        setDateFields(annualDepositRecord, payloadMap, dateFields);

        return annualDepositRecord;
    }

    public Details_of_Last_Deposit__c createDetailsLastDeposit(
        MislakaWrapper.PerutHafkadaAchrona lastDepositedetails,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Details_of_Last_Deposit__c detailsLastDeposit = new Details_of_Last_Deposit__c();

        detailsLastDeposit.Finance_Consult__c = log.Potential__c;

        // Link Household (Account)
        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            detailsLastDeposit.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            detailsLastDeposit.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            detailsLastDeposit.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                detailsLastDeposit.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                detailsLastDeposit.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            detailsLastDeposit.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            detailsLastDeposit.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            detailsLastDeposit.Carrier__c = carrier.Id;
        }

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(lastDepositedetails)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'KOD_SUG_HAFKADA' => 'Deposit_Type_Code__c',
            'SUG_HAFRASHA' => 'Contribution_Type__c',
            'SUG_MAFKID' => 'Contributor_Type__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'SACHAR_BERAMAT_HAFKADA' => 'Salary_at_Deposit_Level__c',
            'SCHUM_HAFKADA_SHESHULAM' => 'Paid_Deposit_Amount__c'
        };

        Map<String, String> dateFields = new Map<String, String>{
            'CHODESH_SACHAR' => 'Salary_Month__c'
        };

        setStringFields(detailsLastDeposit, payloadMap, stringFields);
        setDecimalFields(detailsLastDeposit, payloadMap, decimalFields);
        setDateFields(detailsLastDeposit, payloadMap, dateFields);

        return detailsLastDeposit;
    }

    public Last_Deposit_Details__c createLastDepositDetails(
        MislakaWrapper.PerutPirteiHafkadaAchrona lastDepositedetails,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Last_Deposit_Details__c lastDeposit = new Last_Deposit_Details__c();

        if (log != null) {
            lastDeposit.Finance_Consult__c = log.Potential__c;
        }

        if (account != null && String.isNotBlank(account.Id)) {
            lastDeposit.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            lastDeposit.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (
            log != null &&
            log.Event_Type__c == '9100' &&
            log.Insured_Person__c != null
        ) {
            lastDeposit.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                lastDeposit.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                lastDeposit.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (policy != null && String.isNotBlank(policy.Id)) {
            lastDeposit.Life_Policy__c = policy.Id;
        } else if (
            policy != null && String.isNotBlank(policy.Batch_External_ID__c)
        ) {
            lastDeposit.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            lastDeposit.Carrier__c = carrier.Id;
        }

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(lastDepositedetails)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'SUG_HAFKADA' => 'Type_of_Deposit__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'TOTAL_HAFKADA' => 'Total_Deposits__c',
            'HAFKADA_LEHISCHON_A' => 'Deposit_to_Savings_A__c',
            'HAFKADA_LEHISCHON_B' => 'Deposit_to_Savings_B__c',
            'TOTAL_HAFKADA_ACHRONA' => 'Total_of_Last_Deposit__c'
        };

        Map<String, String> dateFields = new Map<String, String>{
            'TAARICH_HAFKADA_ACHARON' => 'Last_Deposit_Date__c',
            'TAARICH_ERECH_HAFKADA' => 'Value_Date_of_Deposit__c'
        };

        setStringFields(lastDeposit, payloadMap, stringFields);
        setDecimalFields(lastDeposit, payloadMap, decimalFields);
        setDateFields(lastDeposit, payloadMap, dateFields);
        return lastDeposit;
    }

    public Balance_Detail__c createBalanceDetails(
        MislakaWrapper.PerutMitryot balanceDetails,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Balance_Detail__c balance = new Balance_Detail__c();

        balance.Finance_Consult__c = log.Potential__c;

        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            balance.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            balance.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            balance.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                balance.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                balance.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            balance.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            balance.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            balance.Carrier__c = carrier.Id;
        }

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(balanceDetails)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'KAYAM_KISUY_BITUCHI_COLECTIVI_LEAMITIM' => 'Is_There_Collective_Insurance_Coverage__c',
            'SHEM_MEVATACHAT' => 'Name_of_Insurance_Company__c',
            'KOD_SUG_MUTZAR_BITUACH' => 'The_Insurance_Coverage_Provided__c',
            'MESHALEM_DMEI_HABITUAH' => 'Payer_of_Insurance_Premiums__c',
            'HAIM_NECHTAM_TOFES_HITZTARFUT' => 'Has_a_Membership_Form_Been_Signed__c',
            'TADIRUT_HATSHLUM' => 'Payment_Frequency__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'SCHUM_BITUACH' => 'Insurance_Amount__c',
            'ALUT_KISUI' => 'Cost_of_Coverage__c'
        };

        Map<String, String> dateFields = new Map<String, String>{
            'TAARICH_TCHILAT_HABITUACH' => 'Insurance_Start_Date__c',
            'TAARICH_TOM_TKUFAT_HABITUAH' => 'Insurance_End_Date__c'
        };

        setStringFields(balance, payloadMap, stringFields);
        setDecimalFields(balance, payloadMap, decimalFields);
        setDateFields(balance, payloadMap, dateFields);

        return balance;
    }

    public Retirement_Balance__c createRetirementBalance(
        MislakaWrapper.YitraLefiGilPrisha balancePeriodDetails,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Retirement_Balance__c balance = new Retirement_Balance__c();

        balance.Finance_Consult__c = log.Potential__c;

        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            balance.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            balance.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            balance.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                balance.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                balance.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            balance.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            balance.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            balance.Carrier__c = carrier.Id;
        }

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(balancePeriodDetails)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'GIL_PRISHA' => 'Retirement_Age__c',
            'MEKADEM_HAVTACHST_TOCHELET' => 'Period_Return_Guarantee_Factor_Exist__c',
            'MEKADEM_HAVTACHST_TOCHELETPRISHA' => 'Return_Guarantee_Factor_Exist__c',
            'SHEM_MASLOL' => 'Plan_Name__c',
            'MEKADEM_HAVTACHAT_TSUA' => 'Return_Guarantee_Factor_Exist__c',
            'MEKADEM_HAVTACHAT_TSUATKUFA' => 'Period_Return_Guarantee_Factor_Exist__c',
            'TKUFAT_HAGBALA_BESHANIM' => 'Restriction_Period_Years__c',
            'TOCHELET_MASHPIA_KITZBA' => 'Life_Expectancy_Affecting_Pension__c',
            'TSUA_MASHPIA_KITZBA' => 'Period_Return_Guarantee_Factor_Exist__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'TOTAL_CHISACHON_MITZTABER_TZAFUY' => 'Expected_Total_Accumulated_Savings__c',
            'TZVIRAT_CHISACHON_CHAZUYA_LELO_PREMIYOT' => 'Projected_Savings_Accumulation_No_Prem__c',
            'MEKADEM_MOVTACH_LEPRISHA' => 'Guaranteed_Retirement_Factor__c'
        };

        Map<String, String> dateFields = new Map<String, String>{};

        setStringFields(balance, payloadMap, stringFields);
        setDecimalFields(balance, payloadMap, decimalFields);
        setDateFields(balance, payloadMap, dateFields);

        return balance;
    }

    public Loan__c createLoan(
        MislakaWrapper.Halvaa loanData,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        boolean hasLoan = (loanData != null &&
            loanData.YESH_HALVAA_BAMUTZAR == '1')
            ? true
            : false;

        if (policy != null) {
            policy.Has_Loan__c = hasLoan;
        }

        if (!hasLoan) {
            return null;
        }

        Loan__c loan = new Loan__c();
        if (log != null) {
            loan.Finance_Consult__c = log.Potential__c;
        }

        if (account != null && String.isNotBlank(account.Id)) {
            loan.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            loan.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (
            log != null &&
            log.Event_Type__c == '9100' &&
            log.Insured_Person__c != null
        ) {
            loan.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                loan.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                loan.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (policy != null && String.isNotBlank(policy.Id)) {
            loan.Life_Policy__c = policy.Id;
        } else if (
            policy != null && String.isNotBlank(policy.Batch_External_ID__c)
        ) {
            loan.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            loan.Carrier__c = carrier.Id;
        }

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(loanData)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'RAMAT_HALVAA' => 'Loan_Level__c',
            'MISDAR_SIDURI_SHEL_HAHALVAA' => 'Loan_Serial_Number__c',
            'SUG_RIBIT' => 'Loan_Interest_Type__c',
            'SUG_HATZNMADA' => 'Attachment_Type__c',
            'TADIRUT_HECHZER_HALVAA' => 'Loan_Repayment_Frequency_Fund_Interest__c',
            'SUG_HECHZER' => 'Return_Type__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'SCHUM_HALVAA' => 'Loan_Amount__c',
            'YITRAT_HALVAA' => 'The_Loan_Balance__c',
            'TKUFAT_HALVAA' => 'Loan_Repayment_Period_in_Months__c',
            'RIBIT' => 'Loan_Interest__c',
            'SCHUM_HECHZER_TKUFATI' => 'Periodic_Repayment_Amount__c'
        };

        Map<String, String> dateFields = new Map<String, String>{
            'TAARICH_KABALAT_HALVAA' => 'Date_of_Receiving_the_Loan__c',
            'TAARICH_SIYUM_HALVAA' => 'Loan_End_Date__c'
        };

        setStringFields(loan, payloadMap, stringFields);
        setDecimalFields(loan, payloadMap, decimalFields);
        setDateFields(loan, payloadMap, dateFields);

        return loan;
    }

    public Claim__c createClaim(
        MislakaWrapper.PirteyTvia claimData,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        if (claimData.YESH_TVIA != '1') {
            return null;
        }
        Claim__c claim = new Claim__c();

        claim.Finance_Consult__c = log.Potential__c;

        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            claim.Client__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            claim.Client__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            claim.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                claim.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                claim.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            claim.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            claim.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            claim.Carrier__c = carrier.Id;
        }

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(claimData)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'MISPAR_TVIA_BE_YATZRAN' => 'Claim_Number__c',
            'MISPAR_KISUI_BE_YATZRAN' => 'Cover_Number_At_Carrier__c',
            'SHEM_KISUI_BE_YATZRAN' => 'Cover_Name_At_Carrier__c',
            'SUG_HATVIAA' => 'Claim_Type__c',
            'OFEN_TASHLUM' => 'Payment_Type__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'ACHUZ_MEUSHAR_O_K_A_SHICHRUR' => 'Approved_Percentage_in_A_K_E__c',
            'SCHUM_TVIA_MEUSHAR' => 'Claim_Amount__c',
            'ACHUZ_NECHUT' => 'Disability_Percentage__c'
        };

        Map<String, String> dateFields = new Map<String, String>{
            'TAARICH_STATUS_TVIA' => 'Claim_Status_Update_Date__c',
            'TAARICH_TECHILAT_TASHLUM' => 'Payment_Start_Date__c'
        };

        setStringFields(claim, payloadMap, stringFields);
        setDecimalFields(claim, payloadMap, decimalFields);
        setDateFields(claim, payloadMap, dateFields);

        return claim;
    }

    public Kupa__c createKupa(
        MislakaWrapper.Kupa kupaData,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Kupa__c kupa = new Kupa__c();

        kupa.Finance_Consult__c = log.Potential__c;

        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            kupa.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            kupa.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            kupa.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                kupa.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                kupa.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            kupa.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            kupa.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            kupa.Carrier__c = carrier.Id;
        }

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(kupaData)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'SUG_KUPA' => 'Kupa_Type__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'SCHUM_KITZVAT_ZIKNA' => 'Old_Age_Pension_incl_Future_Premiums__c',
            'KITZVAT_HODSHIT_TZFUYA' => 'Monthly_Old_Age_Allowance_No_Premiums__c',
            'ACHUZ_TSUA_BATACHAZIT' => 'Percentage_Yield_in_the_Forecast__c',
            'TOTAL_ITRA_TZFUYA_MECHUSHAV_LEHON_IM_PREMIOT' => 'Expected_Retirement_Balance_incl_Prem__c'
        };

        Map<String, String> dateFields = new Map<String, String>{};

        setStringFields(kupa, payloadMap, stringFields);
        setDecimalFields(kupa, payloadMap, decimalFields);
        setDateFields(kupa, payloadMap, dateFields);

        return kupa;
    }

    public Yield__c createYield(
        MislakaWrapper.Tsua yieldData,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Yield__c yield = new Yield__c();

        yield.Finance_Consult__c = log.Potential__c;

        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            yield.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            yield.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            yield.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                yield.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                yield.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            yield.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            yield.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            yield.Carrier__c = carrier.Id;
        }

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(yieldData)
        );

        Map<String, String> decimalFields = new Map<String, String>{
            'SHEUR_TSUA_NETO' => 'Net_Return_Credited_From_StartofYear_Per__c',
            'SHEUR_TSUA_BRUTO_CHS_1' => 'Gross_Return_Credited_Last_Month_Per__c',
            'SHEUR_TSUA_MOVTACHAT_MEYOADOT' => 'Guaranteed_Yield_in_Designated_Bonds_Per__c',
            'REVACH_HEFSED_BENIKOI_HOZAHOT' => 'Profit_Loss_Less_Management_Fees_Cur__c',
            'SIMAN_REVACH_HEFSED' => 'Profit_Loss__c',
            'ACHUZ_TSUA_BRUTO_CHS_2' => 'Gross_Return_Credited_Last_Month_B_Per__c'
        };

        setDecimalFields(yield, payloadMap, decimalFields);

        return yield;
    }

    public Collection__c createCollection(
        MislakaWrapper.NetuneiGvia collectionData,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Collection__c collection = new Collection__c();

        collection.Finance_Consult__c = log.Potential__c;

        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            collection.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            collection.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            collection.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                collection.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                collection.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            collection.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            collection.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            collection.Carrier__c = carrier.Id;
        }

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(collectionData)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'SHEM_MESHALEM' => 'Payer_Name__c',
            'SUG_TEUDA_MESHALEM' => 'Payer_Identification_Type__c',
            'MISPAR_ZIHUY_MESHALEM' => 'Payer_Identification_Number__c',
            'KOD_EMTZAEI_TASHLUM' => 'Payment_Method_Type__c',
            'TADIRUT_TASHLUM' => 'Payment_Frequency__c',
            'KOD_EMTZAEI_TASHLUM' => 'Payment_Method_Type__c',
            'OFEN_HATZMADAT_GVIA' => 'Method_of_Collection_Indexation__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'CHODESH_YECHUS' => 'Reference_Month_for_Frequency__c',
            'YOM_GVIYA_BECHODESH' => 'Collection_Day_During_the_Month__c'
        };

        Map<String, String> dateFields = new Map<String, String>{};

        setStringFields(collection, payloadMap, stringFields);
        setDecimalFields(collection, payloadMap, decimalFields);
        setDateFields(collection, payloadMap, dateFields);

        return collection;
    }

    public Employment_Detail__c createEmploymentDetail(
        MislakaWrapper.PirteiHaasaka employmentDetailData,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Employment_Detail__c employmentDetail = new Employment_Detail__c();

        employmentDetail.Finance_Consult__c = log.Potential__c;

        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            employmentDetail.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            employmentDetail.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            employmentDetail.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                employmentDetail.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                employmentDetail.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            employmentDetail.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            employmentDetail.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            employmentDetail.Carrier__c = carrier.Id;
        }

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(employmentDetailData)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'KOD_CHISHUV_SACHAR_POLISA_O_HESHBON' => 'Salary_Calculation_Code__c',
            'KOD_OFEN_HATZMADA' => 'Salary_Indexation_Method__c',
            'ZAKAUT_LELO_TNAI' => 'Unconditional_Eligibility__c',
            'SEIF_14' => 'Section_14__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'SACHAR_POLISA' => 'Salary_for_Policy__c'
        };

        Map<String, String> dateFields = new Map<String, String>{
            'TAARICH_MASKORET' => 'Salary_Validity_Date__c',
            'TAARICH_TCHILAT_TASHLUM' => 'Employer_Contribution_Start_Date__c'
        };

        setStringFields(employmentDetail, payloadMap, stringFields);
        setDecimalFields(employmentDetail, payloadMap, decimalFields);
        setDateFields(employmentDetail, payloadMap, dateFields);

        return employmentDetail;
    }

    public Deposit__c createDeposit(
        MislakaWrapper.PerutHafrashotLePolisa depositData,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Deposit__c deposit = new Deposit__c();

        deposit.Finance_Consult__c = log.Potential__c;

        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            deposit.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            deposit.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            deposit.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                deposit.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                deposit.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            deposit.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            deposit.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            deposit.Carrier__c = carrier.Id;
        }

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(depositData)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'SUG_HAMAFKID' => 'Type_Of_Depositor__c',
            'SUG_HAFRASHA' => 'Contribution_Type__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'ACHUZ_HAFRASHA' => 'Deposit_Percentage_Per__c',
            'SCHUM_HAFRASHA' => 'Deposit_Amount_Cur__c'
        };

        Map<String, String> dateFields = new Map<String, String>{};

        setStringFields(deposit, payloadMap, stringFields);
        setDecimalFields(deposit, payloadMap, decimalFields);
        setDateFields(deposit, payloadMap, dateFields);

        return deposit;
    }

    public Investment_Route__c createInvestment(
        MislakaWrapper.PerutMasluleiHashkaa investmentData,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Investment_Route__c investment = new Investment_Route__c();

        if (log != null) {
            investment.Finance_Consult__c = log.Potential__c;
        }

        if (account != null && String.isNotBlank(account.Id)) {
            investment.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            investment.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (
            log != null &&
            log.Event_Type__c == '9100' &&
            log.Insured_Person__c != null
        ) {
            investment.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                investment.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                investment.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (policy != null && String.isNotBlank(policy.Id)) {
            investment.Life_Policy__c = policy.Id;
        } else if (
            policy != null && String.isNotBlank(policy.Batch_External_ID__c)
        ) {
            investment.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            investment.Carrier__c = carrier.Id;
        }

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(investmentData)
        );

        String shortenName = getFirstWords(
            investmentData.SHEM_MASLUL_HASHKAA,
            5
        );
        if (shortenName != null && shortenName.length() <= 255) {
            investment.Name = shortenName;
        }

        Map<String, String> stringFields = new Map<String, String>{
            'KOD_SUG_MASLUL' => 'Route_Type__c',
            'KOD_SUG_HAFRASHA' => 'Deposit_Type__c',
            'SHEM_MASLUL_HASHKAA' => 'Track_Name__c',
            'KOD_MASLUL_HASHKAA' => 'Investment_Plan_Code__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'ACHUZ_HAFKADA_LEHASHKAA' => 'Percentage_Ongoing_Contribution_Per__c',
            'SCHUM_TZVIRA_BAMASLUL' => 'Accumulated_Amount_in_the_Route_Cur__c',
            'SHEUR_DMEI_NIHUL_HAFKADA' => 'Management_Fee_Rate_Actual_Contrib_Per__c',
            'SHEUR_DMEI_NIHUL_HISACHON' => 'Management_Fee_Rate_Actual_Savings_Per__c',
            'DMEI_NIHUL_ACHERIM' => 'Other_Management_Fees_Cur__c',
            'TSUA_NETO' => 'Net_Yield_Per__c'
        };

        Map<String, String> dateFields = new Map<String, String>{};

        setStringFields(investment, payloadMap, stringFields);
        setDecimalFields(investment, payloadMap, decimalFields);
        setDateFields(investment, payloadMap, dateFields);

        return investment;
    }

    public Management_Fee__c createManagment(
        MislakaWrapper.PerutMivneDmeiNihul managmentData,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Management_Fee__c managment = new Management_Fee__c();

        if (log != null) {
            managment.Finance_Consult__c = log.Potential__c;
        }

        if (account != null && String.isNotBlank(account.Id)) {
            managment.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            managment.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (
            log != null &&
            log.Event_Type__c == '9100' &&
            log.Insured_Person__c != null
        ) {
            managment.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                managment.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                managment.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (policy != null && String.isNotBlank(policy.Id)) {
            managment.Life_Policy__c = policy.Id;
        } else if (
            policy != null && String.isNotBlank(policy.Batch_External_ID__c)
        ) {
            managment.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            managment.Carrier__c = carrier.Id;
        }

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(managmentData)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'GOVA_DMEI_NIHUL_NIKBA_AL_PI_HOTZAOT_BAPOAL' => 'Mgmt_Fees_Based_on_Actual_Expenses__c',
            'SUG_HOTZAA' => 'Type_of_Expense__c',
            'KOD_MASLUL_DMEI_NIHUL' => 'Management_Fee_Plan_Code__c',
            'MEAFYENEI_MASLUL_DMEI_NIHUL' => 'Management_Fee_Plan_Attributes__c',
            'DMEI_NIHUL_ACHIDIM' => 'Mgmt_Fees_Consistent_Across_All_Plans__c',
            'KOD_MASLUL_HASHKAA_BAAL_DMEI_NIHUL_YECHUDIIM' => 'Investment_Plan_Code_Unique_Mgmt_Fees__c',
            'KENAS_MESHICHAT_KESAFIM' => 'Withdrawal_Penalty_on_Funds__c',
            'KAYEMET_HATAVA' => 'Is_There_a_Management_Fee_Benefit__c',
            'SUG_HATAVA' => 'Type_of_Benefit__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'SHEUR_DMEI_NIHUL' => 'Management_Fee_Rate__c',
            'SCHUM_MAX_DNHL_HAFKADA' => 'Max_Amount_of_Mgmt_Fees_from_Deposit__c',
            'SACH_DMEI_NIHUL_MASLUL' => 'Total_Management_Fees_for_Plan__c',
            'DMEI_NIHUL_ACHERIM' => 'Total_Other_Management_Fees__c'
        };

        Map<String, String> dateFields = new Map<String, String>{
            'TAARICH_IDKUN_SHEUR_DNHL' => 'Last_Update_Date_for_Mgmt_Fee_Rate__c',
            'TAARICH_SIUM_HATAVA' => 'Mgmt_Fee_Benefit_Expiration_Date__c'
        };

        setStringFields(managment, payloadMap, stringFields);
        setDecimalFields(managment, payloadMap, decimalFields);
        setDateFields(managment, payloadMap, dateFields);

        return managment;
    }

    public Balance__c createBalance(
        MislakaWrapper.PerutYitrot balanceData,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Balance__c balance = new Balance__c();

        balance.Finance_Consult__c = log.Potential__c;

        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            balance.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            balance.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            balance.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                balance.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                balance.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            balance.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            balance.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            balance.Carrier__c = carrier.Id;
        }

        Map<String, Object> payloadMap = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(balanceData)
        );

        Map<String, String> stringFields = new Map<String, String>{
            'KOD_SUG_ITRA' => 'Balance_Type_Code__c',
            'KOD_SUG_HAFRASHA' => 'Contribution_Type_to_Balance__c'
        };

        Map<String, String> decimalFields = new Map<String, String>{
            'TOTAL_CHISACHON_MTZBR' => 'Total_Accumulated_Savings_Cur__c',
            'TOTAL_ERKEI_PIDION' => 'Total_Redemption_Values_Cur__c'
        };

        Map<String, String> dateFields = new Map<String, String>{};

        setStringFields(balance, payloadMap, stringFields);
        setDecimalFields(balance, payloadMap, decimalFields);
        setDateFields(balance, payloadMap, dateFields);

        return balance;
    }

    public Input_From_External_System__c createInput(
        String loadId,
        Life_Policy__c policy,
        Account account,
        Contact contact,
        Account carrier,
        Load_Identifier__c log
    ) {
        Id inputRecordTypeId = Schema.SObjectType.Input_From_External_System__c.getRecordTypeInfosByDeveloperName()
            .get('Mislaka')
            .getRecordTypeId();

        Input_From_External_System__c input = new Input_From_External_System__c();

        if (inputRecordTypeId != null) {
            input.RecordTypeId = inputRecordTypeId;
        }

        if (
            account != null &&
            account.Id != null &&
            String.isNotBlank(account.Id)
        ) {
            input.Household__c = account.Id;
        } else if (
            account != null && String.isNotBlank(account.Batch_External_ID__c)
        ) {
            input.Household__r = new Account(
                Batch_External_ID__c = account.Batch_External_ID__c
            );
        }

        input.Potential__c = log.Potential__c;

        if (log.Event_Type__c == '9100' && log.Insured_Person__c != null) {
            input.Insured_Person__c = log.Insured_Person__c;
        } else {
            if (contact != null && String.isNotBlank(contact.Id)) {
                input.Insured_Person__c = contact.Id;
            } else if (
                contact != null &&
                String.isNotBlank(contact.Batch_External_ID__c)
            ) {
                input.Insured_Person__r = new Contact(
                    Batch_External_ID__c = contact.Batch_External_ID__c
                );
            }
        }

        if (String.isNotBlank(policy.Id)) {
            input.Life_Policy__c = policy.Id;
        } else if (String.isNotBlank(policy.Batch_External_ID__c)) {
            input.Life_Policy__r = new Life_Policy__c(
                Batch_External_ID__c = policy.Batch_External_ID__c
            );
        }

        if (carrier != null) {
            input.Carrier__c = carrier.Id;
        }

        if (String.isNotBlank(policy.Policy_Number__c)) {
            input.Policy_Number__c = policy.Policy_Number__c;
        }

        if (String.isNotBlank(loadId)) {
            input.Load_Identifier_Lookup__c = loadId;
        }

        return input;
    }

    private static final Set<String> PARSER_SENTINELS = new Set<String>{
        'unknown', 'n/a', 'na', 'none', 'null', 'undefined', '-', '--', '---', 'other'
    };

    private void setStringFields(
        SObject record,
        Map<String, Object> payloadMap,
        Map<String, String> fieldMappings
    ) {
        for (String key : fieldMappings.keySet()) {
            if (payloadMap.containsKey(key) && payloadMap.get(key) != null) {
                String value = String.valueOf(payloadMap.get(key));
                if (String.isNotBlank(value) &&
                    !PARSER_SENTINELS.contains(value.toLowerCase())) {
                    record.put(fieldMappings.get(key), value);
                }
            }
        }
    }

    private void setDecimalFields(
        SObject record,
        Map<String, Object> payloadMap,
        Map<String, String> fieldMappings
    ) {
        for (String key : fieldMappings.keySet()) {
            if (payloadMap.containsKey(key) && payloadMap.get(key) != null) {
                Object rawValue = payloadMap.get(key);
                Decimal decimalValue = null;

                try {
                    if (rawValue instanceof Decimal) {
                        decimalValue = (Decimal) rawValue;
                    } else if (rawValue instanceof Integer) {
                        decimalValue = Decimal.valueOf((Integer) rawValue);
                    } else if (rawValue instanceof Long) {
                        decimalValue = Decimal.valueOf((Long) rawValue);
                    } else if (rawValue instanceof Double) {
                        decimalValue = Decimal.valueOf((Double) rawValue);
                    } else if (rawValue instanceof String) {
                        String strValue = (String) rawValue;
                        if (String.isNotBlank(strValue)) {
                            try {
                                decimalValue = Decimal.valueOf(strValue);
                            } catch (Exception e) {
                            }
                        }
                    } else {
                    }

                    if (decimalValue != null) {
                        String fieldApi = fieldMappings.get(key);

                        if (
                            fieldApi == 'House_Number__c' &&
                            decimalValue > 9999
                        ) {
                            continue;
                        }
                        record.put(fieldApi, decimalValue);
                    } else {
                    }
                } catch (Exception e) {
                }
            }
        }
    }

    private void setDateFields(
        SObject record,
        Map<String, Object> payloadMap,
        Map<String, String> fieldMappings
    ) {
        for (String key : fieldMappings.keySet()) {
            if (payloadMap.containsKey(key) && payloadMap.get(key) != null) {
                String value = String.valueOf(payloadMap.get(key)).trim();
                if (String.isNotBlank(value)) {
                    try {
                        Date parsedDate = parseFlexibleDate(value);
                        if (parsedDate != null) {
                            record.put(fieldMappings.get(key), parsedDate);
                        }
                    } catch (Exception e) {
                    }
                }
            }
        }
    }

    private Date parseFlexibleDate(String input) {
        if (String.isBlank(input)) {
            return null;
        }

        input = input.trim();

        if (input.contains('9999')) {
            return null;
        }

        // 1. Native Salesforce format yyyy-MM-dd
        try {
            return Date.valueOf(input);
        } catch (Exception ex) {
            // ignore and try other formats
        }

        // 2. yyyymmdd format (e.g. 20291129)
        if (Pattern.matches('^\\d{8}$', input)) {
            String year = input.substring(0, 4);
            String month = input.substring(4, 6);
            String day = input.substring(6, 8);
            try {
                return Date.newInstance(
                    Integer.valueOf(year),
                    Integer.valueOf(month),
                    Integer.valueOf(day)
                );
            } catch (Exception ex) {
            }
        }

        // 3. dd/MM/yyyy or dd-MM-yyyy  (e.g. 29/11/2029 or 29-11-2029)
        if (
            Pattern.matches(
                '^(0[1-9]|[12][0-9]|3[01])[/\\-](0[1-9]|1[0-2])[/\\-]\\d{4}$',
                input
            )
        ) {
            String[] parts = input.contains('/')
                ? input.split('/')
                : input.split('-');
            try {
                return Date.newInstance(
                    Integer.valueOf(parts[2]),
                    Integer.valueOf(parts[1]),
                    Integer.valueOf(parts[0])
                );
            } catch (Exception ex) {
            }
        }

        // 4. MM/dd/yyyy or MM-dd-yyyy (e.g. 11/29/2029 or 11-29-2029)
        if (
            Pattern.matches(
                '^(0[1-9]|1[0-2])[/\\-](0[1-9]|[12][0-9]|3[01])[/\\-]\\d{4}$',
                input
            )
        ) {
            String[] parts = input.contains('/')
                ? input.split('/')
                : input.split('-');
            try {
                return Date.newInstance(
                    Integer.valueOf(parts[2]),
                    Integer.valueOf(parts[0]),
                    Integer.valueOf(parts[1])
                );
            } catch (Exception ex) {
            }
        }

        return null;
    }

    private String getFirstWords(String input, Integer count) {
        if (String.isBlank(input)) {
            return null;
        }

        List<String> words = input.split('\\s+');
        List<String> selected = new List<String>();

        for (Integer i = 0; i < words.size() && i < count; i++) {
            selected.add(words[i]);
        }

        return String.join(selected, ' ');
    }
}