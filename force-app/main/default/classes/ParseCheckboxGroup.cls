public with sharing class ParseCheckboxGroup {
    @InvocableMethod(
        label='Parse Selected Values'
        description='Parse the selected values into a collection'
    )
    public static List<list<string>> parseValuesIntoCollection(
        List<string> values
    ) {
        if (!(values.isEmpty())) {
            String valuesStr = values[0];

            List<String> valuesList = valuesStr.split(';');

            List<String> valuesWithNoEmptyString = new List<String>();
            for (String value : valuesList) {
                if (value != '') {
                    valuesWithNoEmptyString.add(value);
                }
            }

            return new List<List<String>>{ valuesWithNoEmptyString };
        } else {
            return null;
        }
    }
}