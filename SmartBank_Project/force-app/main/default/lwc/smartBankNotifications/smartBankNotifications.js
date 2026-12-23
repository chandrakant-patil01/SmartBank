import { LightningElement, api } from 'lwc';
import getMyNotifications from '@salesforce/apex/NotificationController.getMyNotifications';
import markAllRead from '@salesforce/apex/NotificationController.markAllRead';
import { reduceError } from 'c/smartBankUtils';
import { notify } from 'c/smartBankUtils';

export default class SmartBankNotifications extends LightningElement {
    items = [];
    _error;
    get error() {
        return this._error;
    }
    set error(value) {
        this._error = value;
        if (value) {
            notify(this, 'Something went wrong', value, 'error');
        }
    }

    connectedCallback() {
        this.load();
    }

    @api
    refresh() {
        return this.load();
    }

    get unread() { return this.items.filter((i) => !i.isRead).length; }
    get noUnread() { return this.unread === 0; }
    get cardTitle() { return this.unread > 0 ? 'Notifications \uD83D\uDD34' : 'Notifications'; }

    announce() {
        this.dispatchEvent(new CustomEvent('unreadchange', { detail: { count: this.unread }, bubbles: true, composed: true }));
    }
    get rows() { return this.items.map((i) => ({ ...i, css: i.isRead ? 'sb-note' : 'sb-note sb-note-unread' })); }

    async load() {
        try {
            this.items = await getMyNotifications();
            this.announce();
        } catch (e) {
            this.error = reduceError(e);
        }
    }

    async handleMarkAll() {
        try {
            await markAllRead();
            await this.load();
            notify(this, 'Done', 'All notifications marked as read.', 'success');
        } catch (e) {
            this.error = reduceError(e);
        }
    }
}
