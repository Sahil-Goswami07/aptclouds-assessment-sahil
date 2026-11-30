
import { LightningElement, wire } from 'lwc';
import {
    MessageContext, subscribe, unsubscribe, APPLICATION_SCOPE
} from 'lightning/messageService';

import LEAVE_CHANNEL from '@salesforce/messageChannel/LeaveRefresh__c';
import getAvailability from '@salesforce/apex/TeamAvailabilityController.getAvailability';

export default class TeamAvailability extends LightningElement {
    subscription;
    team;
    error;
    isLoading = true;

    @wire(MessageContext)
    messageContext;

    connectedCallback() {
        this.loadTeam();
    }

    renderedCallback() {
        if (this.messageContext && !this.subscription) {
            this.subscription = subscribe(
                this.messageContext,
                LEAVE_CHANNEL,
                data => this.handleMessage(data),
                { scope: APPLICATION_SCOPE }
            );
        }
    }

    async loadTeam() {
        this.isLoading = true;
        this.error = undefined;

        try {
            this.team = await getAvailability();
        } catch (error) {
            this.team = undefined;
            this.error = error.body?.message || 'Unable to load team data.';
        } finally {
            this.isLoading = false;
        }
    }

    get employeeRows() {
        return (this.team?.employees || []).map(emp => ({
            ...emp,
            statusClass: emp.leaveStatus === 'On Leave'
                ? 'status leave'
                : 'status available'
        }));
    }

    handleMessage(data) {
        if (data.action === 'refresh') {
            this.loadTeam();
        }
    }

    disconnectedCallback() {
        if (this.subscription) {
            unsubscribe(this.subscription);
            this.subscription = null;
        }
    }
}
