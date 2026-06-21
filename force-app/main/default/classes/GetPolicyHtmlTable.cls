public with sharing class GetPolicyHtmlTable {
    @InvocableMethod(
        label='Get Life Policies Ids And Create Html Table'
        description='Get Life Policies Ids And Create Html Table'
    )
    public static List<String> getPolicyHtmlTable(List<Request> requests) {
        List<ProFin__Life_Policy__c> LifePoliciesIds = requests[0]
            .LifePoliciesIds;
        List<String> results = new List<String>();

        // Replace 'Policy__c' with your actual object API name
        List<Life_Policy__c> policies = [
            SELECT
                Id,
                Name,
                Policy_Number__c,
                Agent_Recommendations__c,
                Policy_Status__c,
                Total_Management_Fee_Rate_from_Deposits__c,
                Total_Management_Fee_Rate_from_Savings__c,
                Investment_Routes__c,
                Carrier__r.Name
            FROM Life_Policy__c
            WHERE Id IN :LifePoliciesIds
        ];

        String htmlTable = '<table border="1" dir="rtl" style="border-collapse:collapse; width:100%; text-align:right;font-size:16px;">';
        htmlTable += '<tr><th>מוצר</th><th>יצרן</th><th>מס׳ מוצר</th><th>מסלולי השקעה</th><th>דמנה"ל מצבירה</th><th>דמנה"ל מהפקדה</th><th>המלצות סוכן</th></tr>';

        for (Life_Policy__c policy : policies) {
            htmlTable += '<tr>';
            htmlTable += '<td>' + policy.Name + '</td>';
            htmlTable +=
                '<td>' +
                (policy.Carrier__r.Name != null ? policy.Carrier__r.Name : '') +
                '</td>';
            htmlTable +=
                '<td>' +
                (String.valueOf(policy.Policy_Number__c) != null
                    ? String.valueOf(policy.Policy_Number__c)
                    : '') +
                +'</td>';
            htmlTable +=
                '<td>' +
                (String.valueOf(policy.Investment_Routes__c) != null
                    ? String.valueOf(policy.Investment_Routes__c)
                    : '') +
                +'</td>';
            htmlTable +=
                '<td>' +
                (String.valueOf(
                        policy.Total_Management_Fee_Rate_from_Savings__c
                    ) != null
                    ? String.valueOf(
                          policy.Total_Management_Fee_Rate_from_Savings__c
                      )
                    : '') +
                '</td>';
            htmlTable +=
                '<td>' +
                (String.valueOf(
                        policy.Total_Management_Fee_Rate_from_Deposits__c
                    ) != null
                    ? String.valueOf(
                          policy.Total_Management_Fee_Rate_from_Deposits__c
                      )
                    : '') +
                '</td>';
            htmlTable +=
                '<td>' +
                (String.valueOf(policy.Agent_Recommendations__c) != null
                    ? String.valueOf(policy.Agent_Recommendations__c)
                    : '') +
                '</td>';
            //htmlTable += '<td>' + policy.Policy_Status__c + '</td>';
            htmlTable += '</tr>';
        }

        htmlTable += '</table>';
        results.add(htmlTable);
        return results;
    }

    public class Request {
        @InvocableVariable(label='LifePoliciesIds' required=true)
        public List<ProFin__Life_Policy__c> LifePoliciesIds;
    }
}