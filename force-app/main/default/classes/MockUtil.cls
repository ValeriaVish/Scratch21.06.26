public class MockUtil {
    public static MockProvider getInstance(
        Map<String, Object> methodReturnValues
    ) {
        return new MockProvider(methodReturnValues);
    }

    public static Object createMock(
        Type typeToMock,
        MockProvider mockProvider
    ) {
        return Test.createStub(typeToMock, mockProvider);
    }
}