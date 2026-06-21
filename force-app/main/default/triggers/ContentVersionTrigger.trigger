trigger ContentVersionTrigger on ContentVersion(after insert) {
    List<Id> toFlatten = new List<Id>();
    for (ContentVersion cv : Trigger.new) {
        if (PdfFlattenQueueable.processedInTx.contains(cv.Id)) {
            continue;
        }
        if (cv.FileType == 'PDF' && cv.ReasonForChange != 'FLATTENED_PDF') {
            toFlatten.add(cv.Id);
        }
    }
    if (!toFlatten.isEmpty()) {
        System.enqueueJob(new PdfFlattenQueueable(toFlatten));
    }
}