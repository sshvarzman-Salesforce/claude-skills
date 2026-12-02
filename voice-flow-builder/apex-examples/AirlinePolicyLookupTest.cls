@IsTest
private class AirlinePolicyLookupTest {
    static AirlinePolicyLookup.Request req(String q) {
        AirlinePolicyLookup.Request r = new AirlinePolicyLookup.Request();
        r.question = q; return r;
    }
    static AirlinePolicyLookup.Result ask(String q) {
        return AirlinePolicyLookup.lookup(new List<AirlinePolicyLookup.Request>{ req(q) })[0];
    }

    @IsTest static void petsQuestion() {
        AirlinePolicyLookup.Result r = ask('Are pets allowed on the flight?');
        System.assertEquals(true, r.ruleFound);
        System.assertEquals('pets', r.topic);
        System.assert(r.spokenMessage.contains('carrier'));
    }
    @IsTest static void matchesOtherTopics() {
        System.assertEquals('checked baggage', ask('how much luggage can I bring').topic);
        System.assertEquals('cancellation and refunds', ask('Can I get a refund if I cancel?').topic);
        System.assertEquals('check-in', ask('when does check in close').topic);
        System.assertEquals('special assistance', ask('I need a wheelchair').topic);
        System.assertEquals('prohibited items', ask('can I carry a power bank').topic);
        System.assertEquals('pets', ask('can I bring my dog').topic);
    }
    @IsTest static void unknownQuestionListsTopics() {
        AirlinePolicyLookup.Result r = ask('what is the meaning of life');
        System.assertEquals(true, r.isSuccess);
        System.assertEquals(false, r.ruleFound);
        System.assert(r.spokenMessage.contains('pets'));
    }
    @IsTest static void blankQuestionStillSpeaks() {
        System.assertEquals(false, ask('').ruleFound);
        System.assertEquals(false, ask(null).ruleFound);
        System.assertEquals(false, AirlinePolicyLookup.lookup(new List<AirlinePolicyLookup.Request>{ null })[0].ruleFound);
    }
    @IsTest static void hasAllRuleTopics() {
        System.assertEquals(12, AirlinePolicyLookup.ruleCount());
    }
    @IsTest static void picksBestKnowledgeBlock() {
        String body = '<p><b>What is the baggage allowance?</b> Economy may check one bag up to 23 kg.</p><p><b>How early should I arrive?</b> Arrive 2 hours before domestic flights.</p><p><b>Can I change my flight?</b> Yes, up to 3 hours before departure.</p>';
        System.assert(AirlinePolicyLookup.bestBlock(new List<String>{ body }, 'how many bags can I check').contains('23 kg'));
        System.assert(AirlinePolicyLookup.bestBlock(new List<String>{ body }, 'can I change my flight').contains('3 hours'));
        System.assertEquals(null, AirlinePolicyLookup.bestBlock(new List<String>{ body }, 'are pets allowed'));
        System.assertEquals(null, AirlinePolicyLookup.bestBlock(new List<String>(), 'baggage'));
    }
    @IsTest static void blocksStripHtml() {
        List<String> b = AirlinePolicyLookup.blocks('<p><b>Q?</b> A &amp; B.</p><p>Two</p>');
        System.assertEquals(2, b.size());
        System.assertEquals('Q? A & B.', b[0]);
    }
    @IsTest static void genericWordsDoNotMatchKnowledge() {
        String body = '<p><b>What is the baggage allowance?</b> Economy passengers may check one bag up to 23 kg.</p><p><b>Can I change my flight?</b> Yes, up to 3 hours before departure.</p>';
        System.assertEquals(null, AirlinePolicyLookup.bestBlock(new List<String>{ body }, 'discounts for senior passengers'));
        System.assertEquals(false, ask('discounts for senior passengers').ruleFound);
    }
}
