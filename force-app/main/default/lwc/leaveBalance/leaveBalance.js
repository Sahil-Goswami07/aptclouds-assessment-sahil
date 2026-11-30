
import { LightningElement, api } from 'lwc';

export default class LeaveBalance extends LightningElement {
    @api balances = [];

    get leaveBalances() {
        return ['EL', 'CL', 'SL'].map(code => {
            const item = this.balances.find(
                b => b.Leave_Type__r?.Leave_Code__c === code
            );

            return {
                id: code,
                name: item?.Leave_Type__r?.Name || code,
                accrued: item?.Accrued_Days__c || 0,
                used: item?.Used_Days__c || 0,
                pending: item?.Pending_Days__c || 0,
                available: item?.Available_Days__c || 0
            };
        });
    }
}
