import { LightningElement, wire } from 'lwc';
import getMyNotifications from '@salesforce/apex/NotificationController.getMyNotifications';
import basePath from '@salesforce/community/basePath';
import getMyProfile from '@salesforce/apex/ProfileController.getMyProfile';

export default class SmartBankPortal extends LightningElement {
    menuOpen = false;
    profile;
    unreadCount = 0;
    pollHandle;

    connectedCallback() {
        this.loadUnread();
        // Keep the Alerts count fresh while the portal stays open.
        this.pollHandle = setInterval(() => this.loadUnread(), 60000);
    }

    disconnectedCallback() {
        if (this.pollHandle) {
            clearInterval(this.pollHandle);
        }
    }

    async loadUnread() {
        try {
            const items = await getMyNotifications();
            this.unreadCount = items.filter((i) => !i.isRead).length;
        } catch (e) {
            // The count is a convenience; the Alerts tab reports real errors.
        }
    }

    handleUnreadChange(event) {
        this.unreadCount = event.detail.count;
    }

    get alertsLabel() { return this.unreadCount > 0 ? 'Alerts \uD83D\uDD34' : 'Alerts'; }

    handleToast(event) {
        const t = this.template.querySelector('c-smart-bank-toast');
        if (t) {
            event.preventDefault();
            event.stopPropagation();
            const d = event.detail;
            t.show(d.title, d.message, d.variant);
        }
    }

    @wire(getMyProfile)
    wiredProfile({ data }) {
        if (data) {
            this.profile = data;
        }
    }

    get initials() { return this.profile ? this.profile.initials : '?'; }
    get displayName() { return this.profile ? this.profile.name : 'My profile'; }
    get displayEmail() { return this.profile ? this.profile.email : ''; }
    get displayUsername() { return this.profile ? this.profile.username : ''; }

    toggleMenu() { this.menuOpen = !this.menuOpen; }
    closeMenu() { this.menuOpen = false; }

    handleLogout() {
        window.location.assign((basePath || '') + '/secur/logout.jsp');
    }

    handleKeydown(event) {
        if (event.key === 'Escape') {
            this.menuOpen = false;
        }
    }

    handleTransferComplete() {
        const dashboard = this.template.querySelector('c-smart-bank-dashboard');
        if (dashboard) {
            dashboard.refresh();
        }
        const notes = this.template.querySelector('c-smart-bank-notifications');
        if (notes) {
            notes.refresh();
        } else {
            this.loadUnread();
        }
    }
}
