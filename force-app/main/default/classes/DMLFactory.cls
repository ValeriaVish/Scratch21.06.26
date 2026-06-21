public with sharing class DMLFactory {
    public IDML dml { get; private set; }

    private static DMLFactory factory;

    public DMLFactory() {
        this.dml = new DML();
    }

    public static DMLFactory getInstance() {
        if (factory == null) {
            factory = new DMLFactory();
        }

        return factory;
    }

    @TestVisible
    private DMLFactory withMocks {
        get {
            this.dml = new DMLMock();
            return this;
        }
    }
}