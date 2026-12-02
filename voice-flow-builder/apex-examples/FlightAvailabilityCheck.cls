public with sharing class FlightAvailabilityCheck {
    public class Request {
        @InvocableVariable(required=true label='Origin (city or IATA code)') public String origin;
        @InvocableVariable(required=true label='Destination (city or IATA code)') public String destination;
        @InvocableVariable(required=true label='Travel Date') public String travelDate;
    }
    public class Result {
        @InvocableVariable public Boolean isSuccess;
        @InvocableVariable public Boolean flightFound;
        @InvocableVariable public String airlineCode;
        @InvocableVariable public String airlineName;
        @InvocableVariable public Integer stops;
        @InvocableVariable public String viaAirport;
        @InvocableVariable public String errorMessage;
        @InvocableVariable public String spokenMessage;
    }

    // city name -> IATA airport code
    static final Map<String, String> CITY_TO_IATA = new Map<String, String>{
        'new york' => 'JFK', 'london' => 'LHR', 'singapore' => 'SIN', 'mumbai' => 'BOM', 'delhi' => 'DEL',
        'new delhi' => 'DEL', 'bangalore' => 'BLR', 'bengaluru' => 'BLR', 'dubai' => 'DXB', 'tel aviv' => 'TLV',
        'san francisco' => 'SFO', 'los angeles' => 'LAX', 'chicago' => 'ORD', 'paris' => 'CDG', 'frankfurt' => 'FRA',
        'hong kong' => 'HKG', 'tokyo' => 'NRT', 'sydney' => 'SYD', 'bangkok' => 'BKK', 'kuala lumpur' => 'KUL'
    };
    @InvocableMethod(label='Suggest Airline For Route' description='Looks up airlines that fly a route in the public OpenFlights route data (fetched over the internet) and suggests one. Not live seat availability.')
    public static List<Result> check(List<Request> requests) {
        List<Result> out = new List<Result>();
        for (Request r : requests) { out.add(suggest(r)); }
        return out;
    }

    @TestVisible static String toIata(String place) {
        if (String.isBlank(place)) { return null; }
        String p = place.trim();
        if (p.contains(',')) { p = p.substringBefore(',').trim(); }
        p = p.replaceAll('[^A-Za-z ]', '').trim();
        if (p.length() == 3 && p.isAlpha()) { return p.toUpperCase(); }
        return CITY_TO_IATA.get(p.toLowerCase());
    }

    static final Map<String, Integer> MONTHS = new Map<String, Integer>{
        'january' => 1, 'jan' => 1, 'february' => 2, 'feb' => 2, 'march' => 3, 'mar' => 3, 'april' => 4, 'apr' => 4,
        'may' => 5, 'june' => 6, 'jun' => 6, 'july' => 7, 'jul' => 7, 'august' => 8, 'aug' => 8,
        'september' => 9, 'sep' => 9, 'sept' => 9, 'october' => 10, 'oct' => 10, 'november' => 11, 'nov' => 11, 'december' => 12, 'dec' => 12
    };
    static final Map<String, Integer> WORD_NUM = new Map<String, Integer>{
        'first' => 1, 'second' => 2, 'third' => 3, 'fourth' => 4, 'fifth' => 5, 'sixth' => 6, 'seventh' => 7, 'eighth' => 8,
        'ninth' => 9, 'tenth' => 10, 'eleventh' => 11, 'twelfth' => 12, 'thirteenth' => 13, 'fourteenth' => 14,
        'fifteenth' => 15, 'sixteenth' => 16, 'seventeenth' => 17, 'eighteenth' => 18, 'nineteenth' => 19,
        'twentieth' => 20, 'thirtieth' => 30, 'one' => 1, 'two' => 2, 'three' => 3, 'four' => 4, 'five' => 5,
        'six' => 6, 'seven' => 7, 'eight' => 8, 'nine' => 9, 'ten' => 10, 'eleven' => 11, 'twelve' => 12,
        'thirteen' => 13, 'fourteen' => 14, 'fifteen' => 15, 'sixteen' => 16, 'seventeen' => 17, 'eighteen' => 18,
        'nineteen' => 19, 'twenty' => 20, 'thirty' => 30
    };

    // Accepts ISO dates, the org locale format, "tomorrow", and spoken forms such as "December fifth" or "5th of December 2026".
    @TestVisible static Date parseDate(String s) {
        if (String.isBlank(s)) { return null; }
        String t = s.trim().toLowerCase().replace(',', ' ');
        if (t == 'today') { return Date.today(); }
        if (t == 'tomorrow') { return Date.today().addDays(1); }
        try { return Date.valueOf(t); } catch (Exception e) {}
        try { return Date.parse(t); } catch (Exception e) {}
        Integer month, day, year;
        for (String tok : t.split('[\\s\\-]+')) {
            String w = tok.replaceAll('(?<=\\d)(st|nd|rd|th)$', '');
            if (MONTHS.containsKey(w)) { month = MONTHS.get(w); }
            else if (w.isNumeric() && w.length() == 4) { year = Integer.valueOf(w); }
            else if (w.isNumeric() && w.length() <= 2) { day = Integer.valueOf(w); }
            else if (WORD_NUM.containsKey(w)) { day = (day != null && day >= 20 && day <= 30 && WORD_NUM.get(w) < 10) ? day + WORD_NUM.get(w) : WORD_NUM.get(w); }
        }
        if (month == null || day == null || day < 1 || day > 31) { return null; }
        try {
            if (year != null) { return Date.newInstance(year, month, day); }
            Date d = Date.newInstance(Date.today().year(), month, day);
            return d < Date.today() ? Date.newInstance(Date.today().year() + 1, month, day) : d;
        } catch (Exception e) { return null; }
    }

    static Result fail(Result res, String msg) {
        res.isSuccess = false; res.flightFound = false; res.errorMessage = msg;
        res.spokenMessage = 'I was not able to look up airlines for that route just now, but I can still create your booking request.';
        return res;
    }

    static final String DATA_URL = 'callout:OpenFlights_Data/repos/jpatokal/openflights/contents/data/';

    static String fetch(String file) {
        HttpRequest req = new HttpRequest();
        req.setMethod('GET');
        req.setTimeout(30000);
        req.setEndpoint(DATA_URL + file);
        req.setHeader('Accept', 'application/vnd.github.raw+json');
        req.setHeader('User-Agent', 'salesforce-voice-flow');
        HttpResponse resp = new Http().send(req);
        if (resp.getStatusCode() != 200) { throw new CalloutException('HTTP ' + resp.getStatusCode() + ' fetching ' + file); }
        return resp.getBody();
    }

    static String lineAt(String body, Integer pos) {
        Integer start = body.lastIndexOf('\n', pos) + 1;
        Integer stop = body.indexOf('\n', pos);
        return (stop < 0 ? body.substring(start) : body.substring(start, stop)).trim();
    }

    // route lines look like: AA,24,JFK,3797,LHR,507,,0,777 -> airline IATA code is field 1, source field 3, destination field 5; field 7 = 'Y' marks a codeshare, which we skip.
    // Plain string scanning: regex over the 2MB file hits "Regex too complicated".
    @TestVisible static List<String> carriersOnRoute(String routesBody, String o, String d) {
        List<String> codes = new List<String>();
        String needle = ',' + o + ',';
        Integer pos = routesBody.indexOf(needle);
        while (pos >= 0) {
            List<String> f = lineAt(routesBody, pos).split(',');
            Boolean codeshare = f.size() > 6 && f[6] == 'Y';
            if (f.size() > 4 && f[2] == o && f[4] == d && !codeshare && !codes.contains(f[0])) { codes.add(f[0]); }
            pos = routesBody.indexOf(needle, pos + needle.length());
        }
        codes.sort();
        return codes;
    }

    // airline lines look like: 24,"American Airlines","\\N","AA","AAL","AMERICAN","United States","Y"
    @TestVisible static String airlineName(String airlinesBody, String code) {
        String needle = ',"' + code + '","';
        Integer pos = airlinesBody.indexOf(needle);
        while (pos >= 0) {
            String line = lineAt(airlinesBody, pos);
            if (line.endsWith(',"Y"')) {
                Integer q1 = line.indexOf('"');
                Integer q2 = line.indexOf('"', q1 + 1);
                if (q1 >= 0 && q2 > q1) { return line.substring(q1 + 1, q2); }
            }
            pos = airlinesBody.indexOf(needle, pos + needle.length());
        }
        return null;
    }

    // other end of every non-codeshare route touching an airport -> carriers on that leg.
    // fromSource=true: routes leaving `code` (key = destination); false: routes arriving at `code` (key = source).
    @TestVisible static Map<String, List<String>> legs(String routesBody, String code, Boolean fromSource) {
        Map<String, List<String>> out = new Map<String, List<String>>();
        String needle = ',' + code + ',';
        Integer pos = routesBody.indexOf(needle);
        while (pos >= 0) {
            List<String> f = lineAt(routesBody, pos).split(',');
            Boolean codeshare = f.size() > 6 && f[6] == 'Y';
            if (f.size() > 4 && !codeshare && f[fromSource ? 2 : 4] == code) {
                String other = f[fromSource ? 4 : 2];
                if (!out.containsKey(other)) { out.put(other, new List<String>()); }
                if (!out.get(other).contains(f[0])) { out.get(other).add(f[0]); }
            }
            pos = routesBody.indexOf(needle, pos + needle.length());
        }
        return out;
    }

    // airport lines look like: 507,"London Heathrow Airport","London","United Kingdom","LHR","EGLL",...
    @TestVisible static String airportName(String airportsBody, String code) {
        String needle = ',"' + code + '",';
        Integer pos = airportsBody.indexOf(needle);
        if (pos < 0) { return null; }
        String line = lineAt(airportsBody, pos);
        Integer q1 = line.indexOf('"');
        Integer q2 = line.indexOf('"', q1 + 1);
        return (q1 >= 0 && q2 > q1) ? line.substring(q1 + 1, q2) : null;
    }

    static Result suggest(Request r) {
        Result res = new Result();
        String o = toIata(r.origin), d = toIata(r.destination);
        Date dt = parseDate(r.travelDate);
        if (o == null) { return fail(res, 'Unknown origin: ' + r.origin); }
        if (d == null) { return fail(res, 'Unknown destination: ' + r.destination); }
        if (dt == null) { return fail(res, 'Could not read the travel date: ' + r.travelDate); }
        if (dt < Date.today()) { return fail(res, 'Travel date is in the past'); }
        if (o == d) { return fail(res, 'Origin and destination are the same'); }

        List<String> codes;
        String airlinesBody;
        Map<String, List<String>> outLegs, inLegs;
        List<String> vias = new List<String>();
        try {
            String routesBody = fetch('routes.dat');
            codes = carriersOnRoute(routesBody, o, d);
            if (codes.isEmpty()) {
                outLegs = legs(routesBody, o, true);
                inLegs = legs(routesBody, d, false);
                for (String hub : outLegs.keySet()) {
                    if (hub != o && hub != d && inLegs.containsKey(hub)) { vias.add(hub); }
                }
                vias.sort();
            }
            if (!codes.isEmpty() || !vias.isEmpty()) { airlinesBody = fetch('airlines.dat'); }
        } catch (Exception e) {
            return fail(res, 'Route data unavailable: ' + e.getMessage());
        }
        res.isSuccess = true;
        if (codes.isEmpty()) {
            if (vias.isEmpty()) {
                res.flightFound = false;
                res.stops = 0;
                res.spokenMessage = 'I could not find a direct flight or a one stop connection on that route, but I can still create your booking request.';
                return res;
            }
            // one stop: deterministic pick of the connecting airport and a carrier for each leg
            String key = o + d + String.valueOf(dt);
            String via = vias[Math.mod(Math.abs(key.hashCode()), vias.size())];
            List<String> first = outLegs.get(via), second = inLegs.get(via);
            first.sort(); second.sort();
            String c1 = first[Math.mod(Math.abs((key + '1').hashCode()), first.size())];
            String c2 = second[Math.mod(Math.abs((key + '2').hashCode()), second.size())];
            String n1 = airlineName(airlinesBody, c1), n2 = airlineName(airlinesBody, c2);
            String viaName = via;
            try { String an = airportName(fetch('airports.dat'), via); if (an != null) { viaName = an; } } catch (Exception e) {}
            res.flightFound = true;
            res.stops = 1;
            res.viaAirport = via;
            res.airlineCode = c1;
            res.airlineName = n1 != null ? n1 : c1;
            String second2 = n2 != null ? n2 : c2;
            res.spokenMessage = 'I could not find a direct flight, but there is a one stop option through ' + viaName + '. '
                + res.airlineName + ' flies the first leg and ' + second2 + ' flies the second. This is a suggestion based on route data, not a confirmed seat.';
            return res;
        }
        // deterministic pick so the same route and date always gets the same suggestion
        String code = codes[Math.mod(Math.abs((o + d + String.valueOf(dt)).hashCode()), codes.size())];
        String name = airlineName(airlinesBody, code);
        res.flightFound = true;
        res.stops = 0;
        res.airlineCode = code;
        res.airlineName = name != null ? name : code;
        res.spokenMessage = res.airlineName + ' operates a direct flight on that route. This is a suggestion based on route data, not a confirmed seat.';
        return res;
    }
}
