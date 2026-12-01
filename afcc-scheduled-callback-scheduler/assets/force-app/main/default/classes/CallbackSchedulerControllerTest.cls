@IsTest
private class CallbackSchedulerControllerTest {

    @IsTest
    static void resetMakesSevenBusinessDaysOfThirtyMinuteSlots() {
        Integer made = CallbackSchedulerController.resetSlots();
        System.assertEquals(7 * 16, made);
        List<CallbackSchedulerController.Day> days = CallbackSchedulerController.getSlots();
        System.assertEquals(7, days.size());
        for (CallbackSchedulerController.Day d : days) {
            System.assertEquals(16, d.slots.size());
            System.assert(d.weekday != 'Sat' && d.weekday != 'Sun', 'no weekends: ' + d.weekday);
            System.assertEquals('9:00 AM - 9:30 AM', d.slots[0].timeLabel);
            System.assertEquals('4:30 PM - 5:00 PM', d.slots[15].timeLabel);
        }
        for (Callback_Slot__c s : [SELECT Capacity__c, Booked__c, Remaining__c FROM Callback_Slot__c]) {
            System.assertEquals(5, s.Remaining__c);
        }
    }

    @IsTest
    static void aFullSlotShowsZeroLeft() {
        CallbackSchedulerController.resetSlots();
        Callback_Slot__c s = [SELECT Id FROM Callback_Slot__c ORDER BY Start_Time__c DESC LIMIT 1];
        s.Booked__c = 5;
        update s;
        Boolean seen = false;
        for (CallbackSchedulerController.Day d : CallbackSchedulerController.getSlots()) {
            for (CallbackSchedulerController.Slot sl : d.slots) {
                if (sl.id == s.Id) { System.assertEquals(0, sl.remaining); seen = true; }
            }
        }
        System.assert(seen);
    }

    @IsTest
    static void contactInfoReturnsThePhone() {
        Contact c = new Contact(LastName = 'ZZ Slot Test', Phone = '(344) 555-0100');
        insert c;
        System.assertEquals('(344) 555-0100', CallbackSchedulerController.contactInfo(c.Id).get('phone'));
    }
}
