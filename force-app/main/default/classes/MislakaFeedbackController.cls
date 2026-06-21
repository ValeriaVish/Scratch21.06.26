public class MislakaFeedbackController implements Queueable {
    private Load_Identifier__c log;
    private FeedbackWrapper.MislakaFeedback payload;
    private String currentUserId = UserInfo.getUserId();
    private Account carrier;
    NotificationPublisher pub = new NotificationPublisher('Productive_B2B');

    // Constructor to pass the payload list
    public MislakaFeedbackController(
        Load_Identifier__c log,
        FeedbackWrapper.MislakaFeedback payload,
        Account carrier
    ) {
        this.log = log;
        this.payload = payload;
        this.carrier = carrier;
    }

    // The execute method of the Queueable interface
    public void execute(QueueableContext context) {
        try {
            Boolean isFailed = false;

            if (payload == null || log == null) {
                pub.publishNotification(
                    'שגיאה בטעינת קובץ היזון חוזר מהמסלקה - חסר מזהה טעינה בבקשה',
                    currentUserId,
                    null,
                    currentUserId
                );
                return;
            }

            System.Debug('payload: ' + payload);
            List<Input_From_External_System__c> inputList = new List<Input_From_External_System__c>();
            if (
                payload.MashovBeramatReshuma != null &&
                !payload.MashovBeramatReshuma.isEmpty()
            ) {
                for (
                    FeedbackWrapper.MashovBeramatReshuma mashov : payload.MashovBeramatReshuma
                ) {
                    Input_From_External_System__c input;
                    if (payload.MashovBeramatKovetz != null) {
                        input = createInput(
                            mashov,
                            payload.MashovBeramatKovetz,
                            log
                        );
                    } else {
                        input = createInput(mashov, null, log);
                    }
                    if (input != null) {
                        inputList.add(input);
                    }
                }
            } else {
                if (payload.MashovBeramatKovetz != null) {
                    Input_From_External_System__c input;
                    input = createInput(null, payload.MashovBeramatKovetz, log);
                    if (input != null) {
                        inputList.add(input);
                    }
                }
            }

            update log;

            DataBase.insert(inputList);

            String messageValue = (log.Mislaka_Number__c != null)
                ? log.Mislaka_Number__c
                : log.File_Name__c;

            pub.publishNotification(
                'היזון חוזר מהמסלקה נכנס ! : ' + messageValue,
                log.Id,
                null,
                currentUserId
            );
        } catch (Exception e) {
            pub.publishNotification(
                'שגיאה בקבלת היזון חוזר מהמסלקה ' + e.getMessage(),
                log.Id,
                null,
                currentUserId
            );
        }
    }

    private Input_From_External_System__c createInput(
        FeedbackWrapper.MashovBeramatReshuma mashov,
        FeedbackWrapper.MashovBeramatKovetz mashovBeramatKovetz,
        Load_Identifier__c log
    ) {
        Boolean isFailed = false;
        Id inputRecordTypeId = SObjectType.Input_From_External_System__c.getRecordTypeInfosByDeveloperName()
            .get('Mislaka_Event')
            .getRecordTypeId();
        Input_From_External_System__c input = new Input_From_External_System__c();
        input.RecordTypeId = inputRecordTypeId;
        input.Load_Identifier_Lookup__c = log.Id;
        input.Last_Load_Date__c = Date.Today();
        input.Feedback_Type__c = payload.SUG_MASHOV;
        input.Feedback_Level__c = payload.RAMAT_MASHOV;
        if (log.Insured_Person__c != null) {
            input.Insured_Person__c = log.Insured_Person__c;
        }

        if (log.Potential__c != null) {
            input.Potential__c = log.Potential__c;
        }

        if (carrier != null) {
            input.Carrier__c = carrier.Id;
        }
        if (mashov != null && String.isNotBlank(mashov.MISPAR_MISLAKA)) {
            if (log.Mislaka_Number__c == null) {
                log.Mislaka_Number__c = mashov.MISPAR_MISLAKA;
            }
            input.Mislaka_Number__c = mashov.MISPAR_MISLAKA;
        }

        if (mashov != null && String.isNotBlank(mashov.STATUS_RESHUMA)) {
            input.Feedback_Record_Status__c = mashov.STATUS_RESHUMA;
            if (mashov.STATUS_RESHUMA != '1') {
                isFailed = true;
                input.Failed__c = true;
                log.Load_Status__c = 'Failed';
            } else {
                log.Load_Status__c = 'Partial Data Received';
            }
        }

        if (mashovBeramatKovetz != null) {
            isFailed = true;
            input.Failed__c = true;
            log.Load_Status__c = 'Failed';
            input.Feedback_file_level_error__c = mashovBeramatKovetz.KOD_SHGIHA;
            if (mashovBeramatKovetz.PerutShgihaBeramatKovetz != null) {
                String error = mashovBeramatKovetz.PerutShgihaBeramatKovetz.PERUT_SHGIHA_BERAMAT_KOVETZ;
                if (error.length() > 250) {
                    error = error.substring(0, 250);
                }
                input.Error__c = error;
            }
            return input;
        }

        if (mashov != null && mashov.PerutShgihaBeramatReshuma != null) {
            input.Feedback_Record_Level_Error__c = mashov.KOD_SHGIHA_BERAMAT_RESHUMA;
            String error = mashov.PerutShgihaBeramatReshuma.PERUT_SHGIHA_BERAMAT_RESHUMA;
            if (error.length() > 250) {
                error = error.substring(0, 250);
            }
            input.Error__c = error;
        }

        if (mashov != null && mashov.MaaneMiYazran != null) {
            input.Feedback_Record_Level_Response__c = mashov.MaaneMiYazran.MAANE_BERAMAT_RESHUMA;
        }

        return input;
    }
}