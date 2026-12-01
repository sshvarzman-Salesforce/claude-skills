// End-to-end test of the Callback Scheduler without clicking the screen.  Run:  sf apex run -o <alias> -f scripts/book_test.apex
// It RESETS the slots, books three callbacks into one future slot (contact phone, typed phone beats contact phone, no contact) and one with no phone (must be refused),
// then prints what the flow created.  Afterwards clean up (see SKILL.md, step 9): delete the three Contact Requests with `sf data delete record -s ContactRequest -i <Id>`
// (that also removes their routing records; Apex cannot delete queue-based PendingServiceRouting) and reset the slots again.
Integer n = CallbackSchedulerController.resetSlots();
System.debug(LoggingLevel.ERROR, 'BT slots ' + n);
List<CallbackSchedulerController.Day> days = CallbackSchedulerController.getSlots();
System.debug(LoggingLevel.ERROR, 'BT days ' + days.size() + ' first slot label ' + days[0].slots[0].timeLabel);
Id slotId = days[1].slots[0].id;   // first slot of the second business day: always in the future
Contact c = [SELECT Id, Name, Phone FROM Contact WHERE Phone != null LIMIT 1];
CallbackSchedulerController.BookResult r1 = CallbackSchedulerController.book(slotId, c.Id, '');
System.debug(LoggingLevel.ERROR, 'BT contact phone   ok=' + r1.ok + ' ' + r1.message + ' cr=' + r1.requestId);
CallbackSchedulerController.BookResult r2 = CallbackSchedulerController.book(slotId, c.Id, '(555) 010-2030');
System.debug(LoggingLevel.ERROR, 'BT typed beats contact ok=' + r2.ok + ' ' + r2.message + ' cr=' + r2.requestId);
CallbackSchedulerController.BookResult r3 = CallbackSchedulerController.book(slotId, null, '');
System.debug(LoggingLevel.ERROR, 'BT no phone (must be refused) ok=' + r3.ok + ' ' + r3.message);
CallbackSchedulerController.BookResult r4 = CallbackSchedulerController.book(slotId, null, '3445550177');
System.debug(LoggingLevel.ERROR, 'BT no contact      ok=' + r4.ok + ' ' + r4.message + ' cr=' + r4.requestId);
Callback_Slot__c s = [SELECT Name, Capacity__c, Booked__c, Remaining__c FROM Callback_Slot__c WHERE Id = :slotId];
System.debug(LoggingLevel.ERROR, 'BT slot ' + s.Name + ' booked=' + s.Booked__c + ' remaining=' + s.Remaining__c + '   (expect booked=3 remaining=2)');
for (ContactRequest cr : [SELECT Id, PreferredPhone, Callback_Type__c, WhoId, IsCallback, IsPreviewCallback FROM ContactRequest WHERE Id IN :new List<String>{ r1.requestId, r2.requestId, r4.requestId }]) {
    System.debug(LoggingLevel.ERROR, 'BT CR ' + cr.Id + ' phone=' + cr.PreferredPhone + ' type=' + cr.Callback_Type__c + ' who=' + cr.WhoId + ' callback=' + cr.IsCallback + ' preview=' + cr.IsPreviewCallback);
}
// the routing record must exist, scheduled for the slot start, in the Scheduled Callbacks queue:
//   SELECT WorkItemId, QueueId, ScheduledRoutingDateTime FROM PendingServiceRouting WHERE WorkItemId = '<Contact Request Id>'
