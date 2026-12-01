@IsTest(SeeAllData=true)
private class AgentCapacityActionTest {

    private static AgentCapacityAction.Output run(String name, Id userId) {
        AgentCapacityAction.Input i = new AgentCapacityAction.Input();
        i.agentName = name;
        i.agentUserId = userId;
        return AgentCapacityAction.getCapacity(new List<AgentCapacityAction.Input>{ i })[0];
    }

    @IsTest
    static void emptyInputIsReportedNotThrown() {
        AgentCapacityAction.Output o = run(null, null);
        System.assertEquals(false, o.found);
        System.assert(o.message.contains('agent name'));
    }

    @IsTest
    static void unknownNameIsReported() {
        AgentCapacityAction.Output o = run('ZZ Nobody Has This Name', null);
        System.assertEquals(false, o.found);
        System.assert(o.message.contains('No active agent'));
    }

    @IsTest
    static void aConfiguredAgentGetsAPercentage() {
        List<PresenceUserConfigUser> cu = [SELECT UserId FROM PresenceUserConfigUser WHERE User.IsActive = true LIMIT 1];
        if (cu.isEmpty()) return;
        AgentCapacityAction.Output o = run(null, cu[0].UserId);
        System.assertEquals(true, o.found, o.message);
        System.assert(o.capacityTotal > 0);
        System.assert(o.percentUsed >= 0);
        System.assertEquals(Math.max(0, 100 - o.percentUsed), o.percentAvailable);
        AgentCapacityAction.Output byName = run(o.name, null);
        System.assertEquals(o.userId, byName.userId);
    }

    @IsTest
    static void nullListGivesNoOutputs() {
        System.assertEquals(0, AgentCapacityAction.getCapacity(null).size());
    }
}
