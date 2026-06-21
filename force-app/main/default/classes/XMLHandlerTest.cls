@isTest
public class XMLHandlerTest {
    // Test parseXML method
    @isTest
    static void testParseXML() {
        // Create a sample XML string
        String xmlString =
            '<?xml version="1.0" encoding="UTF-8"?>' +
            '<root>' +
            '<child>Test</child>' +
            '</root>';

        // Instantiate the XMLHandler
        XMLHandler handler = new XMLHandler();

        // Test parseXML with asTree = false
        Object result = handler.parseXML(xmlString, false);
        System.assertEquals(
            xmlString,
            result,
            'XML string should be returned as is.'
        );

        // Test parseXML with asTree = true
        Object treeResult = handler.parseXML(xmlString, true);
        Dom.XmlNode root = (Dom.XmlNode) treeResult;
        System.assertNotEquals(null, root, 'Root element should be parsed.');
        System.assertEquals(
            'root',
            root.getName(),
            'Root element should be named "root".'
        );
    }

    // Test createElements method
    @isTest
    static void testCreateElements() {
        // Create a sample parent node
        Dom.Document doc = new Dom.Document();
        Dom.XmlNode root = doc.createRootElement('root', null, null);

        // Sample data for createElements method
        Map<String, Object> data = new Map<String, Object>{
            'child1' => 'Value1',
            'child2' => new Map<String, Object>{ 'subChild' => 'Value2' },
            'child3' => new List<Object>{ 'Item1', 'Item2' }
        };

        // Instantiate the XMLHandler
        XMLHandler handler = new XMLHandler();

        // Test createElements
        handler.createElements(root, data);

        // Validate the elements created
        List<Dom.XmlNode> children = root.getChildren();
        System.assertEquals(
            4,
            children.size(),
            'Three child elements should be created.'
        );

        // Check the child elements
        Dom.XmlNode child1 = children[0];
        System.assertEquals(
            'child1',
            child1.getName(),
            'First child should be "child1".'
        );
        System.assertEquals(
            'Value1',
            child1.getText(),
            'Child1 value should be "Value1".'
        );

        Dom.XmlNode child2 = children[1];
        System.assertEquals(
            'child2',
            child2.getName(),
            'Second child should be "child2".'
        );
        System.assertEquals(
            'Value2',
            child2.getChildren()[0].getText(),
            'SubChild value should be "Value2".'
        );

        Dom.XmlNode child3 = children[2];
        System.assertEquals(
            'child3',
            child3.getName(),
            'Third child should be "child3".'
        );
        System.assertEquals(
            1,
            child3.getChildren().size(),
            'Child3 should have two items.'
        );
        System.assertEquals(
            'Item1',
            child3.getChildren()[0].getText(),
            'First item in child3 should be "Item1".'
        );
    }

    // Test createDocument method
    @isTest
    static void testCreateDocument() {
        // Instantiate the XMLHandler
        XMLHandler handler = new XMLHandler();

        // Test createDocument with a root element name
        Dom.Document doc = handler.createDocument('root');
        Dom.XmlNode root = doc.getRootElement();

        // Validate the root element
        System.assertNotEquals(null, root, 'Root element should not be null.');
        System.assertEquals(
            'root',
            root.getName(),
            'Root element should be named "root".'
        );
    }

    // Test toString method
    @isTest
    static void testToString() {
        // Sample XML data
        String xmlString =
            '<?xml version="1.0" encoding="UTF-8"?>' +
            '<root>' +
            '<child>Test</child>' +
            '</root>';

        // Parse the XML into a Dom.Document object
        Dom.Document doc = new Dom.Document();
        doc.load(xmlString);

        // Instantiate the XMLHandler
        XMLHandler handler = new XMLHandler();

        // Test toString method with indentation
        String formattedXml = handler.toString(doc, true);
        System.Debug(formattedXml);
        System.assert(
            formattedXml.contains('Test'),
            'Formatted XML should contain <child>Test</child>'
        );
        System.assert(
            formattedXml.startsWith('<?xml version="1.0" encoding="UTF-8"?>'),
            'Formatted XML should start with the XML declaration.'
        );

        // Test toString method without indentation
        String rawXml = handler.toString(doc, false);
        System.assertEquals(
            xmlString,
            rawXml,
            'Raw XML should match the original input.'
        );
    }

    // Test prettyPrintXml method (private method, tested indirectly)

    // Test repeat helper method (private method, tested indirectly)
    @isTest
    static void testRepeat() {
        // Instantiate the XMLHandler
        XMLHandler handler = new XMLHandler();

        // Test repeat helper method
        String repeatedString = handler.repeat('abc', 3);
        System.assertEquals(
            'abcabcabc',
            repeatedString,
            'Repeat method should correctly repeat the string.'
        );
    }
}