global class Response {
    @AuraEnabled
    global Boolean isSuccess { get; set; }
    @AuraEnabled
    global Object responseObj { get; set; }

    global Response(Object pResponseObj, Boolean isSuccess) {
        this.isSuccess = isSuccess;
        this.responseObj = pResponseObj;
    }

    public Response() {
    }

    public Response(Boolean status, String message) {
        this.isSuccess = status;
        this.responseObj = message;
    }

    public Response(Boolean status, Object responseObj) {
        this.isSuccess = status;
        this.responseObj = responseObj;
    }

    public Response(Object responseObj) {
        this(true, responseObj);
    }

    public Response(Exception e) {
        this(
            false,
            e instanceof System.DmlException
                ? e.getDmlMessage(0)
                : e.getMessage()
        );
    }
}