@IsTest
private class ElementaryPolicyTriggerHandlerTest {
    @IsTest
    static void inserting_elementary_policy_increments_carrier_total() {
        Account carrier = createCarrier('Clal Test');
        Account household = createHousehold('Smith');

        Test.startTest();
        insert new Elementary_Policy__c(
            Name = 'P',
            Household__c = household.Id,
            Insurance_Company__c = carrier.Id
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
            'Inserting one policy should set total to 1'
        );
    }

    @IsTest
    static void changing_carrier_decrements_old_and_increments_new() {
        Account oldCarrier = createCarrier('Clal Test');
        Account newCarrier = createCarrier('Migdal Test');
        Account household = createHousehold('Smith');

        Elementary_Policy__c p = new Elementary_Policy__c(
            Name = 'P',
            Household__c = household.Id,
            Insurance_Company__c = oldCarrier.Id
        );
        insert p;

        Test.startTest();
        p.Insurance_Company__c = newCarrier.Id;
        update p;
        Test.stopTest();

        Map<Id, Account> after = new Map<Id, Account>(
            [
                SELECT Total_Policies__c
                FROM Account
                WHERE Id IN (:oldCarrier.Id, :newCarrier.Id)
            ]
        );
        System.assertEquals(
            0,
            after.get(oldCarrier.Id).Total_Policies__c,
            'Old carrier should be 0'
        );
        System.assertEquals(
            1,
            after.get(newCarrier.Id).Total_Policies__c,
            'New carrier should be 1'
        );
    }

    @IsTest
    static void deleting_policy_decrements_carrier_total() {
        Account carrier = createCarrier('Clal Test');
        Account household = createHousehold('Smith');
        Elementary_Policy__c p = new Elementary_Policy__c(
            Name = 'P',
            Household__c = household.Id,
            Insurance_Company__c = carrier.Id
        );
        insert p;
        // Sanity: pre-condition is 1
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
        Elementary_Policy__c p = new Elementary_Policy__c(
            Name = 'P',
            Household__c = household.Id,
            Insurance_Company__c = carrier.Id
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
        // Refactor-fidelity guard: helper must only recompute when Insurance_Company__c changes.
        // If a future maintainer removes that gate, this test catches it.
        Account carrier = createCarrier('Clal Test');
        Account household = createHousehold('Smith');
        Elementary_Policy__c p = new Elementary_Policy__c(
            Name = 'Original Name',
            Household__c = household.Id,
            Insurance_Company__c = carrier.Id
        );
        insert p;

        // Manually set Total_Policies__c to a sentinel value so any unwanted recompute is detectable.
        update new Account(Id = carrier.Id, Total_Policies__c = 999);

        Test.startTest();
        p.Name = 'Renamed'; // unrelated field update — Insurance_Company__c unchanged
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

        List<Elementary_Policy__c> policies = new List<Elementary_Policy__c>();
        for (Integer i = 0; i < 250; i++) {
            policies.add(
                new Elementary_Policy__c(
                    Name = 'P' + i,
                    Household__c = household.Id,
                    Insurance_Company__c = carrier.Id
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
        System.assertEquals(
            250,
            result.Total_Policies__c,
            'Bulk insert of 250 should set total to 250'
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