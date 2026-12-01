/**
 * Flow action "Get Agent Capacity Used": give an agent (user) name, get back how much of that agent's Omni-Channel capacity is taken, as a percentage.
 *   Capacity total = the capacity of the agent's current presence (UserServicePresence.ConfiguredCapacity) when the agent is online,
 *                    otherwise the capacity of the agent's Presence Configuration (PresenceUserConfig.Capacity).
 *   Capacity used  = the open work the agent holds (AgentWork in Assigned or Opened status): CapacityWeight when set (status-based capacity),
 *                    otherwise CapacityPercentage of the total when set, otherwise 1 unit per item.
 * Never throws: a failure comes back as found = false with a message, so a flow can branch on it.
 */
global without sharing class AgentCapacityAction {

    global class Input {
        @InvocableVariable(label='Agent Name' description='Full name of the agent (user), exactly as in Setup, e.g. Sean Shvarzman. Optional when Agent User Id is given.' required=false)
        global String agentName;
        @InvocableVariable(label='Agent User Id' description='Optional. The 005 Id of the agent. Used first when given.' required=false)
        global Id agentUserId;
    }

    global class Output {
        @InvocableVariable(label='Found' description='True when exactly one active agent matched and a capacity was found.')
        global Boolean found;
        @InvocableVariable(label='Percent Capacity Used' description='How much of the agent capacity is taken, 0 to 100 or more when overloaded, rounded to one decimal.')
        global Decimal percentUsed;
        @InvocableVariable(label='Percent Capacity Available' description='100 minus the used percentage, never below 0.')
        global Decimal percentAvailable;
        @InvocableVariable(label='Capacity Total' description='The agent capacity in units.')
        global Decimal capacityTotal;
        @InvocableVariable(label='Capacity Used' description='Units of the capacity taken by open work.')
        global Decimal capacityUsed;
        @InvocableVariable(label='Open Work Items' description='How many work items the agent holds right now (Assigned or Opened).')
        global Integer openItems;
        @InvocableVariable(label='Is Online' description='True when the agent has a current Omni-Channel presence.')
        global Boolean isOnline;
        @InvocableVariable(label='Agent User Id' description='The Id of the agent that was found.')
        global Id userId;
        @InvocableVariable(label='Agent Name' description='The name of the agent that was found.')
        global String name;
        @InvocableVariable(label='Message' description='Empty when found, otherwise the reason nothing was found.')
        global String message;
    }

    @InvocableMethod(label='Get Agent Capacity Used' description='Returns how much of an agent Omni-Channel capacity is taken, as a percentage, from the agent name.' category='Omni-Channel')
    global static List<Output> getCapacity(List<Input> inputs) {
        List<Output> out = new List<Output>();
        for (Input i : inputs == null ? new List<Input>() : inputs) {
            try {
                out.add(one(i));
            } catch (Exception e) {
                out.add(fail('The capacity could not be read: ' + e.getMessage()));
            }
        }
        return out;
    }

    private static Output one(Input i) {
        if (i == null || (i.agentUserId == null && String.isBlank(i.agentName))) return fail('Give an agent name or an agent user Id.');
        User u;
        if (i.agentUserId != null) {
            List<User> byId = [SELECT Id, Name FROM User WHERE Id = :i.agentUserId AND IsActive = true LIMIT 1];
            if (byId.isEmpty()) return fail('No active user has that Id.');
            u = byId[0];
        } else {
            String n = i.agentName.trim();
            List<User> byName = [SELECT Id, Name FROM User WHERE Name = :n AND IsActive = true AND UserType = 'Standard' LIMIT 2];
            if (byName.isEmpty()) return fail('No active agent is named "' + n + '".');
            if (byName.size() > 1) return fail('More than one active user is named "' + n + '"; give the agent user Id.');
            u = byName[0];
        }

        Decimal total;
        Boolean online = false;
        for (UserServicePresence p : [SELECT ConfiguredCapacity FROM UserServicePresence WHERE UserId = :u.Id AND IsCurrentState = true ORDER BY CreatedDate DESC LIMIT 1]) {
            online = true;
            if (p.ConfiguredCapacity != null && p.ConfiguredCapacity > 0) total = p.ConfiguredCapacity;
        }
        if (total == null) {
            for (PresenceUserConfigUser c : [SELECT PresenceUserConfig.Capacity FROM PresenceUserConfigUser WHERE UserId = :u.Id LIMIT 1]) {
                if (c.PresenceUserConfig != null && c.PresenceUserConfig.Capacity != null) total = c.PresenceUserConfig.Capacity;
            }
        }
        if (total == null || total <= 0) {
            Output o = fail('No capacity is configured for ' + u.Name + ' (no presence configuration assigned).');
            o.userId = u.Id; o.name = u.Name; o.isOnline = online;
            return o;
        }

        Decimal used = 0;
        Integer items = 0;
        for (AgentWork w : [SELECT CapacityWeight, CapacityPercentage FROM AgentWork WHERE UserId = :u.Id AND Status IN ('Assigned', 'Opened') LIMIT 2000]) {
            items++;
            if (w.CapacityWeight != null) used += w.CapacityWeight;
            else if (w.CapacityPercentage != null) used += total * w.CapacityPercentage / 100;
            else used += 1;
        }
        Output o = new Output();
        o.found = true;
        o.userId = u.Id;
        o.name = u.Name;
        o.isOnline = online;
        o.capacityTotal = total;
        o.capacityUsed = used.setScale(2);
        o.openItems = items;
        o.percentUsed = (used * 100 / total).setScale(1);
        o.percentAvailable = Math.max(0, 100 - o.percentUsed);
        o.message = '';
        return o;
    }

    private static Output fail(String msg) {
        Output o = new Output();
        o.found = false;
        o.isOnline = false;
        o.openItems = 0;
        o.message = msg;
        return o;
    }
}
