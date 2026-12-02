# crm_action tools

## inputMap / outputMap grammar
- inputMap values: `"resource.var"` (variable), literal strings/numbers/arrays/objects, or strings with `{resource.var}` interpolation (used inside `filterCriteria`).
- outputMap: `{"resource.target":"response.<path>"}`; arrays by index: `response.records[0].Name`. Targets must be declared resources.

## Standard tools (no extra flags)
**getRecords**
```json
{"name":"getRecords","fillerPhrase":"Still working on it.",
 "inputMap":{"objectApiName":"flight__c","fieldNames":["destination__c","Name","flying_date__c","source__c"],
   "filterCriteria":"[{\"fieldName\":\"booking_reference_number__c\",\"operator\":\"EQ\",\"value\":\"{resource.bookingReference}\"}]","recordLimit":1},
 "outputMap":{"resource.bookingFlightName":"response.records[0].Name","resource.recordId":"response.records[0].id"}}
```
`filterCriteria` is a JSON **string** (escaped) of `[{fieldName,operator,value}]`; operators seen: `EQ`. Output id key is lowercase `id`.

**createRecord**
```json
{"name":"createRecord","inputMap":{"objectApiName":"flight__c","recordData":{"source__c":"resource.origin","destination__c":"resource.destination","flying_date__c":"resource.travel_date"}},
 "outputMap":{"resource.recordId":"response.recordData.id"}}
```
**updateRecord**
```json
{"name":"updateRecord","inputMap":{"recordId":"resource.recordId","objectApiName":"flight__c","recordData":{"source__c":"resource.newOrigin"}},
 "outputMap":{"resource.bookingFlightSource":"response.recordData.source__c"}}
```
Gotchas: create returns only the Id — to speak an auto-number (booking ref) follow with getRecords by Id (Get_DB_Action_1). Date fields: spoken dates ("December fifth") are Text; a Date field needs ISO — normalise in Apex or use a Text field.

## Apex tools
```json
{"name":"FlightAvailabilityCheck","actionType":"custom","customActionType":"apex","fillerPhrase":"Still checking flights.",
 "inputMap":{"origin":"resource.origin","destination":"resource.destination","travelDate":"resource.travel_date"},
 "outputMap":{"resource.availabilityMessage":"response.spokenMessage","resource.suggestedAirline":"response.airlineName","resource.flightFound":"response.flightFound"}}
```
`name` = Apex class name. inputMap keys = `@InvocableVariable` field names of `Request`; outputMap paths = fields of `Result`. Booleans arrive in Text resources as "true"/"false".
Valid Apex actions: `GET /services/data/v69.0/actions/custom/apex`.

### Apex contract (see apex-examples/)
```apex
public with sharing class X {
  public class Request { @InvocableVariable(required=true label='..') public String a; }
  public class Result  { @InvocableVariable public Boolean isSuccess; @InvocableVariable public String spokenMessage; @InvocableVariable public String errorMessage; }
  @InvocableMethod(label='..' description='..') public static List<Result> run(List<Request> reqs) {...}
}
```
- Always return `spokenMessage` (ready to read aloud, no markup/symbols) and `isSuccess`; never throw to the caller.
- Bulk-safe lists (one Result per Request, same order).
- Voice TTS: spell out nothing fancy; keep < ~2 sentences.
- Examples: `ScootCancellationRequest` (DML: Case insert → caseNumber), `AirlinePolicyLookup` (rules → spokenMessage/topic), `FlightAvailabilityCheck` (callout to api.github.com contents API for OpenFlights routes; parseDate handles spoken forms; city→IATA map).
- Tests with `Test.setMock(HttpCalloutMock)` included.

### Callouts from the sdb10s sandbox (probed 2026-11-19; other orgs will differ, so probe yours)
Outbound proxy allowlists hosts. Reachable: api.github.com, gitlab.com, hooks.slack.com, api.aviationstack.com (403 w/o key). Blocked: raw.githubusercontent.com, test.api.amadeus.com, openflights.org, opensky-network.org (error "Unable to tunnel through proxy ... 403"). Probe a host first with a temporary RemoteSiteSetting + executeAnonymous, delete afterwards. Needs RemoteSiteSetting/Named Credential for any host used. Apex quirks: regex fails on multi-MB bodies ("Regex too complicated") → use indexOf scanning; `end` is a reserved identifier; unauthenticated GitHub = 60 req/h, requires User-Agent header, use `Accept: application/vnd.github.raw+json`.
