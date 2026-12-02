public with sharing class ScootCancellationRequest {
    public class Request {
        @InvocableVariable(required=true label='Booking Reference') public String bookingReference;
        @InvocableVariable(label='Flight Name') public String flightName;
        @InvocableVariable(label='Origin') public String source;
        @InvocableVariable(label='Destination') public String destination;
        @InvocableVariable(label='Flying Date') public String flyingDate;
    }
    public class Result {
        @InvocableVariable public String caseNumber;
        @InvocableVariable public Boolean isSuccess;
        @InvocableVariable public String errorMessage;
    }

    @InvocableMethod(label='Log Scoot Cancellation Request' description='Creates a Case for a caller who asked to cancel a flight booking and returns the case number.')
    public static List<Result> logRequest(List<Request> requests) {
        List<Case> cases = new List<Case>();
        for (Request r : requests) {
            cases.add(new Case(
                Subject = 'Cancellation request - booking ' + r.bookingReference,
                Description = 'Caller asked to cancel via the Scoot voice flow.\nBooking reference: ' + r.bookingReference +
                    '\nFlight: ' + r.flightName + '\nRoute: ' + r.source + ' to ' + r.destination + '\nFlying date: ' + r.flyingDate,
                Origin = 'Phone', Priority = 'Medium'));
        }
        Database.SaveResult[] saved = Database.insert(cases, false);
        Set<Id> ids = new Set<Id>();
        for (Database.SaveResult s : saved) { if (s.isSuccess()) ids.add(s.getId()); }
        Map<Id, Case> byId = new Map<Id, Case>([SELECT Id, CaseNumber FROM Case WHERE Id IN :ids]);
        List<Result> out = new List<Result>();
        for (Database.SaveResult s : saved) {
            Result res = new Result();
            res.isSuccess = s.isSuccess();
            if (s.isSuccess()) { res.caseNumber = byId.get(s.getId()).CaseNumber; }
            else { res.errorMessage = s.getErrors()[0].getMessage(); }
            out.add(res);
        }
        return out;
    }
}
