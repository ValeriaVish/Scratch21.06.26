public without sharing class NotificationPublisher {
    CustomNotificationType notificationType;

    @TestVisible
    static List<String> testCapturedMessages = new List<String>();

    public NotificationPublisher(string notificationApiName) {
        notificationType = [
            SELECT Id, MasterLabel, DeveloperName
            FROM CustomNotificationType
            WHERE DeveloperName = :notificationApiName
            LIMIT 1
        ];
    }

    public void publishNotification(
        string message,
        string targetRecordId,
        string targetPageReference,
        String userId
    ) {
        if (Test.isRunningTest()) {
            testCapturedMessages.add(message);
        }
        Messaging.CustomNotification notification = new Messaging.CustomNotification();
        notification.setTitle(notificationType.MasterLabel);
        notification.setNotificationTypeId(notificationType.Id);
        notification.setBody(message);
        if (targetrecordId != null) {
            notification.setTargetId(targetRecordId);
        } else if (targetPageReference != null) {
            notification.setTargetPageRef(targetPageReference);
        }
        String recipientId = (userId != null) ? userId : UserInfo.getUserId();

        notification.send(new Set<string>{ recipientId });
    }
}