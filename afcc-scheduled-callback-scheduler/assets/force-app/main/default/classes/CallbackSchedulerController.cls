/**
 * Callback Scheduler (Service - Console tab).  POC: the slots are Callback_Slot__c rows, one per 30 minutes, 9:00 AM - 5:00 PM US Eastern, the next 7 business days (no Saturday, Sunday),
 * 5 callbacks per slot.  In production admins would maintain the rows.
 *   getSlots()  the days and slots for the screen (remaining count per slot; a slot with 0 left or already started is shown grayed out)
 *   resetSlots() deletes all slots and creates a fresh set (all 5 callbacks free again)
 *   book(...)   starts the autolaunched flow Schedule_Callback, which creates the Contact Request (Callback Type = Scheduled Callback), routes it to the Scheduled Callbacks queue
 *               at the slot's start time (Route Work, Schedule work item routing) and takes 1 off the slot.
 */
public with sharing class CallbackSchedulerController {

    public static final String TZ = 'America/New_York';
    private static final Integer FIRST_HOUR = 9;
    private static final Integer LAST_HOUR = 17;      // last slot starts 4:30 PM
    private static final Integer BUSINESS_DAYS = 7;
    private static final Integer CAPACITY = 5;

    public class Slot {
        @AuraEnabled public Id id;
        @AuraEnabled public String startIso;
        @AuraEnabled public String timeLabel;
        @AuraEnabled public Integer remaining;
        @AuraEnabled public Integer capacity;
        @AuraEnabled public Boolean isPast;
    }

    public class Day {
        @AuraEnabled public String dateKey;
        @AuraEnabled public String weekday;
        @AuraEnabled public String monthDay;
        @AuraEnabled public String longLabel;
        @AuraEnabled public Integer remaining;
        @AuraEnabled public List<Slot> slots = new List<Slot>();
    }

    public class BookResult {
        @AuraEnabled public Boolean ok;
        @AuraEnabled public String message;
        @AuraEnabled public String requestId;
    }

    @AuraEnabled
    public static List<Day> getSlots() {
        List<Day> days = new List<Day>();
        Map<String, Day> byKey = new Map<String, Day>();
        Datetime now = Datetime.now();
        for (Callback_Slot__c s : [SELECT Id, Name, Start_Time__c, Capacity__c, Booked__c, Remaining__c FROM Callback_Slot__c ORDER BY Start_Time__c LIMIT 500]) {
            String key = s.Start_Time__c.format('yyyy-MM-dd', TZ);
            Day d = byKey.get(key);
            if (d == null) {
                d = new Day();
                d.dateKey = key;
                d.weekday = s.Start_Time__c.format('EEE', TZ);
                d.monthDay = s.Start_Time__c.format('MMM d', TZ);
                d.longLabel = s.Start_Time__c.format('EEEE, MMMM d', TZ);
                d.remaining = 0;
                byKey.put(key, d);
                days.add(d);
            }
            Slot sl = new Slot();
            sl.id = s.Id;
            sl.startIso = s.Start_Time__c.formatGmt('yyyy-MM-dd\'T\'HH:mm:ss\'Z\'');
            sl.timeLabel = s.Start_Time__c.format('h:mm a', TZ) + ' - ' + s.Start_Time__c.addMinutes(30).format('h:mm a', TZ);
            sl.capacity = Integer.valueOf(s.Capacity__c);
            sl.remaining = Integer.valueOf(s.Remaining__c);
            sl.isPast = s.Start_Time__c <= now;
            if (!sl.isPast) d.remaining += sl.remaining;
            d.slots.add(sl);
        }
        return days;
    }

    /** The phone the callback would use for a chosen contact (shown on the screen before booking). */
    @AuraEnabled
    public static Map<String, String> contactInfo(Id contactId) {
        Map<String, String> out = new Map<String, String>();
        for (Contact c : [SELECT Name, Phone, MobilePhone FROM Contact WHERE Id = :contactId LIMIT 1]) {
            out.put('name', c.Name);
            out.put('phone', String.isNotBlank(c.Phone) ? c.Phone : c.MobilePhone);
        }
        return out;
    }

    /** "Wed Dec 2, 1:00 PM - 1:30 PM ET" */
    @TestVisible
    private static String slotName(Datetime start) {
        return start.format('EEE MMM d, h:mm a', TZ) + ' - ' + start.addMinutes(30).format('h:mm a', TZ) + ' ET';
    }

    @AuraEnabled
    public static Integer resetSlots() {
        delete [SELECT Id FROM Callback_Slot__c LIMIT 10000];
        List<Callback_Slot__c> rows = new List<Callback_Slot__c>();
        System.TimeZone etZone = System.TimeZone.getTimeZone(TZ);
        Date d = Date.valueOf(Datetime.now().format('yyyy-MM-dd', TZ));
        Integer made = 0;
        while (made < BUSINESS_DAYS) {
            Integer dow = Math.mod(Date.newInstance(1900, 1, 7).daysBetween(d), 7);   // 0 = Sunday ... 6 = Saturday
            if (dow != 0 && dow != 6) {
                for (Integer h = FIRST_HOUR; h < LAST_HOUR; h++) {
                    for (Integer m : new List<Integer>{ 0, 30 }) {
                        Datetime guess = Datetime.newInstanceGmt(d, Time.newInstance(h, m, 0, 0));
                        Datetime start = guess.addSeconds(-etZone.getOffset(guess) / 1000);
                        rows.add(new Callback_Slot__c(Name = slotName(start), Start_Time__c = start, Capacity__c = CAPACITY, Booked__c = 0));
                    }
                }
                made++;
            }
            d = d.addDays(1);
        }
        insert rows;
        return rows.size();
    }

    @AuraEnabled
    public static BookResult book(Id slotId, Id contactId, String phone) {
        BookResult r = new BookResult();
        try {
            Map<String, Object> inputs = new Map<String, Object>{ 'slotId' => String.valueOf(slotId), 'phoneInput' => phone == null ? '' : phone.trim() };
            if (contactId != null) inputs.put('contactId', String.valueOf(contactId));
            Flow.Interview f = Flow.Interview.createInterview('Schedule_Callback', inputs);
            f.start();
            r.ok = (Boolean) f.getVariableValue('ok') == true;
            r.message = (String) f.getVariableValue('message');
            r.requestId = (String) f.getVariableValue('contactRequestId');
        } catch (Exception e) {
            r.ok = false;
            r.message = 'The callback could not be scheduled: ' + e.getMessage();
        }
        return r;
    }
}
