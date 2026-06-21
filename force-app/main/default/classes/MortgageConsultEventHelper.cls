public with sharing class MortgageConsultEventHelper implements IMortgageConsultEventHelper {
    public void handleEvents(
        List<Mortgage_Consult__c> mortgageConsults,
        IDML dml
    ) {
        List<Event> designEvents = new List<Event>();
        List<Event> signingEvents = new List<Event>();

        for (Mortgage_Consult__c mortgageConsult : mortgageConsults) {
            this.createEvents(mortgageConsult, designEvents, signingEvents);
        }

        if (designEvents.size() > 0) {
            this.processEvents(
                new Map<String, Object>{
                    'events' => designEvents,
                    'userField' => 'Design_User__c',
                    'dml' => dml,
                    'mortgageConsults' => mortgageConsults
                }
            );
        }

        if (signingEvents.size() > 0) {
            this.processEvents(
                new Map<String, Object>{
                    'events' => signingEvents,
                    'userField' => 'Sign_Contract_User__c',
                    'dml' => dml,
                    'mortgageConsults' => mortgageConsults
                }
            );
        }
    }

    private void createEvents(
        Mortgage_Consult__c mortgageConsult,
        List<Event> designEvents,
        List<Event> signingEvents
    ) {
        if (this.shouldCreateDesignEvent(mortgageConsult)) {
            designEvents.add(
                this.createEvent(
                    mortgageConsult,
                    'פגישת תמהיל',
                    mortgageConsult.Meeting_Time__c
                )
            );
        }
        if (this.shouldCreateSigningEvent(mortgageConsult)) {
            signingEvents.add(
                this.createEvent(
                    mortgageConsult,
                    'פגישת חתימות',
                    mortgageConsult.Signning_Time__c
                )
            );
        }
    }

    private boolean shouldCreateDesignEvent(
        Mortgage_Consult__c mortgageConsult
    ) {
        return mortgageConsult.Status__c == 'Design' &&
            mortgageConsult.Meeting_Time__c != null &&
            mortgageConsult.Design_User__c != null;
    }

    private boolean shouldCreateSigningEvent(
        Mortgage_Consult__c mortgageConsult
    ) {
        return mortgageConsult.Status__c == 'First Signature' &&
            mortgageConsult.Signning_Time__c != null &&
            mortgageConsult.Sign_Contract_User__c != null;
    }

    private Event createEvent(
        Mortgage_Consult__c mortgageConsult,
        String subject,
        DateTime startTime
    ) {
        Event event = new Event();
        event.Subject = subject;
        event.OwnerId = mortgageConsult.OwnerId;
        event.WhatId = mortgageConsult.Id;
        event.WhoId = mortgageConsult.Insured_Person__c;
        event.StartDateTime = startTime;
        event.EndDateTime = startTime.addHours(1);
        return event;
    }

    private void processEvents(Map<String, Object> params) {
        List<Event> events = (List<Event>) params.get('events');
        String userField = (String) params.get('userField');
        IDML dml = (IDML) params.get('dml');
        List<Mortgage_Consult__c> mortgageConsults = (List<Mortgage_Consult__c>) params.get(
            'mortgageConsults'
        );

        List<Database.SaveResult> saveResults = dml.doInsert(events);

        List<EventRelation> eventRelations = new List<EventRelation>();
        for (Integer i = 0; i < saveResults.size(); i++) {
            Event event = events[i];
            String userId = (String) ((new Map<String, Mortgage_Consult__c>(
                        mortgageConsults
                    ))
                    .get(event.WhatId))
                .get(userField);

            if (userId != event.OwnerId) {
                EventRelation er = new EventRelation(
                    EventId = event.Id,
                    RelationId = userId
                );
                eventRelations.add(er);
            }
        }
        dml.doInsert(eventRelations);
    }
}