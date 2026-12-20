# 10 - Staff UAT (employee1, manager1, admin1)

Use an Incognito window per user (doc 02 passwords). Tick each row as you test.

## A. employee1 (SmartBank Employee)
| # | Action | Expected |
|---|---|---|
| 1 | App Launcher > SmartBank > **Staff Desk** | Tabs: cash deposit/withdrawal, reversal, Processing; Ops tiles above/below |
| 2 | Cash deposit INR 500 to Vikram's account (use account number from Bank Accounts list) | Receipt with reference; Vikram balance 5,500; notification created |
| 3 | Cash withdrawal INR 100000 from Vikram | Refused: insufficient funds (message, no partial posting) |
| 4 | Cash withdrawal INR 5000 > daily/cash limit? try INR 60,000 from Rohan | Refused if above CASH_WITHDRAWAL_LIMIT |
| 5 | Open Account Applications list | Shows 5 Approved applications |
| 6 | Staff Desk > **Processing** > paste Sneha's **Cheque Book Id** (open record, copy Id from URL) > Issue cheque book | "Cheque book issued with 25 leaves" |
| 7 | Open Sneha's Loan (Submitted) > change Status to **Under Review**, then **Approved** | Works; Employee can approve up to the manager threshold |
| 8 | Staff Desk > Processing > paste the Loan Id > **Disburse approved loan** | Sneha balance +150,000; loan Disbursed |
| 9 | Try to reverse a transaction | Refused (needs Manager permission) |
| 10 | Try to edit a Posted transaction / ledger entry | Refused |

## B. manager1 (SmartBank Manager)
| # | Action | Expected |
|---|---|---|
| 1 | Reverse the INR 500 deposit (Staff Desk > Reverse, transaction reference + reason) | New Reversal transaction linked to original; balance restored; original cannot be reversed twice |
| 2 | Approve a loan above INR 500,000 (create one as admin first) | Allowed for Manager only |
| 3 | Open Audit Logs | Entries for approvals, disbursement, reversal |
| 4 | Edit an audit log | Refused |

## C. admin1 (SmartBank Admin)
| # | Action | Expected |
|---|---|---|
| 1 | Audit Logs, Async Job Logs, Reconciliation Exceptions tabs | visible |
| 2 | Run reconciliation: Execute Anonymous `Database.executeBatch(new ReconciliationBatch());` (check exact name in Apex Classes) | Apex Job completes; 0 exceptions on clean data |
| 3 | Freeze an account (Status = Frozen) | Customer transfer from it is refused |
| 4 | Close an account with non-zero balance | Refused |

Record failures with the exact on-screen message; see doc 13.
Next: doc 11.
