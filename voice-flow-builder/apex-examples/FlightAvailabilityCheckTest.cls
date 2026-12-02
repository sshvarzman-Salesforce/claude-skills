@IsTest
private class FlightAvailabilityCheckTest {
    static final String ROUTES = 'AA,24,JFK,3797,LHR,507,,0,777\nBA,1355,JFK,3797,LHR,507,,0,744\nBA,1355,JFK,3797,LHR,507,,0,388\nSQ,4435,SIN,3316,LHR,507,,0,388\nBA,1355,LHR,507,JFK,3797,,0,744\n';
    static final String AIRPORTS = '507,"London Heathrow Airport","London","United Kingdom","LHR","EGLL",51.4,-0.4\n';
    static final String AIRLINES = '24,"American Airlines","\\N","AA","AAL","AMERICAN","United States","Y"\n1355,"British Airways","\\N","BA","BAW","SPEEDBIRD","United Kingdom","Y"\n';
    class Mock implements HttpCalloutMock {
        Integer status;
        Mock(Integer s) { status = s; }
        public HttpResponse respond(HttpRequest req) {
            HttpResponse r = new HttpResponse(); r.setStatusCode(status);
            r.setBody(req.getEndpoint().endsWith('routes.dat') ? ROUTES : (req.getEndpoint().endsWith('airports.dat') ? AIRPORTS : AIRLINES));
            return r;
        }
    }
    static FlightAvailabilityCheck.Request req(String o, String d, String dt) {
        FlightAvailabilityCheck.Request r = new FlightAvailabilityCheck.Request();
        r.origin = o; r.destination = d; r.travelDate = dt; return r;
    }
    static String future() { return String.valueOf(Date.today().addDays(10)); }

    @IsTest static void suggestsAirlineOnRoute() {
        Test.setMock(HttpCalloutMock.class, new Mock(200));
        List<FlightAvailabilityCheck.Result> out = FlightAvailabilityCheck.check(new List<FlightAvailabilityCheck.Request>{ req('New York', 'London', future()) });
        System.assertEquals(true, out[0].flightFound);
        System.assert(new Set<String>{ 'AA', 'BA' }.contains(out[0].airlineCode));
        System.assert(out[0].spokenMessage.contains(out[0].airlineName));
        System.assert(out[0].airlineName == 'American Airlines' || out[0].airlineName == 'British Airways');
    }
    @IsTest static void noDirectRoute() {
        Test.setMock(HttpCalloutMock.class, new Mock(200));
        List<FlightAvailabilityCheck.Result> out = FlightAvailabilityCheck.check(new List<FlightAvailabilityCheck.Request>{ req('LHR', 'SIN', future()) });
        System.assertEquals(true, out[0].isSuccess);
        System.assertEquals(false, out[0].flightFound);
        System.assert(out[0].spokenMessage.contains('could not find a direct flight or a one stop'));
    }
    @IsTest static void suggestsOneStopWhenNoDirect() {
        Test.setMock(HttpCalloutMock.class, new Mock(200));
        List<FlightAvailabilityCheck.Result> out = FlightAvailabilityCheck.check(new List<FlightAvailabilityCheck.Request>{ req('SIN', 'JFK', future()) });
        System.assertEquals(true, out[0].isSuccess);
        System.assertEquals(true, out[0].flightFound);
        System.assertEquals(1, out[0].stops);
        System.assertEquals('LHR', out[0].viaAirport);
        System.assert(out[0].spokenMessage.contains('London Heathrow Airport'));
        System.assert(out[0].spokenMessage.contains('one stop'));
    }
    @IsTest static void legsAndAirportName() {
        Map<String, List<String>> out = FlightAvailabilityCheck.legs(ROUTES, 'JFK', true);
        System.assertEquals(new List<String>{ 'AA', 'BA' }, out.get('LHR'));
        System.assertEquals(new List<String>{ 'SQ' }, FlightAvailabilityCheck.legs(ROUTES, 'SIN', true).get('LHR'));
        System.assertEquals(null, FlightAvailabilityCheck.airportName(AIRPORTS, 'XXX'));
    }
    @IsTest static void dataSourceDownStillSpeaks() {
        Test.setMock(HttpCalloutMock.class, new Mock(503));
        List<FlightAvailabilityCheck.Result> out = FlightAvailabilityCheck.check(new List<FlightAvailabilityCheck.Request>{ req('JFK', 'LHR', future()) });
        System.assertEquals(false, out[0].isSuccess);
        System.assert(out[0].spokenMessage.contains('can still create'));
    }
    @IsTest static void badInputStillSpeaks() {
        List<FlightAvailabilityCheck.Result> out = FlightAvailabilityCheck.check(new List<FlightAvailabilityCheck.Request>{
            req('Atlantis', 'SIN', future()), req('LHR', 'Atlantis', future()), req('LHR', 'SIN', 'sometime soon'),
            req('LHR', 'SIN', String.valueOf(Date.today().addDays(-2))), req('LHR', 'LHR', future()) });
        System.assert(out[0].errorMessage.contains('Unknown origin'));
        System.assert(out[1].errorMessage.contains('Unknown destination'));
        System.assert(out[2].errorMessage.contains('travel date'));
        System.assert(out[3].errorMessage.contains('past'));
        System.assert(out[4].errorMessage.contains('same'));
        for (FlightAvailabilityCheck.Result r : out) { System.assertEquals(false, r.isSuccess); System.assert(r.spokenMessage.contains('can still create')); }
    }
    @IsTest static void parsesSpokenDates() {
        Integer y = Date.today().year() + 1;
        System.assertEquals(Date.newInstance(y, 12, 5), FlightAvailabilityCheck.parseDate('5th of December ' + y));
        System.assertEquals(Date.newInstance(y, 12, 25), FlightAvailabilityCheck.parseDate('December twenty fifth ' + y));
        System.assertEquals(Date.today().addDays(1), FlightAvailabilityCheck.parseDate('Tomorrow'));
        System.assertEquals(Date.today(), FlightAvailabilityCheck.parseDate('today'));
        System.assertEquals(Date.newInstance(y, 3, 9), FlightAvailabilityCheck.parseDate(y + '-03-09'));
        System.assertEquals(null, FlightAvailabilityCheck.parseDate('sometime soon'));
        System.assertEquals(null, FlightAvailabilityCheck.parseDate(null));
    }
}
