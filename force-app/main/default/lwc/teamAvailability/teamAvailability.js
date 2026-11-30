
import { LightningElement, wire } from 'lwc';
import {
    MessageContext,
    subscribe,
    unsubscribe,
    APPLICATION_SCOPE
} from 'lightning/messageService';

import LEAVE_CHANNEL from '@salesforce/messageChannel/LeaveRefresh__c';

export default class TeamAvailability extends LightningElement {
    subscription;
    message = 'Waiting for dashboard refresh...';

    @wire(MessageContext)
    messageContext;

    renderedCallback() {
        if (!this.subscription && this.messageContext) {
            this.subscription = subscribe(
                this.messageContext,
                LEAVE_CHANNEL,
                (data) => this.handleMessage(data),
                { scope: APPLICATION_SCOPE }
            );

            console.log('LMS subscription created');
        }
    }

    handleMessage(data) {
        console.log('LMS received:', JSON.stringify(data));

        if (data.action === 'refresh') {
            this.message = 'Team Availability refresh received successfully!';
        }
    }

    disconnectedCallback() {
        if (this.subscription) {
            unsubscribe(this.subscription);
            this.subscription = null;
        }
    }
}
