public class MislakaFlowController {
    public class SendToMislakaInput {
        @InvocableVariable(
            required=true
            label='Record Id'
            description='The record Id (Finance_Consult__c or Contact) to send to Mislaka.'
        )
        public String recordId;
    }

    @InvocableMethod(
        label='Send Data To Mislaka'
        description='Sends data for a record to Mislaka (Contact or Finance Consult).'
    )
    public static void sendDataToMislakaFlow(List<SendToMislakaInput> inputs) {
        for (SendToMislakaInput input : inputs) {
            MislakaController.sendDataToMislaka(input.recordId);
        }
    }
}