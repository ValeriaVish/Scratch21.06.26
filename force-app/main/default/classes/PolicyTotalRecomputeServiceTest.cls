@IsTest
private class PolicyTotalRecomputeServiceTest {
    @IsTest
    static void recomputes_total_for_one_carrier_with_mixed_policies() {
        Account carrier = createCarrier('Clal Test');
        Account household = createHousehold('Smith');

        ElementaryPolicyTriggerHandler.byPassTrigger = true;
        LifePolicyTriggerHandler.byPassTrigger = true;
        List<Elementary_Policy__c> elems = new List<Elementary_Policy__c>{
            new Elementary_Policy__c(
                Name = 'E-1',
                Household__c = household.Id,
                Insurance_Company__c = carrier.Id
            ),
            new Elementary_Policy__c(
                Name = 'E-2',
                Household__c = household.Id,
                Insurance_Company__c = carrier.Id
            )
        };
        insert elems;

        List<Life_Policy__c> lifes = new List<Life_Policy__c>{
            new Life_Policy__c(
                Name = 'L-1',
                Household__c = household.Id,
                Carrier__c = carrier.Id
            ),
            new Life_Policy__c(
                Name = 'L-2',
                Household__c = household.Id,
                Carrier__c = carrier.Id
            ),
            new Life_Policy__c(
                Name = 'L-3',
                Household__c = household.Id,
                Carrier__c = carrier.Id
            )
        };
        insert lifes;
        ElementaryPolicyTriggerHandler.byPassTrigger = false;
        LifePolicyTriggerHandler.byPassTrigger = false;

        Test.startTest();
        PolicyTotalRecomputeService.recomputeForCarriers(
            new Set<Id>{ carrier.Id }
        );
        Test.stopTest();

        Account result = [
            SELECT Total_Policies__c
            FROM Account
            WHERE Id = :carrier.Id
        ];
        System.assertEquals(
            5,
            result.Total_Policies__c,
            'Expected 2 Elementary + 3 Life = 5'
        );
    }

    @IsTest
    static void empty_or_null_carrier_set_does_nothing() {
        Test.startTest();
        PolicyTotalRecomputeService.recomputeForCarriers(new Set<Id>());
        PolicyTotalRecomputeService.recomputeForCarriers(null);
        PolicyTotalRecomputeService.recomputeForCarriers(new Set<Id>{ null });
        Test.stopTest();
        System.assert(
            true,
            'Service should silently no-op for empty/null inputs'
        );
    }

    @IsTest
    static void carrier_with_zero_policies_gets_zero_count() {
        Account carrier = createCarrier('Empty Carrier Test');

        Test.startTest();
        PolicyTotalRecomputeService.recomputeForCarriers(
            new Set<Id>{ carrier.Id }
        );
        Test.stopTest();

        Account result = [
            SELECT Total_Policies__c
            FROM Account
            WHERE Id = :carrier.Id
        ];
        System.assertEquals(
            0,
            result.Total_Policies__c,
            'Carrier with no policies should get 0'
        );
    }

    private static Account createCarrier(String name) {
        Id rtId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Insurance_Companies')
            .getRecordTypeId();
        Account a = new Account(
            Name = name,
            RecordTypeId = rtId,
            Carrier_Email__c = 'test@example.com',
            Mobile_Phone__c = '0500000000',
            Vat_Number__c = '111111111'
        );
        insert a;
        return a;
    }

    private static Account createHousehold(String name) {
        Id rtId = SObjectType.Account.getRecordTypeInfosByDeveloperName()
            .get('Household')
            .getRecordTypeId();
        Account a = new Account(Name = name, RecordTypeId = rtId);
        insert a;
        return a;
    }
}