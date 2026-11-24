1. Project Overview

Apne words mein explain kar:
- Application ka purpose.
- Employees leave requests kaise submit karenge.
- Manager approval ka role.
- HR monthly accrual kaise manage karega.

2. Data Model

Currently created objects:
Object	Purpose
Employee__c	Employee details
Leave_Type__c	Leave categories
Leave_Balance__c	Employee leave balances
Leave_Request__c	Leave applications
Holiday__c	Public holidays
Error_Log__c	Error tracking

Additional objects or fields should only be documented after verifying they actually exist.

3. Relationships
- Employee and Leave Balance: Master-Detail.
- Leave Type and Leave Balance: Master-Detail.
- Leave Request relationships: verify actual configured lookups.
- Confirm which parent is the primary master.

4. Custom Metadata

Leave_Configuration__mdt

Fields created:
- Monthly_Earned_Leave__c
- Carry_Forward_Cap__c
- Team_Availability_Threshold__c
Explain why business configuration is stored separately from Apex logic.

5. Security

Reported as configured:
- Leave Request OWD: Private.
- Employee Permission Set.
- HR Admin Permission Set.
- HR Team Public Group.
- HR Sharing Rule.
- Permission Set assignments.

6. Reviewer Access

Reviewer user created with System Administrator profile.

Record the actual username and verify activation before documenting completion.

7. Design Decisions

Decisions communicated by Naval Sir:
- Manager relationship is your design choice; approval must route to User.
- Standard Approval Process is required.
- Batch Apex can use one or two classes.
- 50% team availability is a stretch requirement.
- Bulk testing requires 200+ Leave_Request__c records.
