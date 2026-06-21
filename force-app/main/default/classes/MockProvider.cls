@isTest
public class MockProvider implements System.StubProvider {
    private Map<String, Object> methodReturnValues;
    private Map<String, Integer> methodInvocationCount;

    public MockProvider(Map<String, Object> methodReturnValues) {
        this.methodReturnValues = methodReturnValues;
        this.methodInvocationCount = new Map<String, Integer>();
    }

    @suppresswarnings('pmd.ExcessiveParameterList')
    public Object handleMethodCall(
        Object stubbedObject,
        String stubbedMethodName,
        Type returnType,
        List<Type> listOfParamTypes,
        List<String> listOfParamNames,
        List<Object> listOfArgs
    ) {
        if (!methodInvocationCount.containsKey(stubbedMethodName)) {
            methodInvocationCount.put(stubbedMethodName, 0);
        }

        methodInvocationCount.put(
            stubbedMethodName,
            methodInvocationCount.get(stubbedMethodName) + 1
        );

        if (methodReturnValues.containsKey(stubbedMethodName)) {
            return methodReturnValues.get(stubbedMethodName);
        }
        return null;
    }

    public Integer getInvocationCount(String stubbedMethodName) {
        if (methodInvocationCount.containsKey(stubbedMethodName)) {
            return methodInvocationCount.get(stubbedMethodName);
        }
        return 0;
    }
}