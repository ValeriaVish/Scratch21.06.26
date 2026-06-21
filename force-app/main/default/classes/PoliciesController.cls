public with sharing class PoliciesController {
    @AuraEnabled
    public static void updatePoliciesOffers(
        List<Id> policyIds,
        Id offerId,
        Id recordId,
        Id selectedRecordTypeId,
        String selectedActionType
    ) {
        String offerName;

        Id generalRecordType = SObjectType.Finance_Consult__c.getRecordTypeInfosByDeveloperName()
            .get('General')
            .getRecordTypeId();

        RecordType selectedOfferRecordType;

        List<RecordType> selectedOfferRecordTypes = [
            SELECT Id, toLabel(Name), DeveloperName, sObjectType
            FROM Recordtype
            WHERE
                Id = :selectedRecordTypeId
                AND sObjectType = 'ProFin__Offer__c'
            LIMIT 1
        ];

        if (!selectedOfferRecordTypes.isEmpty()) {
            selectedOfferRecordType = selectedOfferRecordTypes[0];
        }

        List<Life_Policy__c> policiesToUpdate = [
            SELECT Id, Insured_Person__c, Potential__c
            FROM Life_Policy__c
            WHERE Id IN :policyIds
        ];

        List<Elementary_Policy__c> elementaryPoliciesToUpdate = [
            SELECT Id, Insured_Person__c, Lead__c
            FROM Elementary_Policy__c
            WHERE Id IN :policyIds
        ];

        Offer__c offer;

        List<Offer__c> offers = [
            SELECT
                Id,
                Insured_Person__c,
                Client__c,
                Lead__c,
                RecordType.DeveloperName
            FROM Offer__c
            WHERE Id = :offerId
        ];
        if (!Offers.isEmpty()) {
            Offer = Offers[0];
        }

        Contact contact;
        Finance_Consult__c finance;
        Finance_Consult__c contactFinance;

        List<Contact> contacts = [
            SELECT Id, AccountId, Name
            FROM Contact
            WHERE Id = :recordId
        ];

        List<Finance_Consult__c> finances = [
            SELECT Id, Name, Insured_Person__c
            FROM Finance_Consult__c
            WHERE Id = :recordId
        ];

        if (!contacts.isEmpty()) {
            contact = contacts[0];

            List<Finance_Consult__c> financeList = [
                SELECT Id
                FROM Finance_Consult__c
                WHERE
                    Insured_Person__c = :contact.Id
                    AND RecordTypeId = :generalRecordType
                LIMIT 1
            ];

            if (!financeList.isEmpty()) {
                contactFinance = financeList[0];
                offer.Lead__c = contactFinance.Id;
            } else {
                contactFinance = null;
            }
            offer.Insured_Person__c = contact.Id;
            offer.Client__c = contact.AccountId;
            offerName = selectedOfferRecordType.Name + ' - ' + contact.Name;
        }

        if (!finances.isEmpty()) {
            finance = finances[0];
            offer.Lead__c = finance.Id;
            offer.Insured_Person__c = finance.Insured_Person__c;
            offerName = selectedOfferRecordType.Name + ' - ' + finance.Name;
        }

        if (!policiesToUpdate.isEmpty()) {
            for (Life_Policy__c policy : policiesToUpdate) {
                policy.Offer__c = offerId;
            }
        }

        if (!elementaryPoliciesToUpdate.isEmpty()) {
            for (Elementary_Policy__c policy : elementaryPoliciesToUpdate) {
                policy.Offer__c = offerId;
            }
        }

        offer.Name = offerName;
        offer.RecordTypeId = selectedRecordTypeId;
        offer.Operation_Action_Type__c = selectedActionType;

        update offer;

        if (!policiesToUpdate.isEmpty()) {
            update policiesToUpdate;
        }

        if (!elementaryPoliciesToUpdate.isEmpty()) {
            update elementaryPoliciesToUpdate;
        }
    }

    @AuraEnabled
    public static void updatePolicies(
        List<Id> policyIds,
        String fieldApiName,
        String value
    ) {
        if (policyIds == null || policyIds.isEmpty()) {
            throw new AuraHandledException('No policies selected.');
        }
        if (String.isBlank(fieldApiName)) {
            throw new AuraHandledException('Field API name is required.');
        }

        Schema.SObjectType policyType = Schema.getGlobalDescribe()
            .get('ProFin__Life_Policy__c');
        if (policyType == null) {
            throw new AuraHandledException(
                'ProFin__Life_Policy__c object not found.'
            );
        }

        Map<String, Schema.SObjectField> fieldMap = policyType.getDescribe()
            .fields.getMap();
        if (!fieldMap.containsKey(fieldApiName)) {
            throw new AuraHandledException('Invalid field: ' + fieldApiName);
        }

        List<SObject> updates = new List<SObject>();
        for (Id policyId : policyIds) {
            SObject rec = policyType.newSObject(policyId);
            rec.put(fieldApiName, value);
            updates.add(rec);
        }

        try {
            update updates;
        } catch (DmlException e) {
            throw new AuraHandledException(
                'Error updating policies: ' + e.getMessage()
            );
        }
    }

    public class AggregatedRoute {
        @AuraEnabled
        public String routeName;
        @AuraEnabled
        public String investmentPlanCode;
        @AuraEnabled
        public Decimal totalPercentage;
        @AuraEnabled
        public Decimal totalAmount;
        @AuraEnabled
        public Decimal computedPercentageFromTotal;
    }

    @AuraEnabled(cacheable=true)
    public static List<AggregatedRoute> getAggregatedRoutes(Id policyId) {
        List<AggregatedRoute> result = new List<AggregatedRoute>();
        List<Life_Policy__c> policies = [
            SELECT Id, Total_Accumulation__c
            FROM Life_Policy__c
            WHERE Id = :policyId
            LIMIT 1
        ];

        if (policies.isEmpty())
            return result;
        Life_Policy__c policy = policies[0];
        Decimal totalAccumulation = policy.Total_Accumulation__c != null
            ? policy.Total_Accumulation__c
            : 0;

        for (AggregateResult ar : [
            SELECT
                Track_Name__c routeName,
                Investment_Plan_Code__c investmentPlanCode,
                SUM(Percentage_Ongoing_Contribution_Per__c) totalPercentageSum,
                COUNT(Id) routeCount,
                SUM(Accumulated_Amount_in_the_Route_Cur__c) totalAmount
            FROM ProFin__Investment_Route__c
            WHERE Life_Policy__c = :policyId
            GROUP BY Track_Name__c, Investment_Plan_Code__c
        ]) {
            AggregatedRoute agg = new AggregatedRoute();
            agg.routeName = (String) ar.get('routeName');
            agg.investmentPlanCode = (String) ar.get('investmentPlanCode');
            Decimal sumPercent = (Decimal) ar.get('totalPercentageSum');
            Integer routeCount = ((Long) ar.get('routeCount')).intValue();
            agg.totalAmount = (Decimal) ar.get('totalAmount');
            agg.totalPercentage = (sumPercent != null &&
                routeCount > 0)
                ? (sumPercent / routeCount) / 100
                : null;
            agg.computedPercentageFromTotal = (totalAccumulation > 0 &&
                agg.totalAmount != null)
                ? (agg.totalAmount / totalAccumulation)
                : null;
            result.add(agg);
        }
        return result;
    }

    @AuraEnabled(cacheable=true)
    public static List<AggregatedRoute> getAggregatedRoutesByClient(
        Id recordId,
        Boolean isContact
    ) {
        List<AggregatedRoute> result = new List<AggregatedRoute>();
        List<Life_Policy__c> policies = new List<Life_Policy__c>();

        if (isContact) {
            policies = [
                SELECT Id, Total_Accumulation__c
                FROM Life_Policy__c
                WHERE Insured_Person__c = :recordId
            ];
        } else {
            policies = [
                SELECT Id, Total_Accumulation__c
                FROM Life_Policy__c
                WHERE Potential__c = :recordId
            ];
        }
        if (policies.isEmpty())
            return result;

        Set<Id> policyIds = new Set<Id>();
        Decimal totalAccumulation = 0;
        for (Life_Policy__c pol : policies) {
            policyIds.add(pol.Id);
            if (pol.Total_Accumulation__c != null) {
                totalAccumulation += pol.Total_Accumulation__c;
            }
        }
        if (policyIds.isEmpty() || totalAccumulation == 0)
            return result;

        // 2. Aggregate routes across ALL policies for this contact
        for (AggregateResult ar : [
            SELECT
                Track_Name__c routeName,
                Investment_Plan_Code__c investmentPlanCode,
                SUM(Percentage_Ongoing_Contribution_Per__c) totalPercentageSum,
                COUNT(Id) routeCount,
                SUM(Accumulated_Amount_in_the_Route_Cur__c) totalAmount
            FROM ProFin__Investment_Route__c
            WHERE Life_Policy__c IN :policyIds
            GROUP BY Track_Name__c, Investment_Plan_Code__c
        ]) {
            AggregatedRoute agg = new AggregatedRoute();
            agg.routeName = (String) ar.get('routeName');
            agg.investmentPlanCode = (String) ar.get('investmentPlanCode');
            Decimal sumPercent = (Decimal) ar.get('totalPercentageSum');
            Integer routeCount = ((Long) ar.get('routeCount')).intValue();
            agg.totalAmount = (Decimal) ar.get('totalAmount');
            agg.totalPercentage = (sumPercent != null &&
                routeCount > 0)
                ? (sumPercent / routeCount) / 100
                : null;
            agg.computedPercentageFromTotal = (totalAccumulation > 0 &&
                agg.totalAmount != null)
                ? (agg.totalAmount / totalAccumulation)
                : null;
            result.add(agg);
        }
        return result;
    }

    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getPolicyDataByMonth(
        String month,
        List<String> policiesIds
    ) {
        try {
            MislakaBuilder builder = new MislakaBuilder();
            Map<String, Object> finalResult = new Map<String, Object>();
            Map<String, Object> groupedPolicies = new Map<String, Object>();
            Map<String, Object> policiesByKey = new Map<String, Object>();
            List<Policy_Staging__c> stagingRecords = [
                SELECT
                    Id,
                    Name,
                    Life_Policy__c,
                    Policy_Number__c,
                    Snapshot_Date__c,
                    Snapshot_Month__c,
                    Policy_Json__c
                FROM Policy_Staging__c
                WHERE
                    Snapshot_Month__c = :month
                    AND Life_Policy__c IN :policiesIds
            ];

            if (stagingRecords.isEmpty()) {
                return new Map<String, Object>();
            }
            Map<String, Life_Policy__c> lifePolicies = new Map<String, Life_Policy__c>(
                [
                    SELECT
                        Id,
                        Batch_External_ID__c,
                        Policy_Number__c,
                        Carrier__c,
                        Insured_Person__c,
                        Household__c,
                        RecordTypeId,
                        RecordType.DeveloperName,
                        RecordType.Name
                    FROM Life_Policy__c
                    WHERE Id IN :policiesIds
                ]
            );
            Map<String, Life_Policy__c> policiesByExternalId = new Map<String, Life_Policy__c>();
            Map<String, Account> householdByExternalId = new Map<String, Account>();
            Map<String, Account> carrierByExternalId = new Map<String, Account>();
            Map<String, Contact> insuredByExternalId = new Map<String, Contact>();
            Map<String, List<Loan__c>> loanBypolicyId = new Map<String, List<Loan__c>>();
            Map<String, List<Investment_Route__c>> investmentBypolicyId = new Map<String, List<Investment_Route__c>>();
            List<String> carrierIds = new List<String>();
            List<String> householdIds = new List<String>();
            List<String> insuredIds = new List<String>();

            for (Life_Policy__c pol : lifePolicies.values()) {
                policiesByExternalId.put(pol.Id, pol);
                carrierIds.add(pol.Carrier__c);
                householdIds.add(pol.Household__c);
                insuredIds.add(pol.Insured_Person__c);
            }

            for (Account carrier : [
                SELECT Id, Name, Batch_External_ID__c
                FROM Account
                WHERE Id IN :carrierIds
            ]) {
                if (!carrierByExternalId.containsKey(carrier.Id)) {
                    carrierByExternalId.put(carrier.Id, null);
                }
                carrierByExternalId.put(carrier.Id, carrier);
            }
            for (Account household : [
                SELECT Id, Name, Batch_External_ID__c
                FROM Account
                WHERE Id IN :householdIds
            ]) {
                if (!householdByExternalId.containsKey(household.Id)) {
                    householdByExternalId.put(household.Id, null);
                }
                householdByExternalId.put(household.Id, household);
            }

            for (Contact insured : [
                SELECT Id, Name, Batch_External_ID__c
                FROM Contact
                WHERE Id IN :insuredIds
            ]) {
                if (!insuredByExternalId.containsKey(insured.Id)) {
                    insuredByExternalId.put(insured.Id, null);
                }
                insuredByExternalId.put(insured.Id, insured);
            }

            List<Life_Policy__c> displayedLifePolicies = new List<Life_Policy__c>();

            for (Policy_Staging__c stagingRecord : stagingRecords) {
                Decimal totalAccumulation = 0;
                Decimal totalAnnualAccumulation = 0;
                Decimal totalLastDepositeAmount = 0;
                Decimal managementFeeSaving = 0;
                Decimal managementFeeDeposit = 0;
                List<Investment_Route__c> policyRoutes = new List<Investment_Route__c>();
                List<Loan__c> policyLoans = new List<Loan__c>();
                List<Management_Fee__c> policyManagmentFee = new List<Management_Fee__c>();
                MislakaWrapper.Policy policy = (MislakaWrapper.Policy) JSON.deserialize(
                    stagingRecord.Policy_Json__c,
                    MislakaWrapper.Policy.class
                );

                if (policy == null) {
                    continue;
                }

                Life_Policy__c existLifePolicy = policiesByExternalId.get(
                    stagingRecord.Life_Policy__c
                );
                if (existLifePolicy == null) {
                    continue;
                }

                Account carrier = carrierByExternalId.get(
                    existLifePolicy.Carrier__c
                );
                Account household = householdByExternalId.get(
                    existLifePolicy.Household__c
                );
                Contact insured = insuredByExternalId.get(
                    existLifePolicy.Insured_Person__c
                );
                Life_Policy__c lifePolicy = builder.createPolicy(
                    policy,
                    household,
                    insured,
                    existLifePolicy,
                    carrier,
                    existLifePolicy.RecordTypeId,
                    null,
                    null,
                    'Mislaka'
                );
                if (lifePolicy == null) {
                    continue;
                }
                if (
                    policy.PerutMasluleiHashkaa != null &&
                    !policy.PerutMasluleiHashkaa.isEmpty()
                ) {
                    for (
                        MislakaWrapper.PerutMasluleiHashkaa maslul : policy.PerutMasluleiHashkaa
                    ) {
                        Investment_Route__c investment = builder.createInvestment(
                            maslul,
                            existLifePolicy,
                            household,
                            insured,
                            carrier,
                            null
                        );
                        if (investment != null) {
                            totalAccumulation += (investment.Accumulated_Amount_in_the_Route_Cur__c !=
                                null)
                                ? investment.Accumulated_Amount_in_the_Route_Cur__c
                                : 0;
                            policyRoutes.add(investment);
                        }
                    }
                }

                if (
                    policy.PerutHafkadotMetchilatShana != null &&
                    !policy.PerutHafkadotMetchilatShana.isEmpty()
                ) {
                    for (
                        MislakaWrapper.PerutHafkadotMetchilatShana startYearDeposit : policy.PerutHafkadotMetchilatShana
                    ) {
                        Deposit_Details_from_Start_of_Year__c startYearDepositRecord = builder.createStartYearDeposite(
                            startYearDeposit,
                            existLifePolicy,
                            household,
                            insured,
                            carrier,
                            null
                        );
                        if (startYearDepositRecord != null) {
                            totalAnnualAccumulation += (startYearDepositRecord.Paid_Deposit_Amount__c !=
                                null)
                                ? startYearDepositRecord.Paid_Deposit_Amount__c
                                : 0;
                        }
                    }
                }

                if (policy.Halvaa != null && !policy.Halvaa.isEmpty()) {
                    for (MislakaWrapper.Halvaa l : policy.Halvaa) {
                        Loan__c loan = builder.createLoan(
                            l,
                            existLifePolicy,
                            household,
                            insured,
                            carrier,
                            null
                        );
                        if (loan != null) {
                            policyLoans.add(loan);
                        }
                    }
                }

                if (
                    policy.PerutMivneDmeiNihul != null &&
                    !policy.PerutMivneDmeiNihul.isEmpty()
                ) {
                    for (
                        MislakaWrapper.PerutMivneDmeiNihul mv : policy.PerutMivneDmeiNihul
                    ) {
                        Management_Fee__c managment = builder.createManagment(
                            mv,
                            existLifePolicy,
                            household,
                            insured,
                            carrier,
                            null
                        );
                        if (managment != null) {
                            policyManagmentFee.add(managment);
                        }
                    }
                }

                if (
                    policy.PerutPirteiHafkadaAchrona != null &&
                    !policy.PerutPirteiHafkadaAchrona.isEmpty()
                ) {
                    for (
                        MislakaWrapper.PerutPirteiHafkadaAchrona lastHafkada : policy.PerutPirteiHafkadaAchrona
                    ) {
                        Last_Deposit_Details__c lastDeposit = builder.createLastDepositDetails(
                            lastHafkada,
                            existLifePolicy,
                            household,
                            insured,
                            carrier,
                            null
                        );
                        if (lastDeposit != null) {
                            if (lastDeposit != null) {
                                totalLastDepositeAmount += (lastDeposit.Total_of_Last_Deposit__c !=
                                    null)
                                    ? lastDeposit.Total_of_Last_Deposit__c
                                    : 0;
                            }
                        }
                    }
                }

                if (!policyLoans.isEmpty()) {
                    if (!loanBypolicyId.containsKey(lifePolicy.Id)) {
                        loanBypolicyId.put(lifePolicy.Id, new List<Loan__c>());
                    }
                    loanBypolicyId.get(lifePolicy.Id).addAll(policyLoans);
                }
                if (!policyRoutes.isEmpty()) {
                    if (!investmentBypolicyId.containsKey(lifePolicy.Id)) {
                        investmentBypolicyId.put(
                            lifePolicy.Id,
                            new List<Investment_Route__c>()
                        );
                    }
                    investmentBypolicyId.get(lifePolicy.Id)
                        .addAll(policyRoutes);
                }
                if (!policyManagmentFee.isEmpty()) {
                    for (Management_Fee__c mg : policyManagmentFee) {
                        if (
                            mg.Type_Of_Expense__c != null &&
                            mg.Type_Of_Expense__c == '1'
                        ) {
                            if (managementFeeSaving == 0) {
                                managementFeeSaving = mg.Management_Fee_Rate__c;
                            }
                        }
                        if (
                            mg.Type_Of_Expense__c != null &&
                            mg.Type_Of_Expense__c == '2'
                        ) {
                            if (managementFeeDeposit == 0) {
                                managementFeeDeposit = mg.Management_Fee_Rate__c;
                            }
                        }
                    }
                }
                lifePolicy.put(
                    'ProFin__Total_Accumulation__c',
                    totalAccumulation
                );
                lifePolicy.put(
                    'ProFin__Annual_Deposit_Total__c',
                    totalAnnualAccumulation
                );
                lifePolicy.put(
                    'ProFin__Total_Last_Deposit_Amount__c',
                    totalLastDepositeAmount
                );
                lifePolicy.put(
                    'ProFin__Total_Management_Fee_Rate_from_Deposits__c',
                    managementFeeDeposit
                );
                lifePolicy.put(
                    'ProFin__Total_Management_Fee_Rate_from_Savings__c',
                    managementFeeSaving
                );
                displayedLifePolicies.add(lifePolicy);
            }

            for (Life_Policy__c policy : displayedLifePolicies) {
                String devName = (policy.RecordType.DeveloperName != null)
                    ? policy.RecordType.DeveloperName
                    : 'Unknown';
                String nameLabel = (String.valueOf(policy.RecordType.Name) !=
                    null)
                    ? String.valueOf(policy.RecordType.Name)
                    : 'Unknown';

                if (!groupedPolicies.containsKey(devName)) {
                    groupedPolicies.put(
                        devName,
                        new Map<String, Object>{
                            'label' => nameLabel,
                            'policies' => new List<Life_Policy__c>()
                        }
                    );
                }

                ((List<Life_Policy__c>) ((Map<String, Object>) groupedPolicies.get(
                            devName
                        ))
                        .get('policies'))
                    .add(policy);
            }
            finalResult.put('groupedPolicies', groupedPolicies);
            finalResult.put('loanBypolicyId', loanBypolicyId);
            finalResult.put('investmentBypolicyId', investmentBypolicyId);

            return finalResult;
        } catch (Exception e) {
            System.debug('Error fetching picklist options: ' + e.getMessage());
            return new Map<String, Object>();
        }
    }

    /**
     * Returns all life and elementary policies for every Contact
     * that belongs to the given Household (Account).
     * Used by the householdPoliciesList LWC on the Account page.
     */
    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getHouseholdMembers(Id householdId) {
        Map<Id, String> relTypeByContact = new Map<Id, String>();

        for (ProFin__Family_Member__c fm : [
            SELECT ProFin__Client__c, ProFin__Client_Family_Member__c, ProFin__Relation_Type__c
            FROM ProFin__Family_Member__c
            WHERE ProFin__Household__c = :householdId
            WITH USER_MODE
        ]) {
            if (fm.ProFin__Client_Family_Member__c != null) {
                relTypeByContact.put(fm.ProFin__Client_Family_Member__c, fm.ProFin__Relation_Type__c);
            }
        }

        List<Map<String, Object>> result = new List<Map<String, Object>>();
        for (Contact c : [
            SELECT Id, Name, Phone
            FROM Contact
            WHERE Household__c = :householdId OR AccountId = :householdId
            WITH USER_MODE
            ORDER BY Name
        ]) {
            result.add(new Map<String, Object>{
                'contactId'    => c.Id,
                'name'         => c.Name,
                'phone'        => c.Phone,
                'relationType' => relTypeByContact.get(c.Id)
            });
        }
        return result;
    }

    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getHouseholdMemberPolicies(Id householdId) {
        List<Map<String, Object>> result = new List<Map<String, Object>>();

        Set<Id> contactIds = new Set<Id>();
        for (ProFin__Family_Member__c fm : [
            SELECT ProFin__Client__c, ProFin__Client_Family_Member__c
            FROM ProFin__Family_Member__c
            WHERE ProFin__Household__c = :householdId
            WITH USER_MODE
        ]) {
            if (fm.ProFin__Client__c != null) contactIds.add(fm.ProFin__Client__c);
            if (fm.ProFin__Client_Family_Member__c != null) contactIds.add(fm.ProFin__Client_Family_Member__c);
        }

        List<Contact> members = [
            SELECT Id, Name, Birthdate, Phone
            FROM Contact
            WHERE Household__c = :householdId
               OR AccountId = :householdId
               OR Id IN :contactIds
            WITH USER_MODE
            ORDER BY Name
        ];

        if (members.isEmpty()) return result;

        Set<Id> memberIds = new Map<Id, Contact>(members).keySet();

        Map<Id, List<Life_Policy__c>> lifePoliciesByContact = new Map<Id, List<Life_Policy__c>>();
        for (Contact c : members) lifePoliciesByContact.put(c.Id, new List<Life_Policy__c>());

        for (Life_Policy__c lp : [
            SELECT Id, Name, RecordType.Name, Carrier__c, Policy_Number__c,
                   Insurance_Amount__c, Premium__c, Policy_Status__c,
                   Insurance_Start_Date__c, Source__c, Insured_Person__c
            FROM Life_Policy__c
            WHERE Insured_Person__c IN :memberIds
            WITH USER_MODE
            ORDER BY Insurance_Start_Date__c DESC NULLS LAST
        ]) {
            lifePoliciesByContact.get(lp.Insured_Person__c).add(lp);
        }

        Map<Id, List<Elementary_Policy__c>> elemPoliciesByContact = new Map<Id, List<Elementary_Policy__c>>();
        for (Contact c : members) elemPoliciesByContact.put(c.Id, new List<Elementary_Policy__c>());

        for (Elementary_Policy__c ep : [
            SELECT Id, Name, Insurance_Company__c, Policy_Number__c,
                   Cover_Amount__c, Premium_Amount__c, Status__c,
                   Insurance_Start_Date__c, Policy_Source__c, Insured_Person__c
            FROM Elementary_Policy__c
            WHERE Insured_Person__c IN :memberIds
            WITH USER_MODE
            ORDER BY Insurance_Start_Date__c DESC NULLS LAST
        ]) {
            elemPoliciesByContact.get(ep.Insured_Person__c).add(ep);
        }

        for (Contact c : members) {
            result.add(new Map<String, Object>{
                'contactId'        => c.Id,
                'contactName'      => c.Name,
                'phone'            => c.Phone,
                'lifePolicies'     => lifePoliciesByContact.get(c.Id),
                'elemPolicies'     => elemPoliciesByContact.get(c.Id)
            });
        }

        return result;
    }

    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getLifePoliciesGroupedByType(
        Id recordId,
        Boolean isContact,
        Id userId,
        Long nocache
    ) {
        if (isContact == null) {
            isContact = true;
        }

        Map<String, Object> groupedPolicies = new Map<String, Object>();
        List<Life_Policy__c> ungroupedPolicies = new List<Life_Policy__c>();

        if (isContact) {
            List<User> users = [
                SELECT Id, Name, Agency_Vat_Number__c
                FROM User
                WHERE Id = :userId
            ];

            if (users.isEmpty()) {
                return new Map<String, Object>();
            }

            User user = users[0];

            List<Life_Policy__c> filteredPolicies = new List<Life_Policy__c>();

            List<Life_Policy__c> policies = [
                SELECT
                    Id,
                    Name,
                    Insured_Person__c,
                    Insured_Person__r.Name,
                    toLabel(Insured_Person__r.Gender__c),
                    toLabel(Insured_Person__r.Marital_Status__c),
                    Insured_Person__r.Birthdate,
                    Insured_Person__r.Age__c,
                    Insured_Salary__c,
                    Carrier__c,
                    Carrier__r.Name,
                    Carrier__r.Logo_Static_Resource_Name__c,
                    Policy_Number__c,
                    RecordType.DeveloperName,
                    toLabel(RecordType.Name),
                    toLabel(Program_Type__c),
                    First_Joining_Date__c,
                    Agent_Code_In_Carrier__c,
                    Average_Yearly_Paid_Deposit_Amount__c,
                    Total_Last_Deposit_Amount__c,
                    Agent__c,
                    Agent__r.Name,
                    Premium__c,
                    Policy_Status__c, // raw API value ('1'=Active, etc.) — LWC maps display labels
                    toLabel(Policy_Type__c),
                    Data_Validity_Date__c,
                    Insurance_Start_Date__c,
                    End_Date_Of_The_Insurance_Period__c,
                    Source__c,
                    Available_Benefit_Funds_Balance__c,
                    Payout_Liquidity_Date__c,
                    Total_Accumulation__c,
                    Total_Management_Fee__c,
                    Total_Management_Fee_from_Deposits__c,
                    Total_Management_Fee_from_Saving__c,
                    Total_Management_Fee_Rate_from_Deposits__c,
                    Total_Management_Fee_Rate_from_Savings__c,
                    Retirement_Age__c,
                    Salary_Calc_Code_Policy_Account__c,
                    Old_Age_Pension_Amount__c,
                    Guaranteed_Retirement_Age_Coefficient__c,
                    Insurance_Track_In_The_Pension_Fund__c,
                    Name_Of_The_Insurance_Route__c,
                    Sell_Rep__c,
                    Sell_Rep__r.Name,
                    Annual_Deposit_Total__c,
                    toLabel(Fund_Type__c),
                    Policy_Salary__c,
                    toLabel(Amendment_190__c),
                    Has_Loan__c,
                    Insurance_Amount__c,
                    Agent_Recommendations__c,
                    (
                        SELECT Id, Name, Loan_Amount__c
                        FROM Loans__r
                    ),
                    (
                        SELECT Id, Name, Track_Name__c, Investment_Plan_Code__c
                        FROM Investment_Routes__r
                    ),
                    (
                        SELECT Id, Name
                        FROM Policy_Coverages__r
                    ),
                    (
                        SELECT Id, Recommendation__c
                        FROM Insights__r
                    )
                FROM Life_Policy__c
                WHERE Insured_Person__c = :recordId
                WITH USER_MODE
            ];

            if (policies.isEmpty()) {
                return new Map<String, Object>();
            }

            Set<Id> policyIds = new Set<Id>();

            for (Life_Policy__c pol : policies) {
                policyIds.add(pol.Id);
            }

            List<Power_of_Attorney_Details__c> poaList = [
                SELECT Id, Life_Policy__c, Attorney_in_Fact_ID_Number__c
                FROM Power_of_Attorney_Details__c
                WHERE
                    Insured_Person__c = :recordId
                    AND Life_Policy__c IN :policyIds
            ];

            Set<Id> policyIdsWithMatchingPOA = new Set<Id>();

            for (Power_of_Attorney_Details__c poa : poaList) {
                if (poa.Life_Policy__c != null) {
                    String normalizedUserVat = normalizeVat(
                        poa.Attorney_in_Fact_ID_Number__c
                    );
                    if (normalizedUserVat == user.Agency_Vat_Number__c) {
                        policyIdsWithMatchingPOA.add(poa.Life_Policy__c);
                    }
                }
            }
            // this fiter disable view of policies when the user have a VAT number which is not matching with the POA VAT number
            if (true || String.isEmpty(user.Agency_Vat_Number__c)) {
                // TODO: IMPORTANT: Remove before release + check buisness logic
                filteredPolicies = policies;
            } else {
                for (Life_Policy__c pol : policies) {
                    if (policyIdsWithMatchingPOA.contains(pol.Id)) {
                        filteredPolicies.add(pol);
                    } else if (pol.Source__c != 'Mislaka') {
                        filteredPolicies.add(pol);
                    }
                }
            }

            if (!filteredPolicies.isEmpty()) {
                ungroupedPolicies = filteredPolicies;
            } else if (poaList.isEmpty()) {
                ungroupedPolicies = policies;
            } else {
                return new Map<String, Object>();
            }
        } else {
            List<Life_Policy__c> policies = [
                SELECT
                    Id,
                    Name,
                    Potential__c,
                    Potential__r.Name,
                    toLabel(Potential__r.Gender__c),
                    toLabel(Potential__r.martial_status__c),
                    Potential__r.Birth_Date__c,
                    Insured_Salary__c,
                    Carrier__c,
                    Carrier__r.Name,
                    Carrier__r.Logo_Static_Resource_Name__c,
                    Policy_Number__c,
                    RecordType.DeveloperName,
                    toLabel(RecordType.Name),
                    toLabel(Program_Type__c),
                    First_Joining_Date__c,
                    Agent_Code_In_Carrier__c,
                    Average_Yearly_Paid_Deposit_Amount__c,
                    Total_Last_Deposit_Amount__c,
                    Agent__c,
                    Agent__r.Name,
                    Premium__c,
                    Policy_Status__c, // raw API value ('1'=Active, etc.) — LWC maps display labels
                    toLabel(Policy_Type__c),
                    Data_Validity_Date__c,
                    Insurance_Start_Date__c,
                    End_Date_Of_The_Insurance_Period__c,
                    Source__c,
                    Available_Benefit_Funds_Balance__c,
                    Payout_Liquidity_Date__c,
                    Total_Accumulation__c,
                    Total_Management_Fee__c,
                    Total_Management_Fee_from_Deposits__c,
                    Total_Management_Fee_from_Saving__c,
                    Total_Management_Fee_Rate_from_Deposits__c,
                    Total_Management_Fee_Rate_from_Savings__c,
                    Retirement_Age__c,
                    Salary_Calc_Code_Policy_Account__c,
                    Old_Age_Pension_Amount__c,
                    Guaranteed_Retirement_Age_Coefficient__c,
                    Insurance_Track_In_The_Pension_Fund__c,
                    Name_Of_The_Insurance_Route__c,
                    Sell_Rep__c,
                    Sell_Rep__r.Name,
                    Annual_Deposit_Total__c,
                    toLabel(Fund_Type__c),
                    Policy_Salary__c,
                    toLabel(Amendment_190__c),
                    Has_Loan__c,
                    Insurance_Amount__c,
                    Agent_Recommendations__c,
                    (
                        SELECT Id, Name, Loan_Amount__c
                        FROM Loans__r
                    ),
                    (
                        SELECT Id, Name, Track_Name__c, Investment_Plan_Code__c
                        FROM Investment_Routes__r
                    ),
                    (
                        SELECT Id, Name
                        FROM Policy_Coverages__r
                    ),
                    (
                        SELECT Id, Recommendation__c
                        FROM Insights__r
                    )
                FROM Life_Policy__c
                WHERE Potential__c = :recordId
                WITH USER_MODE
            ];
            if (policies != null && !policies.isEmpty()) {
                ungroupedPolicies = policies;
            }
        }
        for (Life_Policy__c policy : ungroupedPolicies) {
            String devName = (policy.RecordType.DeveloperName != null)
                ? policy.RecordType.DeveloperName
                : 'Unknown';
            String nameLabel = (String.valueOf(policy.RecordType.Name) != null)
                ? String.valueOf(policy.RecordType.Name)
                : 'Unknown';

            if (!groupedPolicies.containsKey(devName)) {
                groupedPolicies.put(
                    devName,
                    new Map<String, Object>{
                        'label' => nameLabel,
                        'policies' => new List<Life_Policy__c>()
                    }
                );
            }

            ((List<Life_Policy__c>) ((Map<String, Object>) groupedPolicies.get(
                        devName
                    ))
                    .get('policies'))
                .add(policy);
        }

        // Provide raw value → user-locale label map so the LWC can display
        // translated labels while filtering on raw API values
        Map<String, String> statusLabels = new Map<String, String>();
        for (
            Schema.PicklistEntry pe : Life_Policy__c.Policy_Status__c.getDescribe()
                .getPicklistValues()
        ) {
            statusLabels.put(pe.getValue(), pe.getLabel());
        }
        groupedPolicies.put('__statusLabels', statusLabels);

        return groupedPolicies;
    }

    @AuraEnabled(cacheable=false)
    public static Boolean shouldRefresh(String policyId, Id currentParentId) {
        if (String.isBlank(policyId) || currentParentId == null)
            return false;
        Life_Policy__c p = new Life_Policy__c();
        Elementary_Policy__c e = new Elementary_Policy__c();
        List<Life_Policy__c> lp = [
            SELECT Insured_Person__c, Potential__c
            FROM Life_Policy__c
            WHERE Id = :policyId
            LIMIT 1
        ];
        List<Elementary_Policy__c> ep = [
            SELECT Insured_Person__c, Lead__c
            FROM Elementary_Policy__c
            WHERE Id = :policyId
            LIMIT 1
        ];
        if (!lp.isEmpty()) {
            p = lp[0];
        }
        if (!ep.isEmpty()) {
            e = ep[0];
        }
        Set<Id> parents = new Set<Id>{
            p.ProFin__Insured_Person__c,
            p.ProFin__Potential__c,
            e.Lead__c,
            e.Insured_Person__c
        };
        if (parents.contains(currentParentId))
            return true;
        return false;
    }

    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getElementaryPoliciesGroupedByType(
        Id recordId,
        Boolean isContact,
        Long nocache
    ) {
        Map<String, Object> groupedPolicies = new Map<String, Object>();
        List<Elementary_Policy__c> policies;
        if (isContact) {
            policies = [
                SELECT
                    Id,
                    Name,
                    Insurance_Company__c,
                    Insurance_Company__r.Name,
                    Insurance_Company__r.Logo_Static_Resource_Name__c,
                    Policy_Number__c,
                    Policy_Source__c,
                    RecordType.DeveloperName,
                    toLabel(RecordType.Name),
                    Status__c, // raw API value ('1'=Active, etc.) — LWC maps display labels
                    Agent__c,
                    Premium_Amount__c,
                    Cover_Amount__c,
                    Effective_Date__c,
                    Insurance_End_Date__c,
                    Insurance_Start_Date__c,
                    Sell_Rep__c,
                    Sell_Rep__r.Name,
                    (SELECT Id, Name FROM Policy_Coverages__r)
                FROM Elementary_Policy__c
                WHERE Insured_Person__c = :recordId
                WITH USER_MODE
            ];
        } else {
            policies = [
                SELECT
                    Id,
                    Name,
                    Insurance_Company__c,
                    Insurance_Company__r.Name,
                    Insurance_Company__r.Logo_Static_Resource_Name__c,
                    Policy_Number__c,
                    Policy_Source__c,
                    RecordType.DeveloperName,
                    toLabel(RecordType.Name),
                    Status__c, // raw API value ('1'=Active, etc.) — LWC maps display labels
                    Agent__c,
                    Premium_Amount__c,
                    Cover_Amount__c,
                    Effective_Date__c,
                    Insurance_End_Date__c,
                    Insurance_Start_Date__c,
                    Sell_Rep__c,
                    Sell_Rep__r.Name,
                    (SELECT Id, Name FROM Policy_Coverages__r)
                FROM Elementary_Policy__c
                WHERE Lead__c = :recordId
                WITH USER_MODE
            ];
        }

        for (Elementary_Policy__c policy : policies) {
            String devName = (policy.RecordType.DeveloperName != null)
                ? policy.RecordType.DeveloperName
                : 'Unknown_Elementary';
            String nameLabel = (String.valueOf(policy.RecordType.Name) != null)
                ? String.valueOf(policy.RecordType.Name)
                : 'Unknown_Elementary';

            if (!groupedPolicies.containsKey(devName)) {
                groupedPolicies.put(
                    devName,
                    new Map<String, Object>{
                        'label' => nameLabel,
                        'policies' => new List<Elementary_Policy__c>()
                    }
                );
            }

            ((List<Elementary_Policy__c>) ((Map<String, Object>) groupedPolicies.get(
                        devName
                    ))
                    .get('policies'))
                .add(policy);
        }

        // Provide raw value → user-locale label map so the LWC can display
        // translated labels while filtering on raw API values
        Map<String, String> statusLabels = new Map<String, String>();
        for (
            Schema.PicklistEntry pe : Elementary_Policy__c.Status__c.getDescribe()
                .getPicklistValues()
        ) {
            statusLabels.put(pe.getValue(), pe.getLabel());
        }
        groupedPolicies.put('__statusLabels', statusLabels);

        return groupedPolicies;
    }

    public static String normalizeVat(String vat) {
        if (String.isBlank(vat))
            return null;
        String trimmed = vat.replaceFirst('^0+', '');
        while (trimmed.length() < 9)
            trimmed = '0' + trimmed;
        return trimmed;
    }

    @AuraEnabled(cacheable=true)
    public static List<Operation__c> getOperationsForPolicies(
        Id recordId,
        Boolean isContact,
        Long nocache
    ) {
        List<Operation__c> operations;
        if (isContact) {
            operations = [
                SELECT
                    Id,
                    Name,
                    toLabel(Operation_Type__c),
                    toLabel(Status__c),
                    Life_Policy__c,
                    Life_Policy__r.Name,
                    Life_Policy__r.Policy_Number__c,
                    toLabel(Life_Policy__r.RecordType.Name),
                    Carrier__c,
                    Carrier__r.Name,
                    Finance_Consult__c,
                    Insured_Person__c,
                    CreatedDate
                FROM Operation__c
                WHERE Insured_Person__c = :recordId
                ORDER BY CreatedDate DESC
            ];
        } else {
            operations = [
                SELECT
                    Id,
                    Name,
                    toLabel(Operation_Type__c),
                    toLabel(Status__c),
                    Life_Policy__c,
                    Life_Policy__r.Name,
                    Life_Policy__r.Policy_Number__c,
                    toLabel(Life_Policy__r.RecordType.Name),
                    Carrier__c,
                    Carrier__r.Name,
                    Finance_Consult__c,
                    Insured_Person__c,
                    CreatedDate
                FROM Operation__c
                WHERE Finance_Consult__c = :recordId
                ORDER BY CreatedDate DESC
            ];
        }
        System.Debug('operations: ' + operations);
        return operations;
    }

    @AuraEnabled
    public static Id createOperation(
        String recordId,
        String policyId,
        String operationType,
        Boolean isContact
    ) {
        if (recordId == null) {
            throw new AuraHandledException('Missing required fields: recordId');
        }
        Map<String, String> opTypeMap = new Map<String, String>{
            '1' => 'ביטול',
            '2' => 'ניוד',
            '3' => 'שינוי',
            '4' => 'ביטול והעברה',
            '5' => 'הוספה'
        };
        String opName = '';
        Operation__c newOperation;
        Life_Policy__c policy;
        List<Life_Policy__c> policies = [
            SELECT Id, Name, Policy_Number__c
            FROM Life_Policy__c
            WHERE Id = :policyId
        ];

        if (!policies.isEmpty()) {
            policy = policies[0];
        }

        if (policy != null) {
            String opType = opTypeMap.get(operationType);
            opName =
                (opType != null ? opType : 'ללא פעולה') +
                ' - ' +
                policy.Name +
                ' - ' +
                policy.Policy_Number__c;
        } else if (operationType == '5') {
            opName = opTypeMap.get('5');
        }

        if (isContact) {
            List<Contact> contacts = [
                SELECT Id, Name
                FROM Contact
                WHERE Id = :recordId
                LIMIT 1
            ];
            if (!contacts.isEmpty()) {
                Contact contact = contacts[0];
            }
            newOperation = new Operation__c(
                Name = opName,
                Insured_Person__c = recordId,
                Life_Policy__c = policyId,
                Operation_Type__c = (operationType != null)
                    ? operationType
                    : '5',
                Status__c = 'New'
            );
        } else {
            List<Finance_Consult__c> finances = [
                SELECT Id, Name
                FROM Finance_Consult__c
                WHERE Id = :recordId
                LIMIT 1
            ];
            if (!finances.isEmpty()) {
                Finance_Consult__c finance = finances[0];
            }
            newOperation = new Operation__c(
                Name = opName,
                Finance_Consult__c = recordId,
                Life_Policy__c = policyId,
                Operation_Type__c = (operationType != null)
                    ? operationType
                    : '5',
                Status__c = 'New'
            );
        }

        insert newOperation;
        return newOperation.Id;
    }

    @AuraEnabled(cacheable=false)
    public static Map<String, Object> getCalculationFormData(
        Id policyId,
        Id carrierId,
        Boolean isContact,
        Long nocache
    ) {
        Map<String, Object> result = new Map<String, Object>();

        Life_Policy__c policy = [
            SELECT
                Id,
                Name,
                Policy_Number__c,
                First_Joining_Date__c,
                Total_Accumulation__c,
                Insured_Salary__c,
                Retirement_Age__c,
                Program_Type__c,
                Total_Management_Fee__c,
                Total_Management_Fee_from_Deposits__c,
                Total_Management_Fee_from_Saving__c,
                RecordType.DeveloperName,
                Carrier__r.Name,
                Insured_Person__r.Name,
                Insured_Person__r.Gender__c,
                Insured_Person__r.Marital_Status__c,
                Insured_Person__r.Birthdate,
                Insured_Person__r.Smoker_Mandatory__c,
                Insured_Person__r.Employment_Status__c,
                Potential__r.Name,
                Potential__r.Gender__c,
                Potential__r.martial_status__c,
                Potential__r.Birth_Date__c,
                Potential__r.Is_Smoker__c,
                Insurance_Track_In_The_Pension_Fund__c,
                Total_Management_Fee_Rate_from_Savings__c,
                Total_Management_Fee_Rate_from_Deposits__c,
                Policy_Salary__c,
                Annual_Deposit_Total__c,
                Name_Of_The_Insurance_Route__c,
                Insurance_Amount__c,
                Secondary_Insured__c,
                Secondary_Insured__r.Birthdate,
                Secondary_Insured__r.Gender__c,
                Secondary_Insured__r.FirstName,
                Secondary_Insured__r.LastName,
                Secondary_Insured__r.National_ID__c,
                Policy_Status__c,
                Fund_Type__c,
                // Tier B fields for Gemel/Hishtalmut pure-snapshot pattern
                // (see gemel-hishtalmut-forms-snapshot plan §1 Tier B)
                Deposit_Amount__c,
                Old_Age_Pension_Amount__c,
                twoTeamAPI_PolicyPresetId__c,
                Agent_Number__r.Agent_Number_in_the_Insure__c
            FROM Life_Policy__c
            WHERE Id = :policyId
            LIMIT 1
        ];

        List<Account> carriers = [
            SELECT Id, Name, ProducerID_2TEAM__c
            FROM Account
            WHERE Id = :carrierId
        ];

        List<Deposit__c> deposits = [
            SELECT Id, Contribution_Type__c, Deposit_Percentage_Per__c
            FROM Deposit__c
            WHERE Life_Policy__c = :policyId
        ];

        List<Policy_Coverage__c> covers = [
            SELECT
                Id,
                Code_Coverage_Appendix__c,
                Coverage_Starting_Date__c,
                Evolving_Disability__c,
                Waiver_of_Disability_Coverage_60__c,
                Old_Age_Pension_Retirement_Age__c,
                Coverage_Waiver__c,
                Medical_Addition_In_Percentages_Per__c,
                Coverage_Discount_Rate_Per__c
            FROM Policy_Coverage__c
            WHERE Life_Policy__c = :policyId
            LIMIT 1
        ];

        String devNameForBalance = policy.RecordType?.DeveloperName != null
            ? policy.RecordType.DeveloperName
            : '';
        Boolean isGemelHishtalmut = PratCalculatorGemelHishtalmutParser.isGemelHishtalmut(
            devNameForBalance
        );

        // Route_Type__c filter:
        //   Pension:          '2' only (ongoing-contribution routes drive the form).
        //   Gemel/Hishtalmut: '1' and '2' — paid-up policies have only '1' routes,
        //                     but the Investment_Plan_Code__c on those rows still
        //                     carries the KerenNo/VAT needed by the LWC fund picker.
        Set<String> allowedRouteTypes = isGemelHishtalmut
            ? new Set<String>{ '1', '2' }
            : new Set<String>{ '2' };
        List<Investment_Route__c> investmentRoutes = [
            SELECT
                Id,
                Track_Name__c,
                Investment_Plan_Code__c,
                Deposit_Type__c,
                Percentage_Ongoing_Contribution_Per__c
            FROM Investment_Route__c
            WHERE
                Life_Policy__c = :policyId
                AND Route_Type__c IN :allowedRouteTypes
        ];

        // Gemel/Hishtalmut: return raw Balance__c rows for the LWC to aggregate.
        // The LWC set policyData() maps typeCode '1' -> BalanceForCapital and
        // '2'/'3' -> BalanceForKizva (form-layer semantics, user-editable values).
        // Mirrors the existing InvestmentRoutes raw-rows pattern below.
        List<Map<String, Object>> balanceRows = new List<Map<String, Object>>();
        if (isGemelHishtalmut) {
            for (Balance__c bal : [
                SELECT Balance_Type_Code__c, Total_Accumulated_Savings_Cur__c
                FROM Balance__c
                WHERE Life_Policy__c = :policyId
            ]) {
                balanceRows.add(
                    new Map<String, Object>{
                        'typeCode' => bal.Balance_Type_Code__c,
                        'amount' => bal.Total_Accumulated_Savings_Cur__c
                    }
                );
            }
        }

        Decimal yieldValue = 0.0438;
        Decimal managmentDeposit = convertPercentageToDecimal(
            policy.Total_Management_Fee_Rate_from_Deposits__c
        );
        Decimal managmentSaving = convertPercentageToDecimal(
            policy.Total_Management_Fee_Rate_from_Savings__c
        );
        Decimal compensationTotal = 0.00;
        Decimal employerCompensationTotal = 0.00;
        Decimal employeeCompensationTotal = 0.00;
        Boolean disabilityPrograss;
        Boolean disabilityFrancesca = false;
        Boolean disabilityInsurance;
        Decimal oldAge = policy.Retirement_Age__c;
        String insuranceRoute = '';
        String kerenNo = '';
        String vatNumber = '';
        String fundNumber = '';

        if (!carriers.isEmpty()) {
            Account carrier = carriers[0];
            if (!String.isBlank(carrier.ProducerID_2TEAM__c)) {
                fundNumber = carrier.ProducerID_2TEAM__c;
            }
        }

        // TODO: migrate this deposit aggregation into the LWC calculator forms'
        // set policyData() — parallel to the gemel/hishtalmut Balance aggregation
        // that was moved to providentFundCalculatorForm / educationFundCalculatorForm.
        // Contribution-type codes ('1'/'2'/'3'/'8'/'9') are form-layer business
        // semantics and belong in the form module, not the query controller.
        if (!deposits.isEmpty()) {
            for (Deposit__c deposit : deposits) {
                Decimal pct = (deposit.Deposit_Percentage_Per__c != null)
                    ? deposit.Deposit_Percentage_Per__c
                    : 0;
                String ct = deposit.Contribution_Type__c;
                if (ct == '1') {
                    compensationTotal += pct;
                } else if (ct == '3' || ct == '9') {
                    // '3' = employer (pension/gemel), '9' = employer (hishtalmut)
                    employerCompensationTotal += pct;
                } else if (ct == '2' || ct == '8') {
                    // '2' = employee (pension/gemel), '8' = employee (hishtalmut)
                    employeeCompensationTotal += pct;
                }
            }
        }

        result.put('JoinDate', policy.First_Joining_Date__c);

        if (!covers.isEmpty()) {
            Policy_Coverage__c cover = covers[0];

            disabilityPrograss = (cover.Evolving_Disability__c == '1')
                ? true
                : false;
            disabilityInsurance = (cover.Waiver_of_Disability_Coverage_60__c ==
                '1')
                ? true
                : false;
            oldAge = (cover.Old_Age_Pension_Retirement_Age__c != null)
                ? cover.Old_Age_Pension_Retirement_Age__c
                : oldAge;

            // Risk-specific coverage fields - raw data (transformations in frontend)
            result.put('IsRelease', cover.Coverage_Waiver__c);
            result.put(
                'MedicalSupplement',
                cover.Medical_Addition_In_Percentages_Per__c
            );
            result.put(
                'DiscountPercentage',
                cover.Coverage_Discount_Rate_Per__c
            );
        }

        compensationTotal = convertPercentageToDecimal(compensationTotal);
        employerCompensationTotal = convertPercentageToDecimal(
            employerCompensationTotal
        );
        employeeCompensationTotal = convertPercentageToDecimal(
            employeeCompensationTotal
        );

        // Pension-specific: extract KerenNo, InsuranceRoute and VAT via merge algorithm
        Boolean isPensionFund = (policy.RecordType != null &&
        policy.RecordType.DeveloperName == 'Pension_Fund');
        if (isPensionFund) {
            String track = policy.Insurance_Track_In_The_Pension_Fund__c;
            String coverage = (!covers.isEmpty() &&
                !String.isBlank(covers[0].Code_Coverage_Appendix__c))
                ? covers[0].Code_Coverage_Appendix__c
                : '';
            Map<String, String> extracted = PensionFundIdentityParser.extractInsuranceRouteIdentity(
                track,
                coverage
            );
            vatNumber = extracted.get('VAT');
            kerenNo = extracted.get('KerenNo');
            insuranceRoute = extracted.get('InsuranceRoute');
        }

        // populates the "JSON API structure" Input for 2Team from Salesforce policy records
        result.put('policyId', policy.Id);
        result.put('policyName', policy.Name);
        result.put('policyNumber', policy.Policy_Number__c);
        result.put('personName', policy.Insured_Person__r?.Name);
        result.put('VAT', vatNumber);

        // KerenNo resolution:
        // Pension: extracted from Insurance_Track_In_The_Pension_Fund__c via PensionFundIdentityParser.
        // Gemel/Hishtalmut: resolved in the LWC (providentFundCalculatorForm /
        //   educationFundCalculatorForm) by matching InvestmentRoutes[0].investmentPlanCode
        //   against the known fund keys in PROVIDENT_FUND_DATA / EDUCATION_FUND_DATA.
        //   The fund-key list lives in the LWC config (single source of truth), so keren
        //   resolution belongs there — Apex just passes the raw InvestmentRoutes through.
        result.put(
            'KerenNo',
            isPensionFund ? kerenNo : (isGemelHishtalmut ? '' : fundNumber)
        );
        result.put('InsuranceRoute', insuranceRoute);
        result.put('InsuranceName', policy.Name_Of_The_Insurance_Route__c);
        // Pass RecordType so providentFundCalculatorForm can filter fund options by record type
        result.put('RecordType', devNameForBalance);

        // Ensure isContact has a valid value (default to true if null)
        // Gender is stored in Gender__c (values: '1' = Male, '2' = Female) for both Contacts and Potentials
        Boolean isContactSafe = (isContact == null) ? true : isContact;
        String genderValue = isContactSafe
            ? policy.Insured_Person__r?.Gender__c
            : policy.Potential__r?.Gender__c;
        result.put('Gender', genderValue);
        result.put(
            'FamilyState',
            isContactSafe
                ? policy.Insured_Person__r?.Marital_Status__c
                : policy.Potential__r?.martial_status__c
        );
        result.put(
            'BirthDate',
            (isContact)
                ? policy.Insured_Person__r?.Birthdate
                : policy.Potential__r?.Birth_Date__c
        );

        result.put('BalanceForPension', policy.Total_Accumulation__c);
        // Gemel/Hishtalmut: raw Balance__c rows — LWC aggregates into BalanceForKizva/BalanceForCapital.
        // See providentFundCalculatorForm / educationFundCalculatorForm set policyData().
        result.put('Balances', balanceRows);

        // Tier-B form keys for Gemel/Hishtalmut pure-snapshot pattern:
        // Populated at calculator open-time so the Forms snapshot builder
        // (FormsProvidentFundSnapshotBuilder / FormsEducationFundSnapshotBuilder)
        // can be a pure JSON transformer with zero SOQL.
        if (isGemelHishtalmut) {
            PratCalculatorGemelHishtalmutParser.populateTierBKeys(
                result,
                policy,
                covers
            );
        }
        result.put('Salary', policy.Policy_Salary__c);
        result.put(
            'FreelancerDeposit',
            policy.Annual_Deposit_Total__c != null
                ? (policy.Annual_Deposit_Total__c / 12)
                      .setScale(2, RoundingMode.HALF_UP)
                : null
        );
        result.put('RetireAge', policy.Retirement_Age__c);
        result.put('RateYield', yieldValue);
        result.put('ManagementFeeOfMonthlyAmount', managmentDeposit);
        result.put('ManagementFeeOfAccumulatedAmount', managmentSaving);
        result.put('CompensationAllocationPercentage', compensationTotal);
        result.put('EmployerAllocationPercentage', employerCompensationTotal);
        result.put('EmployeeAllocationPercentage', employeeCompensationTotal);
        result.put('IsPensionDisabilityProgressWcf', disabilityPrograss);
        result.put('IsPensionDisabilityFrancescaWcf', disabilityFrancesca);
        result.put('IsPensionDisabilityConcessionWcf', disabilityInsurance);
        result.put('PensionEndInsuranceAgeWcf', policy.Retirement_Age__c);
        result.put('IsPensionRiskConcessionWcf', false);
        result.put('AssurancePaymentsWcf', '0');

        // Risk-specific fields: Smoking status
        // Picklist API values: '1' = smoking, '2' = not smoking
        Boolean isSmoking = false;
        if (isContactSafe) {
            // Contact: use Smoker_Mandatory__c picklist
            String smokerValue = policy.Insured_Person__r?.Smoker_Mandatory__c;
            isSmoking = (smokerValue != null && smokerValue.equals('1'));
        } else {
            // Finance_Consult: use Is_Smoker__c picklist
            String smokerValue = policy.Potential__r?.Is_Smoker__c;
            isSmoking = (smokerValue != null && smokerValue.equals('1'));
        }
        result.put('IsSmoking', isSmoking);

        // Additional Risk fields - raw data (no transformations)
        result.put('LifeInsuranceAmount', policy.Insurance_Amount__c);
        result.put('SpouseBirthDate', policy.Secondary_Insured__r?.Birthdate);
        result.put('SpouseGender', policy.Secondary_Insured__r?.Gender__c);
        result.put('SpouseFirstName', policy.Secondary_Insured__r?.FirstName);
        result.put('SpouseLastName', policy.Secondary_Insured__r?.LastName);
        result.put('SpousePid', policy.Secondary_Insured__r?.National_ID__c);
        result.put('HasSecondaryInsured', policy.Secondary_Insured__c != null);

        // Query children from Family_Member__c and expose them to the UI.
        // The LWC merges them into RelatedPersons so the agent can see, edit, and remove
        // them before proceeding. Only what the agent confirms in the form is ever sent to Forms.
        List<Map<String, Object>> familyMemberChildren = new List<Map<String, Object>>();
        if (policy.Insured_Person__c != null) {
            List<Family_Member__c> children = [
                SELECT First_Name__c, Last_Name__c, National_ID__c, Birthdate__c
                FROM Family_Member__c
                WHERE
                    Client__c = :policy.Insured_Person__c
                    AND Relation_Type__c = 'Parent-Child'
            ];
            for (Family_Member__c child : children) {
                familyMemberChildren.add(
                    new Map<String, Object>{
                        'First_Name__c' => child.First_Name__c,
                        'Last_Name__c' => child.Last_Name__c,
                        'National_ID__c' => child.National_ID__c,
                        'Birthdate__c' => child.Birthdate__c
                    }
                );
            }
        }
        result.put('FamilyMemberChildren', familyMemberChildren);

        result.put('PolicyStatus', policy.Policy_Status__c);
        result.put('FundType', policy.Fund_Type__c);

        List<Map<String, Object>> routeData = new List<Map<String, Object>>();
        for (Investment_Route__c ir : investmentRoutes) {
            routeData.add(
                new Map<String, Object>{
                    'trackName' => ir.Track_Name__c,
                    'investmentPlanCode' => ir.Investment_Plan_Code__c,
                    'depositType' => ir.Deposit_Type__c,
                    'ongoingContributionPct' => ir.Percentage_Ongoing_Contribution_Per__c
                }
            );
        }
        result.put('InvestmentRoutes', routeData);

        return result;
    }

    /**
     * @description Returns client demographic data for the "new policy" (add) flow.
     * Unlike getCalculationFormData, this method does not require an existing Life_Policy__c.
     * It queries Contact or Finance_Consult__c directly for the fields needed to pre-populate
     * the calculator forms (Gender, BirthDate, FamilyState, personName, IsSmoking).
     */
    @AuraEnabled(cacheable=false)
    public static Map<String, Object> getClientFormData(
        Id recordId,
        Boolean isContact
    ) {
        Map<String, Object> result = new Map<String, Object>();
        Boolean isContactSafe = (isContact == null) ? true : isContact;

        if (isContactSafe) {
            List<Contact> contacts = [
                SELECT
                    Id,
                    Name,
                    Gender__c,
                    Marital_Status__c,
                    Birthdate,
                    Smoker_Mandatory__c
                FROM Contact
                WHERE Id = :recordId
                LIMIT 1
            ];
            if (!contacts.isEmpty()) {
                Contact c = contacts[0];
                result.put('personName', c.Name);
                result.put('Gender', c.Gender__c);
                result.put('FamilyState', c.Marital_Status__c);
                result.put('BirthDate', c.Birthdate);
                result.put(
                    'IsSmoking',
                    (c.Smoker_Mandatory__c != null &&
                    c.Smoker_Mandatory__c == '1')
                );
            }
        } else {
            List<Finance_Consult__c> finances = [
                SELECT
                    Id,
                    Name,
                    Gender__c,
                    martial_status__c,
                    Birth_Date__c,
                    Is_Smoker__c
                FROM Finance_Consult__c
                WHERE Id = :recordId
                LIMIT 1
            ];
            if (!finances.isEmpty()) {
                Finance_Consult__c f = finances[0];
                result.put('personName', f.Name);
                result.put('Gender', f.Gender__c);
                result.put('FamilyState', f.martial_status__c);
                result.put('BirthDate', f.Birth_Date__c);
                result.put(
                    'IsSmoking',
                    (f.Is_Smoker__c != null && f.Is_Smoker__c == 'Smoking')
                );
            }
        }

        return result;
    }

    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getCombinedPolicyData(
        Id policyId,
        Long nocache
    ) {
        Map<String, Object> combined = new Map<String, Object>();

        List<Life_Policy__c> policies = [
            SELECT
                Id,
                Name,
                Old_Age_Pension_Amount__c,
                Guaranteed_Retirement_Age_Coefficient__c,
                Total_Accumulation__c
            FROM Life_Policy__c
            WHERE Id = :policyId
            LIMIT 1
        ];

        if (policies.isEmpty()) {
            return null;
        }

        Life_Policy__c policy = policies[0];

        for (String fieldName : policy.getPopulatedFieldsAsMap().keySet()) {
            combined.put(fieldName, policy.get(fieldName));
        }

        List<Policy_Coverage__c> covers = [
            SELECT
                Id,
                Disability_Pension_Amount_Cur__c,
                Dependent_Parent_Survivor_Pension_Cur__c,
                The_Cost_of_Disability_Coverage_Cur__c,
                Disabled_Survivor_Pension_Coverage_Cost__c,
                Total_Disability_Pension_Amount_NIS_Cur__c,
                Orphan_s_Survivor_Pension_Insur_Plan_Cur__c,
                Evolving_Disability__c,
                Waiver_of_Disability_Coverage_60__c,
                Old_Age_Pension_Retirement_Age__c
            FROM Policy_Coverage__c
            WHERE Life_Policy__c = :policyId
            LIMIT 1
        ];

        if (!covers.isEmpty()) {
            Policy_Coverage__c cover = covers[0];
            for (String fieldName : cover.getPopulatedFieldsAsMap().keySet()) {
                combined.put(fieldName, cover.get(fieldName));
            }
        }
        return combined;
    }

    @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> getPicklistOptions(
        String sObjectApiName,
        String fieldApiName
    ) {
        List<Map<String, String>> options = new List<Map<String, String>>();

        try {
            Schema.SObjectType sObjType = Schema.getGlobalDescribe()
                .get(sObjectApiName);
            if (sObjType == null)
                return options;

            Schema.DescribeSObjectResult sObjDescribe = sObjType.getDescribe();
            Map<String, Schema.SObjectField> fieldsMap = sObjDescribe.fields.getMap();

            if (!fieldsMap.containsKey(fieldApiName))
                return options;
            Schema.DescribeFieldResult fieldDesc = fieldsMap.get(fieldApiName)
                .getDescribe();

            System.Debug('options: ' + fieldDesc);
            System.Debug('options: ' + options);

            // Extract picklist values - getLabel() returns translated label based on user's language
            for (Schema.PicklistEntry entry : fieldDesc.getPicklistValues()) {
                // Only include active picklist values
                if (entry.isActive()) {
                    options.add(
                        new Map<String, String>{
                            'label' => entry.getLabel(), // Returns label in user's language
                            'value' => entry.getValue()
                        }
                    );
                }
            }
        } catch (Exception e) {
            System.debug('Error fetching picklist options: ' + e.getMessage());
        }
        return options;
    }

    public static String getLastThreeDigits(String input) {
        try {
            if (String.isBlank(input)) {
                return '';
            }

            input = input.trim();
            Integer length = input.length();

            if (length < 3) {
                return input;
            }

            return input.substring(length - 3);
        } catch (Exception e) {
            return '';
        }
    }

    public static String formatDateGeneric(
        Object inputDate,
        String formatPattern
    ) {
        try {
            if (inputDate == null || String.isBlank(formatPattern)) {
                return '';
            }

            if (inputDate instanceof Date) {
                Date d = (Date) inputDate;
                DateTime dt = DateTime.newInstance(
                    d.year(),
                    d.month(),
                    d.day()
                );
                return dt.format(formatPattern);
            }

            if (inputDate instanceof DateTime) {
                return ((DateTime) inputDate).format(formatPattern);
            }

            return '';
        } catch (Exception e) {
            return '';
        }
    }

    public static Decimal convertPercentageToDecimal(Object input) {
        try {
            if (input == null) {
                return Decimal.valueOf('0.00');
            }

            Decimal convertedNumber;

            if (input instanceof Decimal) {
                convertedNumber = (Decimal) input;
            } else if (input instanceof Double) {
                convertedNumber = Decimal.valueOf((Double) input);
            } else if (input instanceof Integer) {
                convertedNumber = Decimal.valueOf((Integer) input);
            } else if (input instanceof Long) {
                convertedNumber = Decimal.valueOf((Long) input);
            } else if (input instanceof String) {
                convertedNumber = Decimal.valueOf((String) input);
            } else {
                return Decimal.valueOf('0.00'); // Unsupported type
            }

            return convertedNumber.divide(100, 10).setScale(4);
        } catch (Exception e) {
            return Decimal.valueOf('0.00');
        }
    }
    // ========================================
    // HELPER: Generic HTTP call to 2Team API
    // ========================================
    private static Map<String, Object> sendToApi(Map<String, Object> mainBody) {
        String url = 'callout:ProFin__Easydoc_API_Getaway/twoteam/engine';
        String requestBody = JSON.serialize(mainBody);

        HttpRequest req = new HttpRequest();
        req.setEndpoint(url);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setBody(requestBody);
        req.setTimeout(60000);

        Http http = new Http();
        HttpResponse res = http.send(req);
        Map<String, Object> response = new Map<String, Object>();

        if (res.getStatusCode() == 202) {
            Map<String, Object> resp = (Map<String, Object>) JSON.deserializeUntyped(
                res.getBody()
            );
            response.put('pending', true);
            response.put('job_id', resp.get('job_id'));
            response.put('status', resp.get('status'));
            return response;
        } else if (res.getStatusCode() == 422) {
            response.put('error', 'Validation (422)');
            response.put('body', res.getBody());
            return response;
        }

        response.put('error', res.getBody());
        return response;
    }

    // ========================================
    // PENSION: Apex transforms payload, then sends
    // ========================================
    // submitCalculateJob: finally sends the populated payload to the 2Team engine
    @AuraEnabled(cacheable=false)
    public static Map<String, Object> submitCalculateJob(
        Map<String, Object> formData,
        String calcType,
        String userId
    ) {
        // PENSION-SPECIFIC MANIPULATION
        Object rawRelated = formData.get('RelatedPersons');
        System.Debug('rawRelated: ' + rawRelated);
        Object rawSalaryCode = formData.get('SalaryCode');
        Object rawSalary = formData.get('Salary');
        Object rawFreelancerDeposit = formData.get('FreelancerDeposit');
        Object rawGender = formData.get('Gender');

        Decimal salary = (rawSalary != null)
            ? Decimal.valueOf(String.valueOf(rawSalary))
            : 0.00;
        Decimal freelancerDeposit = (rawFreelancerDeposit != null)
            ? Decimal.valueOf(String.valueOf(rawFreelancerDeposit))
            : 0.00;
        Integer gender = Integer.valueOf(rawGender);
        // SalaryCode: LWC sends '0' (Employee) or '1' (Freelancer) — cast to Integer and pass through
        Integer salaryCode = (rawSalaryCode != null)
            ? Integer.valueOf(String.valueOf(rawSalaryCode))
            : 0;

        formData.put('Salary', salary);
        formData.put('FreelancerDeposit', freelancerDeposit);
        formData.put('Gender', gender);
        formData.put('SalaryCode', salaryCode);
        // FamilyState: mapped by LWC before sending (0=has secondary insured, 1=no secondary insured)

        // Build main body and send to API
        Map<String, Object> mainBody = new Map<String, Object>();
        mainBody.put('type', calcType);
        mainBody.put('body', formData);
        mainBody.put('source', 'api');
        mainBody.put('user_id', userId);

        return sendToApi(mainBody);
    }

    // ========================================
    // RISK: Payload is API-ready from LWC, just send
    // ========================================
    @AuraEnabled(cacheable=false)
    public static Map<String, Object> submitRiskCalculateJob(
        Map<String, Object> riskPayload,
        String userId
    ) {
        // NO manipulation - payload is ready from riskPayloadBuilder.js
        Map<String, Object> mainBody = new Map<String, Object>();
        mainBody.put('type', 'risk');
        mainBody.put('body', riskPayload);
        mainBody.put('source', 'api');
        mainBody.put('user_id', userId);

        return sendToApi(mainBody);
    }

    // ========================================
    // PROVIDENT FUND (GEMEL) + EDUCATION FUND (HISHTALMUT): Payload is API-ready from LWC
    // MuzarType in body discriminates: 1 = Gemel, 2 = Hishtalmut
    // ========================================
    @AuraEnabled(cacheable=false)
    public static Map<String, Object> submitProvidentEducationFundCalculateJob(
        Map<String, Object> payload,
        String userId
    ) {
        // NO manipulation - payload is ready from providentFundPayloadBuilder.js / educationFundPayloadBuilder.js
        Map<String, Object> mainBody = new Map<String, Object>();
        mainBody.put('type', 'provident_education_fund');
        mainBody.put('body', payload);
        mainBody.put('source', 'api');
        mainBody.put('user_id', userId);

        return sendToApi(mainBody);
    }

    @AuraEnabled
    public static String getPortfolioPdf(Id recordId, Boolean isContact) {
        Blob pdfBlob = generatePortfolioPdfBlob(recordId, isContact);
        if (pdfBlob == null) {
            return null;
        }
        return EncodingUtil.base64Encode(pdfBlob);
    }

    /**
     * Builds the client-portfolio PDF and returns the raw Blob.
     * Shared by getPortfolioPdf (download path) and sendPortfolioReport
     * (send-via-channel path) so the PDF is generated identically for
     * both. Returns null when there is no data to render.
     */
    public static Blob generatePortfolioPdfBlob(
        Id recordId,
        Boolean isContact
    ) {
        Map<String, Object> payload = new Map<String, Object>();
        if (recordId == null) {
            throw new AuraHandledException('Missing record id.');
        }
        payload.put('record_id', recordId);
        Map<String, Object> data = gatherDataForPDF(recordId, isContact);

        if (data == null) {
            return null;
        }
        payload.put('context', data);

        String url = 'callout:ProFin__Easydoc_API_Getaway/portfolio-pdf';
        HttpRequest req = new HttpRequest();
        req.setEndpoint(url);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setBody(JSON.serialize(payload));
        req.setTimeout(60000);

        Http http = new Http();
        HttpResponse res = http.send(req);
        Integer sc = res.getStatusCode();
        if (sc != 200) {
            System.debug(
                LoggingLevel.ERROR,
                'PDF service error body: ' + res.getBody()
            );
            String msg =
                'PDF service error: ' +
                sc +
                ' ' +
                res.getStatus() +
                ' | ' +
                res.getBody();
            throw new AuraHandledException(msg);
        }
        Blob pdfBlob = res.getBodyAsBlob();
        if (pdfBlob == null || pdfBlob.size() == 0) {
            throw new AuraHandledException('Empty PDF content.');
        }
        return pdfBlob;
    }

    /**
     * Two-step "send client report" action behind the new button next
     * to "הפק דוח לקוח":
     *   1. Generate the portfolio PDF behind the scenes (same content as
     *      the download button).
     *   2. Deliver it on the channel the user picked — email / sms /
     *      whatsapp.
     *
     * email    — PDF goes out as a real attachment on a SingleEmailMessage.
     * sms / whatsapp — the API can't carry a binary, so the PDF is saved
     *      as a ContentVersion, exposed through a ContentDistribution
     *      public link, and that link is texted to the client.
     *
     * @param recordId   Contact or Account being analysed.
     * @param isContact  true → recordId is a Contact, false → Account.
     * @param channel    'email' | 'sms' | 'whatsapp'.
     * @return map { success: Boolean, message: String }
     */
    @AuraEnabled
    public static Map<String, Object> sendPortfolioReport(
        Id recordId,
        Boolean isContact,
        String channel
    ) {
        Map<String, Object> result = new Map<String, Object>{
            'success' => false,
            'message' => ''
        };
        if (recordId == null) {
            result.put('message', 'חסר מזהה רשומה');
            return result;
        }
        String ch = (channel == null) ? '' : channel.trim().toLowerCase();
        if (ch != 'email' && ch != 'sms' && ch != 'whatsapp') {
            result.put('message', 'ערוץ שליחה לא נתמך: ' + channel);
            return result;
        }

        // Resolve the recipient (name / email / phone) from the Contact
        // or Account behind the portfolio.
        String recipientName;
        String recipientEmail;
        String recipientPhone;
        if (isContact == true) {
            Contact c = [
                SELECT Id, Name, FirstName, Email, MobilePhone, Phone
                FROM Contact
                WHERE Id = :recordId
                LIMIT 1
            ];
            recipientName = String.isNotBlank(c.FirstName)
                ? c.FirstName
                : c.Name;
            recipientEmail = c.Email;
            recipientPhone = String.isNotBlank(c.MobilePhone)
                ? c.MobilePhone
                : c.Phone;
        } else {
            Account a = [
                SELECT Id, Name, Phone
                FROM Account
                WHERE Id = :recordId
                LIMIT 1
            ];
            recipientName = a.Name;
            recipientPhone = a.Phone;
        }

        // Step 1 — generate the PDF behind the scenes.
        Blob pdfBlob = generatePortfolioPdfBlob(recordId, isContact);
        if (pdfBlob == null || pdfBlob.size() == 0) {
            result.put('message', 'הפקת הדוח נכשלה — אין נתונים');
            return result;
        }

        String dateStamp = Datetime.now().format('dd-MM-yyyy');
        String fileName = 'דוח תיק לקוח ' + dateStamp + '.pdf';

        // Step 2 — deliver on the chosen channel.
        if (ch == 'email') {
            if (String.isBlank(recipientEmail)) {
                result.put('message', 'ללקוח אין כתובת אימייל');
                return result;
            }
            Messaging.EmailFileAttachment attach = new Messaging.EmailFileAttachment();
            attach.setFileName(fileName);
            attach.setBody(pdfBlob);
            attach.setContentType('application/pdf');

            Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
            email.setToAddresses(new List<String>{ recipientEmail });
            email.setSubject('דוח ניתוח תיק');
            email.setPlainTextBody(
                'שלום ' +
                    (recipientName == null ? '' : recipientName) +
                    ',\nמצורף דוח ניתוח התיק שלך.\nבברכה.'
            );
            email.setFileAttachments(
                new List<Messaging.EmailFileAttachment>{ attach }
            );
            if (!Test.isRunningTest()) {
                MessagingService.sendEmail(email);
            }
            result.put('success', true);
            result.put('message', 'הדוח נשלח לאימייל ' + recipientEmail);
            return result;
        }

        // sms / whatsapp — both need a public link to the file.
        if (String.isBlank(recipientPhone)) {
            result.put('message', 'ללקוח אין מספר טלפון');
            return result;
        }

        ContentVersion cv = new ContentVersion();
        cv.Title = fileName;
        cv.PathOnClient = fileName;
        cv.VersionData = pdfBlob;
        cv.IsMajorVersion = true;
        insert cv;

        Id contentDocumentId = [
            SELECT ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
            LIMIT 1
        ]
        .ContentDocumentId;

        // Link the file to the analysed record so it is also retrievable
        // from the record's Files related list.
        insert new ContentDocumentLink(
            ContentDocumentId = contentDocumentId,
            LinkedEntityId = recordId,
            ShareType = 'V',
            Visibility = 'AllUsers'
        );

        ContentDistribution dist = new ContentDistribution();
        dist.Name = 'דוח תיק לקוח - ' + dateStamp;
        dist.ContentVersionId = cv.Id;
        dist.PreferencesAllowViewInBrowser = true;
        dist.PreferencesLinkLatestVersion = true;
        dist.PreferencesNotifyOnVisit = false;
        dist.PreferencesPasswordRequired = false;
        insert dist;

        String publicUrl = [
            SELECT ContentDownloadUrl, DistributionPublicUrl
            FROM ContentDistribution
            WHERE Id = :dist.Id
            LIMIT 1
        ]
        .DistributionPublicUrl;

        String message =
            'שלום ' +
            (recipientName == null ? '' : recipientName) +
            ', מצורף דוח ניתוח התיק שלך: ' +
            publicUrl;

        User u = [
            SELECT
                Id,
                Name,
                Company__c,
                Virtual_Number__c,
                Whatsapp_URI__c,
                Make_Url__c
            FROM User
            WHERE Id = :UserInfo.getUserId()
            LIMIT 1
        ];

        if (ch == 'sms') {
            SmsService.sendGenericSmsAsync(
                u.Virtual_Number__c,
                recipientPhone,
                message
            );
            result.put('success', true);
            result.put('message', 'הדוח נשלח ב-SMS ל-' + recipientPhone);
        } else {
            SmsService.sendReportWhatsappAsync(
                recipientPhone,
                recipientName,
                publicUrl
            );
            result.put('success', true);
            result.put('message', 'הדוח נשלח בוואטסאפ ל-' + recipientPhone);
        }
        return result;
    }

    public static Map<String, Object> gatherDataForPDF(
        Id recordId,
        Boolean isContact
    ) {
        try {
            Id RiskRecordTypeId = Schema.SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
                .get('Risk')
                .getRecordTypeId();

            Id HealthRecordTypeId = Schema.SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
                .get('Health')
                .getRecordTypeId();

            Id AccidentRecordTypeId = Schema.SObjectType.Life_Policy__c.getRecordTypeInfosByDeveloperName()
                .get('Personal_Accident_Insurance')
                .getRecordTypeId();

            Decimal portfolioValue = 0;
            Decimal yearToDateReturn = 0;
            Decimal guaranteedLoanAmount = 0;
            Decimal loanBalance = 0;
            Decimal monthlyPremium = 0;
            Decimal fixedRetirementPension = 0;
            Decimal lifeCombinedSavingsBalance = 0;
            Decimal healthInsuranceBalance = 0;
            Decimal nursingInsuranceBalance = 0;
            Decimal elementaryInsuranceBalance = 0;
            Boolean lifeInsurance = false;
            Boolean healthInsurance = false;
            Boolean accidentInsurance = false;
            Boolean disabilityInsurance = false;
            Map<String, Object> finalData = new Map<String, Object>();
            Map<String, Object> clientData = new Map<String, Object>();
            List<Map<String, Object>> productsData = new List<Map<String, Object>>();
            List<Map<String, Object>> productTypes = new List<Map<String, Object>>();
            List<Investment_Route__c> investments = new List<Investment_Route__c>();
            List<Life_Policy__c> policies = new List<Life_Policy__c>();
            List<Elementary_Policy__c> elementaryPolicies = new List<Elementary_Policy__c>();
            List<Balances_By_Type__c> balancesByType = new List<Balances_By_Type__c>();
            List<Yield__c> yields = new List<Yield__c>();
            List<Loan__c> loans = new List<Loan__c>();
            if (!isContact) {
                List<Finance_Consult__c> finances = [
                    SELECT Id, Name, National_ID_VAT_Number__c, Birth_Date__c
                    FROM Finance_Consult__c
                    WHERE Id = :recordId
                ];
                if (finances.isEmpty()) {
                    return null;
                }

                Finance_Consult__c finance = finances[0];
                clientData.put(
                    'name',
                    (!String.isBlank(finance.Name)) ? finance.Name : ''
                );
                clientData.put(
                    'national_id',
                    (!String.isBlank(finance.National_ID_VAT_Number__c))
                        ? finance.National_ID_VAT_Number__c
                        : ''
                );
                clientData.put(
                    'birth_date',
                    (finance.Birth_Date__c != null)
                        ? finance.Birth_Date__c
                        : null
                );
                policies = [
                    SELECT
                        Id,
                        Name,
                        Potential__c,
                        Policy_Number__c,
                        toLabel(Policy_Status__c),
                        toLabel(Program_Type__c),
                        Carrier__r.Name,
                        Total_Expected_Savings_at_Ret_No_Prem__c,
                        Total_Expected_Savings_at_Retirement__c,
                        Total_Last_Deposit_Amount__c,
                        Total_Last_Deposit_to_Accumulated_Saving__c,
                        Total_Management_Fee__c,
                        Total_Management_Fee_from_Deposits__c,
                        Total_Management_Fee_from_Saving__c,
                        Total_Management_Fee_Rate_from_Savings__c,
                        Total_Management_Fee_Rate_from_Deposits__c,
                        Total_Accumulation__c,
                        Annual_Deposit_Total__c,
                        Payout_Liquidity_Date__c,
                        Premium__c,
                        Amendment_190__c,
                        Insured_Salary__c,
                        RecordTypeId,
                        RecordType.DeveloperName,
                        RecordType.Name
                    FROM Life_Policy__c
                    WHERE Potential__c = :recordId
                ];
                elementaryPolicies = [
                    SELECT
                        Id,
                        Name,
                        Policy_Number__c,
                        Insurance_Company__r.Name,
                        RecordType.DeveloperName,
                        Premium_Amount__c,
                        Lead__c
                    FROM Elementary_Policy__c
                    WHERE Lead__c = :recordId
                ];
                balancesByType = [
                    SELECT
                        Id,
                        Name,
                        Finance_Consult__c,
                        Amount__c,
                        RecordType.DeveloperName,
                        Record_Type_in_Hebrew__c
                    FROM Balances_By_Type__c
                    WHERE Finance_Consult__c = :recordID
                ];
                yields = [
                    SELECT
                        Id,
                        Name,
                        Net_Return_Credited_From_StartofYear_Per__c,
                        Carrier__r.Name
                    FROM Yield__c
                    WHERE Finance_Consult__c = :recordID
                ];
                loans = [
                    SELECT
                        Id,
                        Name,
                        The_Loan_Balance__c,
                        Carrier__r.Name,
                        Loan_Amount__c
                    FROM Loan__c
                    WHERE Finance_Consult__c = :recordId
                ];
                investments = [
                    SELECT
                        Id,
                        Name,
                        Carrier__r.Name,
                        Accumulated_Amount_in_the_Route_Cur__c,
                        Deposit_Type__c,
                        Investment_Plan_Code__c,
                        Net_Yield_Per__c,
                        Life_Policy__c
                    FROM Investment_Route__c
                    WHERE Finance_Consult__c = :recordId
                ];
            } else {
                List<Contact> contacts = [
                    SELECT Id, Name, National_ID__c, BirthDate
                    FROM Contact
                    WHERE Id = :recordId
                ];
                if (contacts.isEmpty()) {
                    return null;
                }
                Contact contact = contacts[0];
                clientData.put(
                    'name',
                    (!String.isBlank(Contact.Name)) ? Contact.Name : ''
                );
                clientData.put(
                    'national_id',
                    (!String.isBlank(Contact.National_ID__c))
                        ? Contact.National_ID__c
                        : ''
                );
                clientData.put(
                    'birth_date',
                    (Contact.BirthDate != null) ? Contact.BirthDate : null
                );
                policies = [
                    SELECT
                        Id,
                        Name,
                        Potential__c,
                        Insured_Person__c,
                        Policy_Number__c,
                        toLabel(Policy_Status__c),
                        toLabel(Program_Type__c),
                        Carrier__r.Name,
                        Total_Expected_Savings_at_Ret_No_Prem__c,
                        Total_Expected_Savings_at_Retirement__c,
                        Total_Last_Deposit_Amount__c,
                        Total_Last_Deposit_to_Accumulated_Saving__c,
                        Total_Management_Fee__c,
                        Total_Management_Fee_from_Deposits__c,
                        Total_Management_Fee_from_Saving__c,
                        Total_Management_Fee_Rate_from_Savings__c,
                        Total_Management_Fee_Rate_from_Deposits__c,
                        Total_Accumulation__c,
                        Annual_Deposit_Total__c,
                        Payout_Liquidity_Date__c,
                        Premium__c,
                        Amendment_190__c,
                        Insured_Salary__c,
                        RecordTypeId,
                        RecordType.DeveloperName,
                        RecordType.Name
                    FROM Life_Policy__c
                    WHERE Insured_Person__c = :recordId
                ];
                elementaryPolicies = [
                    SELECT
                        Id,
                        Name,
                        Policy_Number__c,
                        Insured_Person__c,
                        Insurance_Company__r.Name,
                        RecordType.DeveloperName,
                        Premium_Amount__c,
                        Lead__c
                    FROM Elementary_Policy__c
                    WHERE Insured_Person__c = :recordId
                ];
                balancesByType = [
                    SELECT
                        Id,
                        Name,
                        Finance_Consult__c,
                        Insured_Person__c,
                        Amount__c,
                        RecordType.DeveloperName,
                        Record_Type_in_Hebrew__c
                    FROM Balances_By_Type__c
                    WHERE Insured_Person__c = :recordID
                ];
                yields = [
                    SELECT
                        Id,
                        Name,
                        Finance_Consult__c,
                        Insured_Person__c,
                        Net_Return_Credited_From_StartofYear_Per__c,
                        Carrier__r.Name
                    FROM Yield__c
                    WHERE Insured_Person__c = :recordID
                ];
                loans = [
                    SELECT
                        Id,
                        Name,
                        Finance_Consult__c,
                        Insured_Person__c,
                        The_Loan_Balance__c,
                        Carrier__r.Name,
                        Loan_Amount__c
                    FROM Loan__c
                    WHERE Insured_Person__c = :recordId
                ];
                investments = [
                    SELECT
                        Id,
                        Name,
                        Insured_Person__c,
                        Finance_Consult__c,
                        Carrier__r.Name,
                        Accumulated_Amount_in_the_Route_Cur__c,
                        Deposit_Type__c,
                        Investment_Plan_Code__c,
                        Net_Yield_Per__c,
                        Life_Policy__c
                    FROM Investment_Route__c
                    WHERE Insured_Person__c = :recordId
                ];
            }
            Map<String, List<Investment_Route__c>> investmentByPolicyId = new Map<String, List<Investment_Route__c>>();
            if (!investments.isEmpty()) {
                for (Investment_Route__c investment : investments) {
                    if (
                        !investmentByPolicyId.containsKey(
                            investment.Life_Policy__c
                        )
                    ) {
                        investmentByPolicyId.put(
                            investment.Life_Policy__c,
                            new List<Investment_Route__c>()
                        );
                    }
                    investmentByPolicyId.get(investment.Life_Policy__c)
                        .add(investment);
                }
            }
            if (!policies.isEmpty()) {
                for (Life_Policy__c policy : policies) {
                    List<Investment_Route__c> policyInvestments = investmentByPolicyId.get(
                        policy.Id
                    );
                    Map<String, Object> policyObject = new Map<String, Object>();
                    List<Map<String, Object>> tracks = new List<Map<String, Object>>();
                    portfolioValue += (policy.Total_Accumulation__c != null)
                        ? policy.Total_Accumulation__c
                        : 0;
                    monthlyPremium += (policy.Premium__c != null)
                        ? policy.Premium__c
                        : 0;
                    if (policy.RecordTypeId == RiskRecordTypeId) {
                        lifeInsurance = true;
                        lifeCombinedSavingsBalance += (policy.Total_Accumulation__c !=
                            null)
                            ? policy.Total_Accumulation__c
                            : 0;
                    }
                    if (policy.RecordTypeId == HealthRecordTypeId) {
                        healthInsurance = true;
                        healthInsuranceBalance += (policy.Total_Accumulation__c !=
                            null)
                            ? policy.Total_Accumulation__c
                            : 0;
                    }
                    if (policy.RecordTypeId == AccidentRecordTypeId) {
                        accidentInsurance = true;
                    }
                    policyObject.put(
                        'company_name',
                        (String.isBlank(policy.Carrier__r.Name))
                            ? ''
                            : policy.Carrier__r.Name
                    );
                    policyObject.put(
                        'product_type',
                        (String.isBlank(policy.RecordType.Name))
                            ? ''
                            : policy.RecordType.Name
                    );
                    policyObject.put(
                        'balance',
                        (policy.Total_Accumulation__c == null)
                            ? 0
                            : policy.Total_Accumulation__c
                    );
                    policyObject.put(
                        'validity_date',
                        (policy.Payout_Liquidity_Date__c == null)
                            ? null
                            : policy.Payout_Liquidity_Date__c
                    );
                    policyObject.put(
                        'status',
                        (String.isBlank(policy.Policy_Status__c))
                            ? ''
                            : policy.Policy_Status__c
                    );
                    policyObject.put(
                        'policy_number',
                        (String.isBlank(policy.Policy_Number__c))
                            ? ''
                            : policy.Policy_Number__c
                    );
                    policyObject.put(
                        'employment_status',
                        (String.isBlank(policy.Program_Type__c))
                            ? ''
                            : policy.Program_Type__c
                    );
                    policyObject.put(
                        'annual_deposits',
                        (policy.Annual_Deposit_Total__c == null)
                            ? 0
                            : policy.Annual_Deposit_Total__c
                    );
                    policyObject.put(
                        'is_190_compliant',
                        (String.isBlank(policy.ProFin__Amendment_190__c))
                            ? ''
                            : policy.ProFin__Amendment_190__c
                    );
                    policyObject.put('compensation_amount', 0);
                    policyObject.put(
                        'management_fee_deposit',
                        (policy.Total_Management_Fee_Rate_from_Deposits__c ==
                            null)
                            ? 0
                            : policy.Total_Management_Fee_Rate_from_Deposits__c
                    );
                    policyObject.put(
                        'management_fee_balance',
                        (policy.Total_Management_Fee_Rate_from_Savings__c ==
                            null)
                            ? 0
                            : policy.Total_Management_Fee_Rate_from_Savings__c
                    );
                    policyObject.put(
                        'reported_salary',
                        (policy.Insured_Salary__c == null)
                            ? 0
                            : policy.Insured_Salary__c
                    );
                    policyObject.put('last_year_balance', 0);
                    if (
                        policyInvestments != null &&
                        !policyInvestments.isEmpty()
                    ) {
                        for (Investment_Route__c iv : policyInvestments) {
                            tracks.add(
                                new Map<String, Object>{
                                    'track_name' => (String.isBlank(iv.Name))
                                        ? ''
                                        : iv.Name,
                                    'track_number' => (String.isBlank(
                                            iv.Investment_Plan_Code__c
                                        ))
                                        ? ''
                                        : iv.Investment_Plan_Code__c,
                                    'ytd_return' => (iv.Net_Yield_Per__c ==
                                        null)
                                        ? 0
                                        : iv.Net_Yield_Per__c,
                                    'track_accumulated_amount' => (iv.Accumulated_Amount_in_the_Route_Cur__c ==
                                        null)
                                        ? 0
                                        : iv.Accumulated_Amount_in_the_Route_Cur__c
                                }
                            );
                        }
                    }
                    policyObject.put('tracks', tracks);
                    productsData.add(policyObject);
                }
            }
            if (!elementaryPolicies.isEmpty()) {
                for (
                    Elementary_Policy__c elementaryPolicy : elementaryPolicies
                ) {
                    monthlyPremium += (elementaryPolicy.Premium_Amount__c !=
                        null)
                        ? elementaryPolicy.Premium_Amount__c
                        : 0;
                    elementaryInsuranceBalance += (elementaryPolicy.Premium_Amount__c !=
                        null)
                        ? elementaryPolicy.Premium_Amount__c
                        : 0;
                }
            }
            if (!balancesByType.isEmpty()) {
                for (Balances_By_Type__c balance : balancesByType) {
                    Map<String, Object> balanceMap = new Map<String, Object>{
                        'name' => balance.Record_Type_in_Hebrew__c,
                        'value' => balance.Amount__c,
                        'percentage' => 0.00
                    };
                    productTypes.add(balanceMap);
                }
            }
            if (!yields.isEmpty()) {
                for (Yield__c yield : yields) {
                    yearToDateReturn += (yield.Net_Return_Credited_From_StartofYear_Per__c !=
                        null)
                        ? yield.Net_Return_Credited_From_StartofYear_Per__c
                        : 0;
                }
            }
            if (!loans.isEmpty()) {
                for (Loan__c loan : loans) {
                    guaranteedLoanAmount += (loan.Loan_Amount__c != null)
                        ? loan.Loan_Amount__c
                        : 0;
                    loanBalance += (loan.The_Loan_Balance__c != null)
                        ? loan.The_Loan_Balance__c
                        : 0;
                }
            }
            clientData.put('portfolio_value', portfolioValue);
            clientData.put('year_to_date_return', yearToDateReturn);
            clientData.put('guaranteed_loan_amount', guaranteedLoanAmount);
            clientData.put('loan_balance', loanBalance);
            clientData.put('monthly_premium', monthlyPremium);
            clientData.put('fixed_retirement_pension', fixedRetirementPension);
            clientData.put(
                'life_combined_savings_balance',
                lifeCombinedSavingsBalance
            );
            clientData.put('health_insurance_balance', healthInsuranceBalance);
            clientData.put(
                'nursing_insurance_balance',
                nursingInsuranceBalance
            );
            clientData.put(
                'elementary_insurance_balance',
                elementaryInsuranceBalance
            );
            clientData.put('life_insurance', lifeInsurance);
            clientData.put('health_insurance', healthInsurance);
            clientData.put('accident_insurance', accidentInsurance);
            clientData.put('disability_insurance', disabilityInsurance);
            Date today = Date.today();
            Datetime dt = Datetime.newInstance(
                today.year(),
                today.month(),
                today.day()
            );
            String formattedDate = dt.format('dd/MM/yyyy');
            finalData.put('client', clientData);
            finalData.put('report_date', formattedDate);
            finalData.put('product_types', productTypes);
            finalData.put('products', productsData);

            return finalData;
        } catch (Exception e) {
            System.debug('error on gatherDataForPDF: ' + e.getMessage());
            return null;
        }
    }

    @AuraEnabled(cacheable=false)
    public static Map<String, Object> pollCalculateJob(String jobId) {
        String url = 'callout:ProFin__Easydoc_API_Getaway/twoteam/jobs';
        Map<String, Object> body = new Map<String, Object>{ 'job_id' => jobId };

        HttpRequest req = new HttpRequest();
        req.setEndpoint(url);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setBody(JSON.serialize(body));
        req.setTimeout(30000);

        Http http = new Http();
        HttpResponse res = http.send(req);

        Map<String, Object> resp;
        if (res.getStatusCode() == 200) {
            resp = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
            String status = (String) resp.get('status');
            Boolean done = (status == 'done');
            resp.put('done', done);
            if (status == 'error') {
                resp.put('isError', true);
            }
        } else {
            resp = new Map<String, Object>{ 'error' => res.getBody() };
            Boolean isError = true;
            resp.put('isError', isError);
        }
        return resp;
    }

    @AuraEnabled(cacheable=true)
    public static List<Account> getCarriers() {
        Id carrierRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Insurance_Companies')
            .getRecordTypeId();

        List<Account> carries = [
            SELECT Id, Name, ProducerID_2TEAM__c, ProFin__Vat_Number__c
            FROM Account
            WHERE
                RecordTypeId = :carrierRecordTypeId
                AND ProducerID_2TEAM__c != NULL
        ];

        return carries;
    }

    @AuraEnabled(cacheable=true)
    public static List<RecordType> getRecordTypes(String objectName) {
        List<RecordType> recordTypes = [
            SELECT Id, toLabel(Name), toLabel(Description), DeveloperName
            FROM RecordType
            WHERE
                SobjectType = :objectName
                AND DeveloperName != 'General'
                AND DeveloperName != 'Bafi'
                AND IsActive = TRUE
            WITH SYSTEM_MODE
        ];
        return recordTypes;
    }

    public class ExternalSourcePolicyResult {
        @AuraEnabled
        public String policyId;
        @AuraEnabled
        public String policyName;
        @AuraEnabled
        public String policyNumber;
        @AuraEnabled
        public String policyType; // 'Life' or 'Elementary'
        @AuraEnabled
        public String source;
        @AuraEnabled
        public String ownerType; // 'Contact' or 'Finance_Consult'
        @AuraEnabled
        public String ownerId;
        @AuraEnabled
        public String ownerName;
        @AuraEnabled
        public String recordTypeName;
        @AuraEnabled
        public String carrierName;
    }

    /**
     * Returns all Life and Elementary policies whose source is NOT 'Har Habitoh'
     * and NOT 'Mislaka' (Mislaka 9100), together with the owning Contact or
     * Finance_Consult record.
     */
    @AuraEnabled(cacheable=true)
    public static List<ExternalSourcePolicyResult> getPoliciesFromExternalSources() {
        List<ExternalSourcePolicyResult> results = new List<ExternalSourcePolicyResult>();

        Set<String> excludedSources = new Set<String>{
            'Har Habitoh',
            'Mislaka'
        };

        // ── Life Policies ──────────────────────────────────────────────────────
        List<Life_Policy__c> lifePolicies = [
            SELECT
                Id,
                Name,
                Policy_Number__c,
                toLabel(Source__c),
                toLabel(RecordType.Name),
                Carrier__r.Name,
                Insured_Person__c,
                Insured_Person__r.Name,
                Potential__c,
                Potential__r.Name
            FROM Life_Policy__c
            WHERE Source__c NOT IN :excludedSources
            WITH USER_MODE
            ORDER BY Name
        ];

        for (Life_Policy__c pol : lifePolicies) {
            ExternalSourcePolicyResult r = new ExternalSourcePolicyResult();
            r.policyId = pol.Id;
            r.policyName = pol.Name;
            r.policyNumber = pol.Policy_Number__c;
            r.policyType = 'Life';
            r.source = pol.Source__c;
            r.recordTypeName = pol.RecordType.Name;
            r.carrierName = pol.Carrier__r?.Name;

            if (pol.Insured_Person__c != null) {
                r.ownerType = 'Contact';
                r.ownerId = pol.Insured_Person__c;
                r.ownerName = pol.Insured_Person__r?.Name;
            } else if (pol.Potential__c != null) {
                r.ownerType = 'Finance_Consult';
                r.ownerId = pol.Potential__c;
                r.ownerName = pol.Potential__r?.Name;
            }

            results.add(r);
        }

        // ── Elementary Policies ────────────────────────────────────────────────
        List<Elementary_Policy__c> elementaryPolicies = [
            SELECT
                Id,
                Name,
                Policy_Number__c,
                toLabel(Policy_Source__c),
                toLabel(RecordType.Name),
                Insurance_Company__r.Name,
                Insured_Person__c,
                Insured_Person__r.Name,
                Lead__c,
                Lead__r.Name
            FROM Elementary_Policy__c
            WHERE Policy_Source__c NOT IN :excludedSources
            WITH USER_MODE
            ORDER BY Name
        ];

        for (Elementary_Policy__c pol : elementaryPolicies) {
            ExternalSourcePolicyResult r = new ExternalSourcePolicyResult();
            r.policyId = pol.Id;
            r.policyName = pol.Name;
            r.policyNumber = pol.Policy_Number__c;
            r.policyType = 'Elementary';
            r.source = pol.Policy_Source__c;
            r.recordTypeName = pol.RecordType.Name;
            r.carrierName = pol.Insurance_Company__r?.Name;

            if (pol.Insured_Person__c != null) {
                r.ownerType = 'Contact';
                r.ownerId = pol.Insured_Person__c;
                r.ownerName = pol.Insured_Person__r?.Name;
            } else if (pol.Lead__c != null) {
                r.ownerType = 'Finance_Consult';
                r.ownerId = pol.Lead__c;
                r.ownerName = pol.Lead__r?.Name;
            }

            results.add(r);
        }

        return results;
    }
}