public class FinanceSummeryReportController {
    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getStatus(Id financeId) {
        Map<String, Object> response = new Map<String, Object>();
        Map<String, String> mislakaMap = new Map<String, String>();
        Map<String, String> harHabitohMap = new Map<String, String>();
        Map<String, String> pratMap = new Map<String, String>();
        try {
            Id mislakaPwRecordTypeId = SObjectType.Request_Log__c.getRecordTypeInfosByDeveloperName()
                .get('Mislaka')
                .getRecordTypeId();

            Id harHabituchPwRecordTypeId = SObjectType.Request_Log__c.getRecordTypeInfosByDeveloperName()
                .get('Har_Habitoh')
                .getRecordTypeId();

            Id mislakaRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                .get('Mislaka')
                .getRecordTypeId();

            Id harHabituchRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                .get('Har_Habituch')
                .getRecordTypeId();

            Id pratRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                .get('Prat')
                .getRecordTypeId();

            Id insuranceCompaniesRecordTypeId = SObjectType.Load_Identifier__c.getRecordTypeInfosByDeveloperName()
                .get('Insurance_Companies')
                .getRecordTypeId();

            List<Load_Identifier__c> mislakaLoadIdentifiers = [
                SELECT
                    Id,
                    Name,
                    CreatedDate,
                    toLabel(Load_Status__c),
                    Potential__c
                FROM Load_Identifier__c
                WHERE
                    RecordTypeId = :mislakaRecordTypeId
                    AND Potential__c = :financeId
                ORDER BY LastModifiedDate DESC
                LIMIT :1
            ];

            List<Load_Identifier__c> harHabituchLoadIdentifiers = [
                SELECT
                    Id,
                    Name,
                    CreatedDate,
                    toLabel(Load_Status__c),
                    Potential__c
                FROM Load_Identifier__c
                WHERE
                    RecordTypeId = :harHabituchRecordTypeId
                    AND Potential__c = :financeId
                ORDER BY LastModifiedDate DESC
                LIMIT :1
            ];

            List<Load_Identifier__c> pratLoadIdentifiers = [
                SELECT
                    Id,
                    Name,
                    CreatedDate,
                    toLabel(Load_Status__c),
                    Potential__c
                FROM Load_Identifier__c
                WHERE
                    RecordTypeId = :pratRecordTypeId
                    AND Potential__c = :financeId
                ORDER BY LastModifiedDate DESC
                LIMIT :1
            ];

            List<Request_Log__c> pwMislakaRequestRecords = [
                SELECT
                    Id,
                    Name,
                    toLabel(Signing_Document_Status__c),
                    Potential_Policy__c,
                    toLabel(RecordType.Name),
                    RecordType.DeveloperName,
                    Signature_date__c,
                    Power_Of_Attorney_Type__c
                FROM Request_Log__c
                WHERE
                    Potential_Policy__c = :financeId
                    AND Power_Of_Attorney_Type__c = '3'
                ORDER BY LastModifiedDate DESC
                LIMIT 1
            ];

            List<Request_Log__c> pwHarHabitohRequestRecords = [
                SELECT
                    Id,
                    Name,
                    toLabel(Signing_Document_Status__c),
                    Potential_Policy__c,
                    toLabel(RecordType.Name),
                    RecordType.DeveloperName,
                    Signature_date__c,
                    Power_Of_Attorney_Type__c
                FROM Request_Log__c
                WHERE
                    Potential_Policy__c = :financeId
                    AND Power_Of_Attorney_Type__c = '4'
                ORDER BY LastModifiedDate DESC
                LIMIT 1
            ];

            if (!mislakaLoadIdentifiers.isEmpty()) {
                System.Debug(
                    'mislakaLoadIdentifiers not empty: ' +
                    mislakaLoadIdentifiers
                );
                mislakaMap.put(
                    'status',
                    mislakaLoadIdentifiers[0].Load_Status__c
                );
            } else {
                mislakaMap.put('status', '');
            }

            if (!pwMislakaRequestRecords.isEmpty()) {
                mislakaMap.put(
                    'pw',
                    String.valueOf(pwMislakaRequestRecords[0].Signature_date__c)
                );
            } else {
                mislakaMap.put('pw', '');
            }

            if (!harHabituchLoadIdentifiers.isEmpty()) {
                harHabitohMap.put(
                    'status',
                    harHabituchLoadIdentifiers[0].Load_Status__c
                );
            } else {
                harHabitohMap.put('status', '');
            }

            if (!pwHarHabitohRequestRecords.isEmpty()) {
                harHabitohMap.put(
                    'pw',
                    String.valueOf(
                        pwHarHabitohRequestRecords[0].Signature_date__c
                    )
                );
            } else {
                harHabitohMap.put('pw', '');
            }

            if (!pratLoadIdentifiers.isEmpty()) {
                pratMap.put('status', pratLoadIdentifiers[0].Load_Status__c);
            } else {
                pratMap.put('status', '');
            }

            response.put('Mislaka', mislakaMap);
            response.put('Har_Habituch', harHabitohMap);
            response.put('Prat', pratMap);
        } catch (Exception e) {
            mislakaMap.put('status', '');
            mislakaMap.put('pw', '');
            harHabitohMap.put('pw', '');
            harHabitohMap.put('status', '');
            pratMap.put('status', '');
            response.put('Mislaka', mislakaMap);
            response.put('Har_Habituch', harHabitohMap);
            response.put('Prat', pratMap);
        }
        return response;
    }

    @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> getFinanceRecordTypes(
        Id financeId
    ) {
        List<Map<String, String>> recordTypes = new List<Map<String, String>>();
        List<ProFin__Finance_Consult__c> Finance = [
            SELECT Id, RecordType.Id
            FROM ProFin__Finance_Consult__c
            WHERE Id = :financeId
        ];
        // Query all active record types for the Contact object
        for (RecordType rt : [
            SELECT Id, Name, DeveloperName
            FROM RecordType
            WHERE SObjectType = 'ProFin__Finance_Consult__c' AND IsActive = TRUE
        ]) {
            Map<String, String> recordTypeInfo = new Map<String, String>();
            recordTypeInfo.put('Id', rt.Id);
            recordTypeInfo.put('Name', rt.Name);
            recordTypeInfo.put('DeveloperName', rt.Name);
            if (Finance[0].RecordType.Id == rt.Id) {
                recordTypeInfo.put('currentRecordType', rt.Id);
            }
            recordTypes.add(recordTypeInfo);
        }
        System.Debug(recordTypes);
        return recordTypes;
    }
}