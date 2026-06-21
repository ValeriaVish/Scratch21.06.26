// `without sharing` so package automation can find its own templates even when
// admins set the template folder to Hidden (which restricts folder visibility,
// causing `with sharing` SOQL to return zero rows).
public without sharing class EmailTemplateLookup {
    public static EmailTemplate getByDeveloperName(String developerName) {
        List<EmailTemplate> rows = [
            SELECT Id, Subject, Body
            FROM EmailTemplate
            WHERE DeveloperName = :developerName
            LIMIT 1
        ];
        return rows.isEmpty() ? null : rows[0];
    }
}