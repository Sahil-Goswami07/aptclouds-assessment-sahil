
import { LightningElement, wire } from 'lwc';
import getDashboardData from '@salesforce/apex/LeaveDashboardController.getDashboardData';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import {
    MessageContext,
    publish
} from 'lightning/messageService';

import LEAVE_CHANNEL from '@salesforce/messageChannel/LeaveRefresh__c';

export default class LeaveDashboard extends LightningElement {
    dashboard;
    error;
    isLoading = true;
    selectedRequestId;

    @wire(MessageContext)
messageContext;

    @wire(getDashboardData)
    wiredData({ data, error }) {
        this.isLoading = false;

        if (data) {
            this.dashboard = data;
            this.error = undefined;
        } else if (error) {
            this.error = error.body?.message || 'Unable to load dashboard.';
            this.dashboard = undefined;
        }
    }

    get employeeName() {
        return this.dashboard?.employee?.Name || '';
    }

    get hasRequests() {
        return this.dashboard?.requests?.length > 0;
    }

    get hasBalances() {
        return this.dashboard?.balances?.length > 0;
    }

    get leaveBalances() {
        const balances = this.dashboard?.balances || [];

        return ['EL', 'CL', 'SL'].map(code => {
            const item = balances.find(
                b => b.Leave_Type__r?.Leave_Code__c === code
            );

            return {
                id: code,
                name: item?.Leave_Type__r?.Name || {
                    EL: 'Earned Leave',
                    CL: 'Casual Leave',
                    SL: 'Sick Leave'
                }[code],
                accrued: item?.Accrued_Days__c || 0,
                used: item?.Used_Days__c || 0,
                pending: item?.Pending_Days__c || 0,
                available: item?.Available_Days__c || 0
            };
        });
    }

    get requestsWithStatus() {
        return (this.dashboard?.requests || []).map(request => ({
            ...request,
            statusClass: 'status status-' +
                (request.Status__c === 'Pending Approval' ? 'pending' :
                 request.Status__c === 'Approved' ? 'approved' :
                 request.Status__c === 'Rejected' ? 'rejected' : 'other')
        }));
    }
    handleRequestSelect(event) {
    this.selectedRequestId = event.detail;
}


async handleRefresh() {
    try {
        this.dashboard = await getDashboardData();

        publish(this.messageContext, LEAVE_CHANNEL, {
            action: 'refresh'
        });

        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Success',
                message: 'Dashboard and team notification refreshed!',
                variant: 'success'
            })
        );

    } catch (error) {
        this.error = error.body?.message || 'Refresh failed.';

        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Error',
                message: this.error,
                variant: 'error'
            })
        );
    }
}


}
