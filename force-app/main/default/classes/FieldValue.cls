public without sharing class FieldValue {
    public Object text { get; set; }
    public Object replaceText { get; set; }

    public FieldValue(Object text, Object replaceText) {
        this.text = text;
        this.replaceText = replaceText;
    }
}