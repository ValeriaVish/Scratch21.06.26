/**
 * Runs after a managed-package install to finish wiring up the Forms Integration Site.
 * For source-deployed orgs (scratch / direct deploy), an admin triggers the same logic
 * manually via the "Forms Setup" LWC button, since InstallHandler only runs on package installs.
 */
global class FormsSitePostInstall implements InstallHandler {
    global void onInstall(InstallContext context) {
        // Safe to call on upgrade too — the service returns success if the assignment already exists.
        FormsSiteSetupService.assignGuestPermissionSet();
    }
}