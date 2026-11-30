
import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
export default class LeaveRequests extends NavigationMixin(LightningElement) {
    @api requests = [];

    get hasRequests() {
        return this.requests.length > 0;
    }

    get requestList() {
        return this.requests.map(request => ({
            ...request,
            statusClass: 'status status-' +
                (request.Status__c === 'Pending Approval' ? 'pending' :
                 request.Status__c === 'Approved' ? 'approved' :
                 request.Status__c === 'Rejected' ? 'rejected' : 'other')
        }));
    }

    handleSelect(event) {
    const requestId = event.currentTarget.dataset.id;

    this[NavigationMixin.Navigate]({
        type: 'standard__recordPage',
        attributes: {
            recordId: requestId,
            objectApiName: 'Leave_Request__c',
            actionName: 'view'
        }
    });
}
}
