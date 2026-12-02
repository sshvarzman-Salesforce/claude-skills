public with sharing class AirlinePolicyLookup {
    public class Request {
        @InvocableVariable(required=true label='Caller Question') public String question;
    }
    public class Result {
        @InvocableVariable public Boolean isSuccess;
        @InvocableVariable public Boolean ruleFound;
        @InvocableVariable public String topic;
        @InvocableVariable public String errorMessage;
        @InvocableVariable public String spokenMessage;
        @InvocableVariable public String source;
    }

    // One rule per topic. Keywords are matched against the caller's words; the topic with the most hits wins.
    // The rule text is sample policy for the demo flow, not Thunderbird's real policy; edit it here.
    class Rule {
        String topic; List<String> keywords; String text;
        Rule(String t, List<String> k, String x) { topic = t; keywords = k; text = x; }
    }

    static final List<Rule> RULES = new List<Rule>{
        new Rule('pets',
            new List<String>{ 'pet', 'pets', 'dog', 'dogs', 'cat', 'cats', 'puppy', 'kitten', 'animal', 'animals', 'bird' },
            'Small dogs and cats are allowed in the cabin on most flights. The pet and its carrier must weigh no more than eight kilograms, the carrier must fit under the seat in front of you, and there is a pet fee. Larger pets travel in the cargo hold, and some routes do not accept pets, so please tell us when you book. Service animals travel free with documentation.'),
        new Rule('carry-on baggage',
            new List<String>{ 'carry on', 'carry-on', 'cabin bag', 'hand luggage', 'hand baggage', 'carryon', 'overhead' },
            'Each passenger may bring one carry-on bag of up to seven kilograms, plus one small personal item such as a handbag or laptop bag, which must fit under the seat in front of you.'),
        new Rule('checked baggage',
            new List<String>{ 'baggage', 'luggage', 'bags', 'bag', 'suitcase', 'checked', 'weight', 'overweight' },
            'Economy fares include one checked bag of up to twenty three kilograms. Premium fares include two. Overweight bags up to thirty two kilograms are charged an extra fee, and we cannot accept bags heavier than that.'),
        new Rule('check-in',
            new List<String>{ 'check in', 'checkin', 'check-in', 'boarding pass', 'arrive', 'airport time', 'how early', 'gate' },
            'Online check-in opens twenty four hours before departure and closes ninety minutes before. At the airport, the check-in counter closes sixty minutes before departure for domestic flights and ninety minutes before for international flights.'),
        new Rule('cancellation and refunds',
            new List<String>{ 'refund', 'refunds', 'cancel', 'cancellation', 'money back', 'cancelling' },
            'You can cancel free of charge within twenty four hours of booking if departure is more than seven days away. After that, refundable fares are refunded minus a cancellation fee, and non refundable fares are issued as a travel credit.'),
        new Rule('changing a flight',
            new List<String>{ 'change', 'changing', 'rebook', 'reschedule', 'different date', 'move my flight' },
            'You can change your flight up to three hours before departure. Changes are free on flexible fares. On other fares there is a change fee plus any difference in fare.'),
        new Rule('children and infants',
            new List<String>{ 'child', 'children', 'kid', 'kids', 'infant', 'baby', 'toddler', 'minor', 'unaccompanied' },
            'Infants under two travel on an adult lap for ten percent of the fare. Children from two to eleven need their own seat. Children aged five to eleven may travel alone with our unaccompanied minor service, which must be booked in advance and has a fee.'),
        new Rule('special assistance',
            new List<String>{ 'wheelchair', 'disability', 'disabled', 'assistance', 'mobility', 'special needs', 'medical', 'oxygen', 'accessible' },
            'We provide wheelchair assistance, boarding help and medical equipment support free of charge. Please request it at least forty eight hours before departure so we can arrange it. Portable oxygen concentrators need prior approval.'),
        new Rule('meals',
            new List<String>{ 'meal', 'meals', 'food', 'vegetarian', 'vegan', 'halal', 'kosher', 'allergy', 'allergies', 'snack' },
            'A meal is served on flights longer than two hours. Special meals such as vegetarian, vegan, halal, kosher and allergy friendly can be requested up to twenty four hours before departure at no charge.'),
        new Rule('seat selection',
            new List<String>{ 'seat', 'seats', 'seating', 'window', 'aisle', 'legroom', 'extra legroom' },
            'Seat selection is free at online check-in. You can reserve a specific seat when booking for a small fee, and extra legroom seats cost more.'),
        new Rule('prohibited items',
            new List<String>{ 'liquid', 'liquids', 'prohibited', 'banned', 'allowed to carry', 'lithium', 'battery', 'power bank', 'knife', 'lighter', 'dangerous' },
            'Liquids in the cabin must be in containers of one hundred millilitres or less, inside one clear bag. Power banks and spare lithium batteries must be in the cabin, never in checked bags. Knives, sharp tools and flammable items are not allowed in the cabin.'),
        new Rule('travel documents',
            new List<String>{ 'passport', 'visa', 'id', 'identification', 'document', 'documents' },
            'International travellers need a passport valid for at least six months and any visa required for the destination. Domestic travellers need a government issued photo ID.')
    };

    @InvocableMethod(label='Look Up Airline Rule' description='Finds the airline rule that matches the caller question (pets, baggage, check-in, refunds and so on) and returns it as a sentence to read back.')
    public static List<Result> lookup(List<Request> requests) {
        List<Result> out = new List<Result>();
        for (Request r : requests) { out.add(answer(r)); }
        return out;
    }

    @TestVisible static Integer ruleCount() { return RULES.size(); }

    @TestVisible static Integer score(String q, Rule rule) {
        Integer hits = 0;
        for (String k : rule.keywords) {
            if (k.contains(' ') ? q.contains(k) : (' ' + q + ' ').contains(' ' + k + ' ')) { hits++; }
        }
        return hits;
    }

    static final Set<String> STOP = new Set<String>{ 'the', 'and', 'for', 'are', 'can', 'what', 'how', 'does', 'did', 'you', 'your', 'our', 'allowed', 'allow', 'there', 'any', 'have', 'with', 'about', 'tell', 'need', 'want', 'know', 'please', 'will', 'this', 'that', 'from', 'when', 'where', 'who', 'why', 'which', 'would', 'could', 'should', 'passenger', 'passengers', 'flight', 'flights', 'airline', 'airlines', 'travel', 'travelling', 'traveling', 'ticket', 'tickets', 'customer', 'plane', 'fly', 'flying', 'much', 'many', 'bring', 'get', 'take', 'give', 'make', 'thunderbird', 'also', 'like', 'there', 'some', 'other', 'more' };

    static List<String> tokens(String text) {
        List<String> out = new List<String>();
        if (String.isBlank(text)) { return out; }
        for (String w : text.toLowerCase().replaceAll('[^a-z0-9 ]', ' ').split('\\s+')) {
            if (w.length() < 3 || STOP.contains(w)) { continue; }
            out.add(w.length() > 3 && w.endsWith('s') ? w.substring(0, w.length() - 1) : w);
        }
        return out;
    }

    // Splits article HTML into one plain-text block per paragraph (each FAQ entry is a paragraph).
    @TestVisible static List<String> blocks(String html) {
        List<String> out = new List<String>();
        if (String.isBlank(html)) { return out; }
        String t = html.replaceAll('(?i)</(p|li|h[1-6]|div)>|<br\\s*/?>', '\n').replaceAll('<[^>]+>', '').replace('&nbsp;', ' ').replace('&amp;', '&').replace('&#39;', '\'').replace('&quot;', '"');
        for (String line : t.split('\n')) {
            String b = line.replaceAll('\\s+', ' ').trim();
            if (b.length() > 0) { out.add(b); }
        }
        return out;
    }

    // Best matching block across the article bodies. Words in the block's leading question count double.
    @TestVisible static String bestBlock(List<String> bodies, String question) {
        Set<String> qt = new Set<String>(tokens(question));
        String best; Integer bestScore = 0;
        if (qt.isEmpty()) { return null; }
        for (String body : bodies) {
            for (String b : blocks(body)) {
                Integer qEnd = b.indexOf('?');
                Set<String> head = new Set<String>(tokens(qEnd > 0 ? b.substring(0, qEnd) : ''));
                Set<String> all = new Set<String>(tokens(b));
                Integer s = 0;
                for (String w : qt) { if (head.contains(w)) { s += 2; } else if (all.contains(w)) { s += 1; } }
                if (s > bestScore) { best = b; bestScore = s; }
            }
        }
        return best;
    }

    static String fromKnowledge(String question) {
        List<String> bodies = new List<String>();
        for (Knowledge__kav a : [SELECT Article_Body__c FROM Knowledge__kav WHERE PublishStatus = 'Online' AND Language = 'en_US' LIMIT 50]) {
            if (a.Article_Body__c != null) { bodies.add(a.Article_Body__c); }
        }
        return bestBlock(bodies, question);
    }

    static Result answer(Request r) {
        Result res = new Result();
        res.isSuccess = true;
        String q = r == null || String.isBlank(r.question) ? '' : r.question.toLowerCase().replaceAll('[^a-z0-9 \\-]', ' ').replaceAll('\\s+', ' ').trim();
        try {
            String k = fromKnowledge(r == null ? null : r.question);
            if (k != null) {
                res.ruleFound = true;
                res.topic = 'knowledge article';
                res.source = 'knowledge';
                res.spokenMessage = k;
                return res;
            }
        } catch (Exception e) {
            // Knowledge unavailable to the running user: fall through to the built-in rules.
        }
        Rule best; Integer bestScore = 0;
        for (Rule rule : RULES) {
            Integer s = score(q, rule);
            if (s > bestScore) { best = rule; bestScore = s; }
        }
        if (best == null) {
            res.ruleFound = false;
            res.spokenMessage = 'I do not have a rule for that. I can tell you about pets, baggage, check-in, refunds and changes, children, special assistance, meals, seats, prohibited items, or travel documents.';
            return res;
        }
        res.ruleFound = true;
        res.source = 'builtin';
        res.topic = best.topic;
        res.spokenMessage = 'Here is our rule on ' + best.topic + '. ' + best.text;
        return res;
    }
}
