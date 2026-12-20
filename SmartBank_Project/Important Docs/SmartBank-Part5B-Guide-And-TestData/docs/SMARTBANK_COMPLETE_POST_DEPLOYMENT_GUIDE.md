# SmartBank - complete post-deployment guide (one document)

Simulation only. No real money, no real payment networks. Everything here comes from the whole project: Part 1 data model, Part 2 Apex/LWC, Part 3 portal additions, Part 4/5A reports, 5B test data.

## A. Deploy order (each folder deployed from its own project root)
| # | Package | Command | Notes |
|---|---|---|---|
| 1 | Part 1 data model | `sf project deploy start --source-dir force-app` | objects, fields, validation rules, custom permissions, CMDT |
| 2 | Part 2 Apex + LWC | same | permission sets here had a missing `<object>` bug - use the fixed ones |
| 3 | Part 3 additions | same | overwrites 12 Part 2 files (incl. the 4 fixed permission sets) |
| 4 | Part 5A reports | `cd 1-reports` same | needs "Allow Reports" on the objects |
| 5 | Part 5A dashboard | `cd 2-dashboard` same | optional; set `<runningUser>` first |
| 6 | Part 4 sharing set | `site-setup` folder | only AFTER the profile "SmartBank Customer" exists (section C) |
| 7 | optional-flows | `--source-dir optional-flows` | optional; failure is harmless |
Run tests after step 3: `sf apex run test --test-level RunLocalTests --wait 20` (tests have never been run; fix what your org surfaces).
If the FlexiPage `SmartBank_Staff_Desk` or its tab fails, delete those files and add the LWCs to an App Page in App Builder.

## B. Org settings (Setup)
| Setting | Value |
|---|---|
| Company Settings > Currency | Corporate currency **INR**; multi-currency off |
| Digital Experiences > Settings | **Enable Digital Experiences**, pick a domain |
| Sharing Settings | External default for **Account and Contact = Private** (Part 1 objects are already Private) |
| Email > Deliverability | **All email** (else Email notifications fail and retry) |
| Roles | Create role "SmartBank Admin"; assign it to the user who will OWN Account "SmartBank Customers" (mandatory for portal users) |
| Duplicate Management | Contact matching rule on Email, action **Block** on create (stops double registration) |
| Object Manager > each SmartBank object | "Allow Reports" ticked (needed for the reports) |
| User permissions for report viewers | Managers need **Run Reports** (give via a separate permission set; SmartBank sets do not) |

## C. Profiles you must create
| Profile | How | Used by |
|---|---|---|
| **SmartBank Customer** | Setup > Profiles > clone **Customer Community User** (licence *Customer Community*, not Plus - sharing sets need plain Customer Community). Name exactly `SmartBank Customer`. Object settings: Contacts read/edit own, Cases read/create. All SmartBank objects stay OFF here (the permission set carries them). Tab visibility default off. | portal customers |
| Standard User (existing) | no change; licence *Salesforce* | employee, manager, admin demo users |
No other custom profile is needed; access for staff comes from permission sets.

## D. Users you must create
### D1. Internal (script `scripts/test-data/00-create-staff-users.apex`, or manually Setup > Users > New)
| User | Licence / profile | Role | Permission set |
|---|---|---|---|
| employee1 (Asha Employee) | Salesforce / Standard User | optional | `SmartBank_Employee` |
| manager1 (Manoj Manager) | Salesforce / Standard User | optional, above employee | `SmartBank_Manager` (+ a "Run Reports" set) |
| admin1 (Anil Admin) | Salesforce / Standard User | role "SmartBank Admin" for holder-account owner | `SmartBank_Admin` |
Your own System Administrator user also needs `SmartBank_Admin` to run the data scripts (custom permissions come only from permission sets): Setup > Permission Sets > SmartBank Admin > Manage Assignments.
The three users open the **SmartBank** app from the App Launcher (Staff Desk, Ops tiles, objects).

### D2. Customers (Experience Cloud)
Created from the 5 demo Contacts by `scripts/test-data/05-create-portal-users.apex` (profile `SmartBank Customer` + permission set `SmartBank_Customer`):
| Contact | Email | Account type | Story |
|---|---|---|---|
| Aarav Sharma | aarav.sharma@example.com | Savings | transfers, NEFT/UPI, bill pay, card, cheque book |
| Priya Nair | priya.nair@example.com | Savings | FD + RD, card awaiting activation |
| Rohan Mehta | rohan.mehta@example.com | Current | disbursed loan with EMIs |
| Sneha Iyer | sneha.iyer@example.com | Savings | pending loan application, pending cheque book request |
| Vikram Singh | vikram.singh@example.com | Savings | rejected loan, low balance |
Manually instead: Contact (under Account "SmartBank Customers", valid Email) > Enable Customer User > profile SmartBank Customer > then assign `SmartBank_Customer` (or run `assign-customer-permission-set.apex`). A customer has NO banking access without the permission set.

## E. Permission sets (deployed)
`SmartBank_Customer` (read on own-data objects; all writes go through 12 customer controllers incl. Cheque, Loan, Deposit, Card, BillPayment, Notification, StatementExport) | `SmartBank_Employee` | `SmartBank_Manager` (+ approvals, reversals, audit read) | `SmartBank_Admin`. Assign staff sets by script `assign-permission-sets.apex` or Manage Assignments.

## F. Sharing sets (what limits customers to their own rows)
Deploy `site-setup` (after profile exists) OR create manually: Digital Experiences > Settings > Sharing Sets > New "SmartBank Customer Access", profile SmartBank Customer, mapping **User: Contact -> Object: Customer__c** for: Bank_Account, Account_Application, KYC_Document, Transaction, Beneficiary, Cheque_Book, Cheque, Loan, Fixed_Deposit, Recurring_Deposit, Bank_Card, Bill_Payment (Read Only) and Notification (Read/Write). Ledger_Entry follows its parent Transaction; Bank_Branch is org-wide Read.

## G. Experience site (UI, ~10 minutes)
1. Digital Experiences > All Sites > New > **Build Your Own (Aura)** (or Customer Service). Name SmartBank Portal, path `portal`.
2. Builder > Settings: guest access OFF for everything.
3. One page is enough: create page **Portal** (`/portal`), drag the custom component **SmartBank Portal** (full width). It contains Home/dashboard + transfer, Open account, Statements, Cheques, Loans, Deposits, Cards, Bills, Notifications. Page requires login; set it as the post-login page.
4. Footer: "SmartBank is a simulation. No real money moves." Optionally add the standard Case pages for complaints.
5. Administration > Members: add profile **SmartBank Customer**. Login & Registration: self-registration optional (Profile SmartBank Customer, Account SmartBank Customers). Registration does not open a bank account; KYC + application + staff approval still required.
6. **Publish**.
7. Guest user profile: no object, field or Apex access. Sharing Settings > "Secure guest user record access" ON.

## H. Scheduled jobs and policy
Run once (Execute Anonymous): `DailyBankingScheduler.scheduleDaily();` `MonthlyBankingScheduler.scheduleMonthly();` Monitor in Setup > Apex Jobs and the Async Job Logs tab.
Banking Policy values (limits, charges, FD/RD rates, manager-approval threshold): Custom Metadata Types > Banking Policy > Manage Records. Loan rates/limits have defaults in code (12/8.5/9/10 %, INR 10,000 - 50,00,000).
Optional Flows (`optional-flows/`): fraud Case priority, KYC-received notification. If they fail to deploy, build in Flow Builder: Case before-save (Subject contains fraud/unauthorized -> Priority High); KYC_Document__c after-save create -> action "Queue SmartBank Notification" (customerId = Customer, deliveryKey `KYC-RECEIVED:`+Id).

## I. Load the test data (run in this order, Execute Anonymous, as a user with `SmartBank_Admin`)
| Order | Script | Creates |
|---|---|---|
| 0 | `00-create-staff-users.apex` | 3 staff users + permission sets (edit the `yourname` domain first) |
| 1 | `01-customers-and-accounts.apex` | 3 branches, holder Account, 5 Contacts, Verified KYC, applications approved -> 5 active accounts |
| - | **Give the holder Account's owner a Role now** (section B) | |
| 2a | `02a-opening-deposits.apex` | opening balances 50k/30k/1L/20k/5k INR, one withdrawal |
| 2b | `02b-transfers.apex` | 2 internal transfers, beneficiary, NEFT 8,000 and UPI 450 |
| 2c | `02c-bill-payments.apex` | 3 bill payments |
| 3 | `03-loans-and-deposits.apex` | Rohan loan disbursed (200,000 / 24m), Sneha loan applied, Vikram loan rejected, Priya FD 10,000 + RD 1,000 |
| 4 | `04-cards-and-cheques.apex` | 2 cards (1 active), Aarav cheque book issued (10 leaves), Sneha book requested, welcome notification |
| 5 | `05-create-portal-users.apex` | 5 portal users (needs profile + site + role) |
Separate scripts keep each under the 100-SOQL limit of Execute Anonymous. Every script is safe-ish to re-run for failures (customers/accounts/KYC skip existing; money steps add new transactions). Read the debug log (Developer Console > Logs, filter `USER_DEBUG`) for account numbers and errors. If one statement errors, fix the cause and re-run that script only.
Then: Setup > Users > each portal user > **Reset Password** (welcome emails go to YOUR email because demo addresses are example.com).
Optional manual follow-up as employee1 in the app: approve Sneha's loan (Under Review > Approved) and click Disburse in Staff Desk > Processing; issue Sneha's cheque book; activate Priya's card as Priya.

## J. UAT - quick smoke test
1. Log in to the site as aarav.sharma: see ~INR 38,000 balance in the dashboard, recent transactions, notifications.
2. Transfer INR 100 internal to Priya's account number (see debug log) -> receipt; second click of same request does not double-post.
3. Statements tab -> PDF and CSV download.
4. Cheques: stop payment on one leaf. Cards: block the card. Bills: pay a bill.
5. Rohan: Loans tab -> schedule, Pay next EMI.
6. Priya: Deposits tab -> pay RD installment. Cards -> Activate.
7. Aarav cannot open Priya's data (try a record URL) -> blocked.
8. employee1: Staff Desk cash deposit; manager1: reverse a transaction; Ops tiles show counts; reports/dashboard load.

## K. Security checklist
Guest profile empty; external OWD Private; only `SmartBank_Customer` users get customer controllers; remove `SmartBank_Admin` from ordinary users; Audit report folder visible to managers/admins only; KYC holds masked references only; keep example.com addresses so no real person is emailed.

## L. Troubleshooting
| Symptom | Fix |
|---|---|
| "Portal account owner must have a role" | give holder Account owner a Role |
| Script: "You do not have permission to post cash operations" | running user lacks `SmartBank_Admin`/Employee permission set |
| Script 1: approval blocked "KYC" | no Verified KYC row; re-run script 1 |
| Script 2b: beneficiary cannot be used | Activation date in future - script sets it to 2 days ago; re-run |
| `Too many SOQL queries: 101` | run the step's statements in two halves |
| Customer sees "profile could not be found" | user not an Experience user linked to a Contact |
| Customer sees empty lists | sharing set missing, or `SmartBank_Customer` not assigned |
| Emails Failed | Deliverability not "All email" |
| Report deploy: "no CustomField named X" | custom fields in report XML must be `Object__c.Field__c` (fixed in 5A) |
| Dashboard deploy fails | use Part 5A files; else build in UI (README in 5A) |
| Permission set deploy: "required field missing: object" | use the fixed permission sets (every objectPermissions has `<object>`) |

## M. Known limits (honest)
Nothing in this project has been deployed or tested by me against an org; fix-forward is expected on first deploy. Not built: Experience site metadata (UI only), email templates, approval processes, Jest tests, nominee records.
