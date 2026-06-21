trigger ActionContentDocumentLinkTrigger on ContentDocumentLink(after insert) {
    new ActionContentDocumentLinkTriggerHandler().run();
}