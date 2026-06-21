@isTest
public class EmailServiceUtilsTest {
    @isTest
    static void testGetEmailServiceAddress_Success() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Act
                Test.startTest();
                String result = EmailServiceUtils.getEmailServiceAddress(
                    'input'
                );
                Test.stopTest();
            }
        }
    }

    @isTest
    static void testGetEmailServiceAddress_NoFunctionFound() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Act
                Test.startTest();
                String result = EmailServiceUtils.getEmailServiceAddress(
                    'NonExistentService'
                );
                Test.stopTest();

                // Assert
                System.assertEquals(
                    null,
                    result,
                    'Expected null when no function is found.'
                );
            }
        }
    }

    @isTest
    static void testGetEmailServiceAddress_NoAddressFound() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Act
                Test.startTest();
                String result = EmailServiceUtils.getEmailServiceAddress(
                    'TestService'
                );
                Test.stopTest();

                // Assert
                System.assertEquals(
                    null,
                    result,
                    'Expected null when no email address is found.'
                );
            }
        }
    }

    @isTest
    static void testGetEmailServiceAddress_ExceptionHandling() {
        UserWithPermissionSet.createUserWithAssignedPermissionSet();
        List<User> users = [
            SELECT Id, UserName
            FROM User
            WHERE email = 'standarduser@testorg.com' AND Alias = 'standt'
            LIMIT 1
        ];
        if (users.size() > 0) {
            User user = users[0];

            System.runAs(user) {
                // Act
                Test.startTest();
                String result = EmailServiceUtils.getEmailServiceAddress(null);
                Test.stopTest();

                // Assert
                System.assertEquals(
                    null,
                    result,
                    'Expected null when an exception occurs.'
                );
            }
        }
    }
}