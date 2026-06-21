@IsTest
private class LifePolicyTriggerHandlerTest {
    /**
     * The PFS-399 mismatch repro: Apex pipelines (HarHabitohInsertionController, MislakaBuilder)
     * and the Lightning UI populate ONLY Carrier__c, never Insurance_Company__c. The old flow
     * filtered by Insurance_Company__c → undercounted. The new trigger queries Carrier__c.
     */
    @IsTest
    static void inserting_life_with_only_carrier_field_set_increments_total() {
        Account carrier = createCarrier('Clal Test');
        Account household = createHousehold('Smith');

        Test.startTest();
        insert new Life_Policy__c(
            Name = 'L',
            Household__c = household.Id,
            Carrier__c = carrier.Id
            // Insurance_Company__c intentionally null — reproduces BMC field-mismatch bug
        );
        Test.stopTest();

        Account result = [
            SELECT Total_Policies__c
            FROM Account
            WHERE Id = :carrier.Id
        ];
        System.assertEquals(
            1,
            result.Total_Policies__c,
            'Carrier-only Life policy should still count'
        );
    }

    @IsTest
    static void changing_carrier_decrements_old_and_increments_new() {
        Account oldCarrier = createCarrier('Clal Test');
        Account newCarrier = createCarrier('Migdal Test');
        Account household = createHousehold('Smith');

        Life_Policy__c p = new Life_Policy__c(
            Name = 'L',
            Household__c = household.Id,
            Carrier__c = oldCarrier.Id
        );
        insert p;

        Test.startTest();
        p.Carrier__c = newCarrier.Id;
        update p;
        Test.stopTest();

        Map<Id, Account> after = new Map<Id, Account>(
            [
                SELECT Total_Policies__c
                FROM Account
                WHERE Id IN (:oldCarrier.Id, :newCarrier.Id)
            ]
        );
        System.assertEquals(0, after.get(oldCarrier.Id).Total_Policies__c);
        System.assertEquals(1, after.get(newCarrier.Id).Total_Policies__c);
    }

    @IsTest
    static void deleting_policy_decrements_carrier_total() {
        Account carrier = createCarrier('Clal Test');
        Account household = createHousehold('Smith');
        Life_Policy__c p = new Life_Policy__c(
            Name = 'L',
            Household__c = household.Id,
            Carrier__c = carrier.Id
        );
        insert p;
        Account before = [
            SELECT Total_Policies__c
            FROM Account
            WHERE Id = :carrier.Id
        ];
        System.assertEquals(1, before.Total_Policies__c);

        Test.startTest();
        delete p;
        Test.stopTest();

        Account after = [
            SELECT Total_Policies__c
            FROM Account
            WHERE Id = :carrier.Id
        ];
        System.assertEquals(
            0,
            after.Total_Policies__c,
            'Delete should decrement carrier total'
        );
    }

    @IsTest
    static void undeleting_policy_restores_carrier_total() {
        Account carrier = createCarrier('Clal Test');
        Account household = createHousehold('Smith');
        Life_Policy__c p = new Life_Policy__c(
            Name = 'L',
            Household__c = household.Id,
            Carrier__c = carrier.Id
        );
        insert p;
        delete p;
        Account after_delete = [
            SELECT Total_Policies__c
            FROM Account
            WHERE Id = :carrier.Id
        ];
        System.assertEquals(0, after_delete.Total_Policies__c);

        Test.startTest();
        undelete p;
        Test.stopTest();

        Account after_undelete = [
            SELECT Total_Policies__c
            FROM Account
            WHERE Id = :carrier.Id
        ];
        System.assertEquals(
            1,
            after_undelete.Total_Policies__c,
            'Undelete should restore the count'
        );
    }

    @IsTest
    static void updating_unrelated_field_does_not_change_carrier_total() {
        // Refactor-fidelity guard: helper must only recompute when Carrier__c changes.
        // If a future maintainer removes that gate, this test catches it.
        Account carrier = createCarrier('Clal Test');
        Account household = createHousehold('Smith');
        Life_Policy__c p = new Life_Policy__c(
            Name = 'Original Name',
            Household__c = household.Id,
            Carrier__c = carrier.Id
        );
        insert p;

        // Sentinel-overwrite so any unwanted recompute is detectable.
        update new Account(Id = carrier.Id, Total_Policies__c = 999);

        Test.startTest();
        p.Name = 'Renamed'; // unrelated field update — Carrier__c unchanged
        update p;
        Test.stopTest();

        Account after = [
            SELECT Total_Policies__c
            FROM Account
            WHERE Id = :carrier.Id
        ];
        System.assertEquals(
            999,
            after.Total_Policies__c,
            'Unrelated update must not trigger recompute (sentinel must be preserved)'
        );
    }

    @IsTest
    static void policies_insert_250_records_does_not_blow_governor() {
        Account carrier = createCarrier('Clal Test');
        Account household = createHousehold('HH');

        List<Life_Policy__c> policies = new List<Life_Policy__c>();
        for (Integer i = 0; i < 250; i++) {
            policies.add(
                new Life_Policy__c(
                    Name = 'L' + i,
                    Household__c = household.Id,
                    Carrier__c = carrier.Id
                )
            );
        }
        Test.startTest();
        insert policies;
        Test.stopTest();

        Account result = [
            SELECT Total_Policies__c
            FROM Account
            WHERE Id = :carrier.Id
        ];
        System.assertEquals(250, result.Total_Policies__c);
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