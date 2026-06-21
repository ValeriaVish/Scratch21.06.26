public with sharing class EmailServiceUtils {
    /**
     * Retrieves the full Email Service Address dynamically based on the service name.
     *
     * @param serviceName The name of the Email Service (e.g., 'ServiceName').
     * @return The full dynamically generated email address or null if not found.
     */
    public static String getEmailServiceAddress(String serviceName) {
        try {
            // Query the EmailServicesFunction using the service name
            EmailServicesFunction emailFunction;
            EmailServicesAddress emailServicesAddress;

            List<EmailServicesFunction> emailFunctions = [
                SELECT Id
                FROM EmailServicesFunction
                WHERE FunctionName = :serviceName
                LIMIT 1
            ];

            if (emailFunctions.isEmpty()) {
                System.debug(
                    'No Email Service Function found for: ' + serviceName
                );
                return null;
            }

            emailFunction = emailFunctions[0];

            // Query the EmailServicesAddress using the function's ID
            List<EmailServicesAddress> emailServicesAddresses = [
                SELECT Id, LocalPart, EmailDomainName
                FROM EmailServicesAddress
                WHERE FunctionId = :emailFunction.Id
                LIMIT 1
            ];

            if (emailServicesAddresses.isEmpty()) {
                System.debug(
                    'No Email Service Address found for FunctionId: ' +
                    emailFunction.Id
                );
                return null;
            }

            emailServicesAddress = emailServicesAddresses[0];

            // Construct the full email address dynamically
            String fullEmailAddress =
                emailServicesAddress.LocalPart +
                '@' +
                emailServicesAddress.EmailDomainName;
            return fullEmailAddress;
        } catch (Exception e) {
            System.debug(
                'Error retrieving Email Service Address: ' + e.getMessage()
            );
            return null;
        }
    }
}