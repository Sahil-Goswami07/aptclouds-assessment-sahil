# Leave Management System

## About the Project

This project is a Salesforce-based Leave Management System. The main purpose is to manage employee leave requests, leave balances and the approval process in one place.

I am building this project as part of my Salesforce assessment. It includes custom objects, Apex triggers, automation using Flow, approval processes and external API integration.

## Main Features

- Employees can have their own leave records and leave balances.
- Leave requests are checked for valid dates and overlapping requests.
- Working days are calculated by excluding weekends and holidays.
- Leave balance is maintained when requests are submitted, approved or rejected.
- Leave requests are sent to the employee's manager for approval.
- Approved leave requests generate a Chatter notification and a calendar event.
- Holiday information is planned to be imported through an external API.

## Data Model

The project currently uses these custom objects:

| Object | Purpose |
|---|---|
| Employee__c | Stores employee details and manager information |
| Leave_Type__c | Stores leave types such as Casual, Sick and Earned Leave |
| Leave_Balance__c | Maintains employee leave balances for each leave type and year |
| Leave_Request__c | Stores leave applications and their status |
| Holiday__c | Stores holiday dates and related information |
| Error_Log__c | Stores errors from integrations and other processes |

Leave Balance is connected to Employee and Leave Type using master-detail relationships.

## Automation and Approval

A standard Salesforce Approval Process is used to send leave requests to the employee's manager.

The approval process uses the manager information maintained in the employee record.

After approval:
- A Chatter notification is posted.
- A calendar event is created for the approved leave.

The rejection process is also configured and tested.

## Apex Implementation

The following Apex classes have been created:

- **LeaveDaysCalculator** – Calculates working days by excluding weekends and holidays.
- **LeaveRequestHandler** – Handles leave request trigger logic.
- **LeaveOverlapValidator** – Checks for overlapping pending or approved leave requests.
- **LeaveBalanceService** – Updates pending and used leave balances when request status changes.
- **LeaveBalanceValidator** – Checks whether sufficient leave balance is available.

A trigger is used to call the handler logic for leave request records.

## Security

The project includes:
- Private organization-wide default for Leave Request records.
- Employee and HR Admin permission sets.
- HR Team public group.
- Sharing rule for HR access.

The purpose is to keep employee leave information restricted while allowing HR users to access the required records.

## Custom Metadata

`Leave_Configuration__mdt` is used to store configurable business values instead of hardcoding them.

The fields include:
- Monthly Earned Leave
- Carry Forward Cap
- Team Availability Threshold

## External API Integration

The project includes a Named Credential-based approach for connecting to an external holiday API.

The initial Nager.Date API was tested, but it returned empty responses for the India holiday endpoint. I am checking an alternative API before marking the holiday import as complete.

Integration errors are intended to be stored in `Error_Log__c`.

## Current Development Status

**Completed so far:**
- Custom objects and relationships
- Validation rules
- Permission sets and sharing configuration
- Leave day calculation
- Leave overlap validation
- Leave balance update logic
- Manager-based approval process
- Chatter notification and calendar event automation

**Still in progress:**
- Finalizing the India holiday API integration
- Batch Apex and scheduling
- Leave Planner LWC and Lightning Message Service
- Test classes and final code coverage verification
- Final documentation and testing

## Assumptions

- Each employee is linked to a Salesforce User record.
- The employee's manager is stored on the Employee record.
- Saturday and Sunday are treated as non-working days.
- Holiday records are used while calculating working days.
- Leave balances are maintained separately for each employee, leave type and year.
- Leave requests with Pending Approval or Approved status are considered when checking overlapping dates.
- Monthly leave accrual and carry-forward values are intended to be configurable through Custom Metadata.

## Development Environment

- Salesforce Developer Edition
- Visual Studio Code
- Salesforce CLI
- Apex
- Lightning Web Components
- Salesforce Flows and Approval Processes
- Git and GitHub

## Project Status

This project is currently under development. I am implementing and testing each module before considering the assessment complete.