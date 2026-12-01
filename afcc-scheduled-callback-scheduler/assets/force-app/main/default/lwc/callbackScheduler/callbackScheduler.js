import { LightningElement } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import LightningConfirm from 'lightning/confirm';
import getSlots from '@salesforce/apex/CallbackSchedulerController.getSlots';
import resetSlots from '@salesforce/apex/CallbackSchedulerController.resetSlots';
import book from '@salesforce/apex/CallbackSchedulerController.book';
import contactInfo from '@salesforce/apex/CallbackSchedulerController.contactInfo';

/**
 * Callback Scheduler: a Calendly style booking screen.  Slots are Callback_Slot__c rows (30 minutes, 9-5 ET, next 7 business days, 5 callbacks each).
 * Booking runs the autolaunched flow Schedule_Callback (through Apex): Contact Request + Route Work scheduled at the slot start.
 * Phone rule (also in the flow): the number typed here wins, otherwise the contact's phone.
 */
export default class CallbackScheduler extends LightningElement {
    days = [];
    loading = true;
    busy = false;
    selectedDay;
    slot;            // the chosen slot object
    contactId;
    contact;         // { name, phone }
    phone = '';
    errorText = '';
    okText = '';

    connectedCallback() { this.load(); }

    load(keepDay) {
        this.loading = true;
        return getSlots()
            .then((d) => {
                this.days = d || [];
                const keep = keepDay && this.days.find((x) => x.dateKey === keepDay);
                const firstOpen = this.days.find((x) => x.remaining > 0);
                this.selectedDay = (keep || firstOpen || this.days[0] || {}).dateKey;
                if (this.slot) {
                    const fresh = this.allSlots.find((s) => s.id === this.slot.id);
                    this.slot = fresh && !fresh.isPast && fresh.remaining > 0 ? fresh : undefined;
                }
            })
            .catch((e) => { this.errorText = this.msg(e); })
            .finally(() => { this.loading = false; });
    }

    msg(e) { return (e && e.body && e.body.message) || (e && e.message) || 'Something went wrong.'; }

    get allSlots() { return this.days.flatMap((d) => d.slots); }
    get noSlots() { return !this.loading && this.days.length === 0; }

    get dayTabs() {
        return this.days.map((d) => ({
            dateKey: d.dateKey, weekday: d.weekday, monthDay: d.monthDay,
            leftText: d.remaining > 0 ? d.remaining + ' open' : 'Full',
            cls: 'cs-day' + (d.dateKey === this.selectedDay ? ' cs-day_on' : '') + (d.remaining === 0 ? ' cs-day_off' : '')
        }));
    }
    get currentDay() { return this.days.find((d) => d.dateKey === this.selectedDay); }
    get dayLongLabel() { return this.currentDay ? this.currentDay.longLabel + ' (Eastern Time)' : ''; }
    get slotCells() {
        const d = this.currentDay;
        if (!d) return [];
        return d.slots.map((s) => {
            const off = s.isPast || s.remaining <= 0;
            const on = this.slot && this.slot.id === s.id;
            return {
                id: s.id, timeLabel: s.timeLabel, disabled: off,
                leftText: s.isPast ? 'Passed' : s.remaining <= 0 ? 'Full' : s.remaining + ' left',
                cls: 'cs-slot' + (off ? ' cs-slot_off' : '') + (on ? ' cs-slot_on' : '') + (!off && s.remaining <= 2 ? ' cs-slot_low' : '')
            };
        });
    }

    get pickedWhen() { return this.slot && this.currentDay ? this.slot.timeLabel + ' ET' : ''; }
    get pickedDay() { return this.currentDay ? this.currentDay.longLabel : ''; }
    get pickedSub() { return this.slot ? '30 minutes, ' + this.slot.remaining + ' of ' + this.slot.capacity + ' callbacks left' : ''; }

    get phoneNote() {
        const typed = (this.phone || '').trim();
        if (typed) return 'The callback will use the number you typed: ' + typed + '.';
        if (this.contact && this.contact.phone) return 'The callback will use ' + this.contact.name + "'s phone: " + this.contact.phone + '.';
        if (this.contact) return this.contact.name + ' has no phone number. Type a callback number.';
        return 'Type a callback number, or choose a contact with a phone number. A typed number is always used first.';
    }
    get phoneNoteClass() { return 'cs-note' + (this.cannotBook && this.slot ? ' cs-note_warn' : ''); }
    get cannotBook() {
        const typed = (this.phone || '').trim();
        const hasPhone = typed || (this.contact && this.contact.phone);
        return this.busy || !this.slot || !hasPhone;
    }

    pickDay(e) { this.selectedDay = e.currentTarget.dataset.day; this.errorText = ''; }
    pickSlot(e) {
        const s = this.allSlots.find((x) => x.id === e.currentTarget.dataset.slot);
        if (s && !s.isPast && s.remaining > 0) { this.slot = s; this.errorText = ''; this.okText = ''; }
    }
    handlePhone(e) { this.phone = e.detail.value; }
    handleContact(e) {
        this.contactId = e.detail.recordId || undefined;
        this.contact = undefined;
        if (this.contactId) {
            contactInfo({ contactId: this.contactId })
                .then((c) => { this.contact = c && c.name ? c : undefined; })
                .catch(() => { this.contact = undefined; });
        }
    }

    handleBook() {
        if (this.cannotBook) return;
        this.busy = true;
        this.errorText = '';
        this.okText = '';
        const day = this.selectedDay;
        book({ slotId: this.slot.id, contactId: this.contactId || null, phone: this.phone })
            .then((r) => {
                if (r && r.ok) {
                    this.okText = r.message;
                    this.dispatchEvent(new ShowToastEvent({ title: 'Callback scheduled', message: r.message, variant: 'success' }));
                    this.slot = undefined;
                    this.contactId = undefined;
                    this.contact = undefined;
                    this.phone = '';
                } else {
                    this.errorText = (r && r.message) || 'The callback could not be scheduled.';
                }
                return this.load(day);
            })
            .catch((e) => { this.errorText = this.msg(e); })
            .finally(() => { this.busy = false; });
    }

    async handleReset() {
        const yes = await LightningConfirm.open({
            message: 'Create a fresh set of slots for the next 7 business days with 5 callbacks each? Callbacks that were already booked stay in the queue.',
            label: 'Reset all slots', variant: 'header', theme: 'warning'
        });
        if (!yes) return;
        this.busy = true;
        this.errorText = '';
        this.okText = '';
        try {
            const n = await resetSlots();
            this.slot = undefined;
            await this.load();
            this.dispatchEvent(new ShowToastEvent({ title: 'Slots reset', message: n + ' slots created, 5 callbacks each.', variant: 'success' }));
        } catch (e) {
            this.errorText = this.msg(e);
        } finally {
            this.busy = false;
        }
    }
}
