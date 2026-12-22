import { LightningElement, wire } from 'lwc';
import basePath from '@salesforce/community/basePath';
import getMyProfile from '@salesforce/apex/ProfileController.getMyProfile';

export default class SmartBankPortal extends LightningElement {
    menuOpen = false;
    profile;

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
        }
    }
}
