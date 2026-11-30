# Leave Management System

## About the Project

This is a Salesforce-based Leave Management System developed as part of my Salesforce assessment. The application automates employee leave requests, leave balances, manager approvals, holiday management, monthly leave accrual and carry-forward processing.

The system uses Salesforce declarative automation, Apex, Batch Apex, Queueable Apex, external API integration and Lightning components to manage the employee leave lifecycle.

## Main Features

- Employee and leave type management.
- Leave requests with date, overlap and balance validation.
- Working day calculation excluding weekends and holidays.
- Manager-based leave approval using Salesforce Approval Process.
- Automatic leave balance updates based on request status.
- Team availability validation with a configurable threshold.
- Chatter notifications and calendar event creation after approval.
- Holiday synchronization through an external API.
- Monthly leave accrual using Batch Apex.
- Automatic carry-forward of eligible unused leave.
- Duplicate prevention for accrual and carry-forward processing.
- Bulk processing and validation of leave requests.

## Data Model

| Object | Purpose |
|---|---|
| Employee__c | Stores employee information and manager relationship |
| Leave_Type__c | Maintains available leave categories |
| Leave_Balance__c | Tracks yearly accrued, used, pending and available leave |
| Leave_Request__c | Stores employee leave applications and approval details |
| Holiday__c | Stores public holiday information |
| Leave_Accrual_Log__c | Maintains leave accrual history and prevents duplicate accrual |
| Error_Log__c | Stores integration and process errors |

## Apex Implementation

- **LeaveDaysCalculator** – Calculates working days by excluding weekends and configured holidays. Supports half-day leave calculations and bulk processing.
- **LeaveRequestHandler** – Handles before-insert and before-update leave request operations, including balance assignment and validations.
- **LeaveOverlapValidator** – Prevents overlapping leave requests.
- **LeaveBalanceValidator** – Checks whether sufficient leave balance is available.
- **LeaveBalanceService** – Updates pending and used leave balances when leave request statuses change.
- **TeamAvailabilityValidator** – Validates team availability against the configured minimum availability threshold.
- **TeamAvailabilityController** – Supports team availability-related functionality.
- **LeaveAccrualBatch** – Processes monthly leave accrual for eligible employees.
- **LeaveAccrualScheduler** – Schedules monthly leave accrual processing.
- **LeaveCarryForwardBatch** – Processes eligible unused leave from the previous year, subject to the configured carry-forward cap.
- **LeaveCarryForwardScheduler** – Schedules carry-forward processing.
- **HolidaySyncQueueable** – Performs asynchronous holiday synchronization through an external API.
- **HolidayApiWrapper** – Parses the external holiday API response.
- **LeaveConsoleController** – Supports leave console-related operations.
- **LeaveDashboardController** – Supports leave dashboard-related operations.

## API Integration

- Used Named Credentials for external API authentication and configuration.
- Named Credential: `Calendarific_API`.
- Integrated an external holiday API to import Indian national holidays.
- Holiday information is stored in Salesforce using the `Holiday__c` object.
- External holiday records use a unique external reference to prevent duplicate records.
- Queueable Apex is used for asynchronous API processing.
- Integration failures and processing errors are recorded through `Error_Log__c`.

## Leave Accrual and Carry Forward

- Monthly earned leave is configurable through `Leave_Configuration__mdt`.
- Monthly accrual is processed using Batch Apex.
- Eligible employees receive leave based on their joining date.
- Unique accrual keys prevent duplicate monthly credits.

### Joining Date-Based Accrual

| Joining date | Monthly accrual |
|---|---:|
| 1–10 | 1.5 days |
| 11–20 | 1 day |
| 21–End | 0.5 day |

- Previous year eligible unused leave can be carried forward.
- Carry-forward is restricted by the configured annual cap of 15 days.
- Duplicate carry-forward processing is prevented through unique cycle records/keys.

## Security and Automation

- Leave Request OWD is configured as Private.
- Employee and HR Admin permission sets are used for access management.
- HR Team public group is configured.
- Sharing rule provides the required HR access.
- Standard Salesforce Approval Process handles manager approvals.
- Manager information is maintained through the employee-manager relationship.
- Approved leave requests trigger Chatter notifications and calendar event creation.
- Apex automation updates leave balances when request statuses change.

## Custom Metadata Configuration

The `Leave_Configuration__mdt` Custom Metadata Type is used to maintain configurable business rules.

Configuration includes:

- `Monthly_Earned_Leave__c` – Monthly leave accrual configuration.
- `Carry_Forward_Cap__c` – Maximum eligible leave carry-forward.
- `Team_Availability_Threshold__c` – Minimum team availability percentage.

This approach keeps important business values configurable without requiring changes to Apex code.

## Testing and Validation

The application includes test classes for the main business logic and automation.

Testing covers:

- Working day calculations.
- Weekend and holiday exclusion.
- Half-day and invalid date scenarios.
- Sufficient and insufficient leave balance.
- Overlapping and non-overlapping leave requests.
- Pending, approved and rejected leave balance updates.
- Team availability validation.
- Monthly leave accrual and duplicate prevention.
- Carry-forward cap and duplicate prevention.
- Holiday API success, empty response, malformed response and HTTP failure.
- Bulk leave request insertion with 200 records.
- Bulk approval updates with 200 records.

Latest test execution:

| Metric | Result |
|---|---|
| Tests executed | 51 |
| Passed | 51 |
| Failed | 0 |
| Pass rate | 100% |
| Org-wide Apex coverage | 56% |

The latest test run passed all 51 tests. Org-wide coverage is currently below the assessment requirement of 85%, and additional coverage work is pending.

## Assumptions and Design Decisions

- Each employee is linked to a Salesforce User.
- Manager information is maintained on the Employee record.
- Saturday and Sunday are considered non-working days.
- Holidays are maintained in Salesforce through API integration.
- Leave balances are maintained separately for each employee, leave type and year.
- Only Pending Approval and Approved requests are considered active for overlap validation.
- Leave accrual is controlled through Custom Metadata.
- Joining date-based accrual slabs are used instead of prorated accrual.
- Batch Apex is used for processing employee leave accrual and carry-forward operations.
- Unique keys are used to prevent duplicate accrual and carry-forward processing.
- Standard Salesforce Approval Process is used for manager-based approvals.

## Development Environment

- Salesforce Developer Edition
- Visual Studio Code
- Salesforce CLI
- Apex
- Lightning Web Components
- Salesforce Flows
- Salesforce Approval Processes
- Batch Apex and Queueable Apex
- Named Credentials
- Custom Metadata Types
- Git and GitHub

## Setup Steps

1. Clone the GitHub repository.
2. Open the project in Visual Studio Code.
3. Authenticate with the Salesforce Developer Edition org using Salesforce CLI.
4. Deploy the Salesforce metadata.
5. Configure the required Custom Metadata records.
6. Configure the `Calendarific_API` Named Credential.
7. Verify permission sets, sharing rules and Approval Process configuration.
8. Execute the test suite and review the Apex code coverage.

## Current Status

The core data model, leave request validations, approval process, leave balance management, holiday API integration, monthly accrual, carry-forward processing and team availability validation have been implemented.

The current automated test run reports 51 passing tests with no failures. Final org-wide coverage improvement to meet the 85% assessment requirement remains pending.

## Known Gaps

- Org-wide Apex code coverage is currently below the required 85%.
- Additional tests and coverage improvements are required.
- Final verification of the complete Lightning user interface and deployment is pending.

## Repository and Evidence

- GitHub Repository: [Add your private repository URL]
- Test Evidence: `/evidence/test-run.txt`
- Seed Data Script: `/scripts`

## Declaration

Complete this section personally using your own accurate words, as required by the assessment. Describe your actual contribution, tools used, and any collaboration or assistance received. Do not make a declaration that does not accurately represent your work.

## Demo Video

A video demonstration of the Salesforce Leave Management System is available below.

- **Demo Video:** -https://drive.google.com/file/d/1W6omwS6l8sOLcf1X44m6L-rv1xjoqKrQ/view?usp=sharing

The demonstration covers:
- Complete employee leave request scenario.
- Leave validation and failure handling.
- Manager approval process.
- Automatic leave balance updates.
- Asynchronous Apex execution.
- Holiday API integration and configuration.