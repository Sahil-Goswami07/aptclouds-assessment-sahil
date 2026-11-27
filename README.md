# Leave Management System

## About the Project

This is a Salesforce-based Leave Management System developed as part of my Salesforce assessment. It manages employee leave requests, leave balances, approvals and leave accrual.

## Main Features

- Employee and leave management.
- Leave requests with date and overlap validation.
- Working day calculation excluding weekends and holidays.
- Manager-based leave approval using Salesforce Approval Process.
- Automatic leave balance updates.
- Chatter notifications and calendar events after approval.
- Holiday import through an external API.
- Monthly leave accrual and carry forward.
- Batch Apex and scheduled automation.

## Data Model

| Object | Purpose |
|---|---|
| Employee__c | Employee information |
| Leave_Type__c | Leave categories |
| Leave_Balance__c | Yearly leave balances |
| Leave_Request__c | Employee leave applications |
| Leave_Accrual_Log__c | Accrual history |
| Holiday__c | Holiday records |
| Error_Log__c | Integration and process errors |

## Apex Implementation

- **LeaveDaysCalculator** – Calculates working days excluding weekends and holidays.
- **LeaveRequestHandler** – Handles leave request operations.
- **LeaveOverlapValidator** – Prevents overlapping requests.
- **LeaveBalanceValidator** – Checks available leave before submission.
- **LeaveBalanceService** – Updates pending and used leave.
- **LeaveAccrualBatch** – Processes monthly leave accrual in batches.
- **LeaveAccrualScheduler** – Schedules automatic batch execution.

## API Integration

- Used Named Credentials for external API authentication and configuration.
- Imported Indian national holidays into Salesforce.
- Holiday records are used by the working day calculator.
- Integration errors are handled through Error Log records.

## Leave Accrual and Carry Forward

- Monthly Earned Leave is configurable through Custom Metadata.
- A daily scheduled batch checks eligible employees.
- Unique Accrual Keys prevent duplicate monthly credits.
- Joining date-based accrual slabs:

| Joining date | Monthly accrual |
|---|---:|
| 1–10 | 1.5 days |
| 11–20 | 1 day |
| 21–End | 0.5 day |

- Previous year leave can be carried forward, subject to the annual cap of 15 days.

## Security and Automation

- Leave Request OWD is Private.
- Employee and HR Admin permission sets.
- HR Team public group and sharing rule.
- Standard Approval Process for manager approvals.
- Chatter notification and calendar event after approval.

## Assumptions and Decisions

- Each employee is linked to a Salesforce User.
- Manager information is maintained on the Employee record.
- Saturday and Sunday are non-working days.
- Holidays are maintained in Salesforce using API integration.
- Leave balances are maintained separately for each employee, leave type and year.
- Only Pending Approval and Approved requests are considered for overlap validation.
- Leave accrual is controlled through Custom Metadata.
- Daily batch execution is used with duplicate prevention through accrual keys.
- Joining date slabs are used instead of prorated accrual.

## Development Environment

- Salesforce Developer Edition
- VS Code and Salesforce CLI
- Apex and Lightning Web Components
- Salesforce Flows and Approval Processes
- Git and GitHub

## Current Status

Core data model, API integration, leave calculation, approval process, balance management and accrual automation have been implemented and tested.

LWC Console, comprehensive test classes, final code coverage and documentation are remaining tasks.