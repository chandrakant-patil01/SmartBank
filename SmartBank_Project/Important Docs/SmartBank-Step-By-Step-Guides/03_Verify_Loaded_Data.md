# 03 - Check that scripts 01-04 loaded the data correctly

You can use the Developer Console (gear icon > **Developer Console** > **Debug** > **Open Execute Anonymous Window**) or the **Query Editor** tab (Developer Console > Query Editor). Paste each query and click **Execute**.

## Expected counts (queries)
| Query | Expect |
|---|---|
| `SELECT COUNT() FROM Bank_Branch__c` | 3 (or more if you had branches) |
| `SELECT Id, FirstName, LastName, Email FROM Contact WHERE Account.Name='SmartBank Customers'` | 5 contacts |
| `SELECT Account_Number__c, Account_Type__c, Status__c, Ledger_Balance__c, Customer__r.Email FROM Bank_Account__c` | 5 Active accounts (12-digit numbers) |
| `SELECT Transaction_Type__c, Amount__c, Status__c FROM Transaction__c ORDER BY CreatedDate` | cash deposits (5), withdrawal (1), 2 internal transfers, NEFT, UPI, 3 bills, loan disbursement, FD, RD opening ... all Posted |
| `SELECT COUNT() FROM Ledger_Entry__c` | even number (each transaction has debit+credit legs) |
| `SELECT Name, Loan_Type__c, Status__c, Principal_Amount__c, EMI_Amount__c FROM Loan__c` | 3 loans: Disbursed 200000, Submitted 150000, Rejected 90000 |
| `SELECT Name, Status__c, Principal_Amount__c FROM Fixed_Deposit__c` and `... Recurring_Deposit__c` | 1 each, Active |
| `SELECT Name, Status__c, Card_Last4__c FROM Bank_Card__c` | 2 cards (Aarav Active, Priya Issued) |
| `SELECT Name, Status__c, Leaves__c FROM Cheque_Book__c` | Aarav Issued (10), Sneha Requested (25) |
| `SELECT COUNT() FROM Cheque__c` | 10 |
| `SELECT Subject__c, Status__c FROM Notification__c ORDER BY CreatedDate DESC LIMIT 20` | notifications for transfers, approvals etc. |

## Expected balances (approx.)
| Customer | Opening | Movements | Expected ledger balance |
|---|---|---|---|
| Aarav | 50,000 | -2,000 withdrawal, -1,500 transfer to Priya, -8,000 NEFT (+ fee), -450 UPI (+ fee), -1,840.50 bill | about 36,000 or a little less (fees) |
| Priya | 30,000 | +1,500, -399 bill, -10,000 FD, -1,000 RD instalment (if debited at opening) | about 20,100 |
| Rohan | 100,000 | -12,000 transfer, -1,180 bill, +200,000 loan | about 285,800 |
| Sneha | 20,000 | +12,000 | 32,000 |
| Vikram | 5,000 | - | 5,000 |
Small differences (charges, whether RD debits the first instalment) are normal. What matters: **no negative balances** and every Posted transaction has balanced ledger entries.

## Double-entry check (run once)
    SELECT Transaction__c, SUM(Amount__c) FROM Ledger_Entry__c WHERE Entry_Type__c='Debit' GROUP BY Transaction__c
compare with the Credit side - they must match per transaction (the Reconciliation batch also checks this).

## If a script half-failed
Open Developer Console > Logs (Debug > View Log) or the Execution Log you saw; filter `USER_DEBUG`. Fix the cause named in the error, then re-run that one script. Scripts 01 is idempotent (skips existing customers); 02a-03 add NEW transactions each run, so only re-run a money script if it failed before doing anything (check counts above first).

## Card note
Cards start as Requested; staff sets Issued; the customer activates. Script 04 (fixed version) issues and activates Aarav's card and issues Priya's. If your earlier run used the old script: open each Bank Card record as admin and set Status to Issued; Aarav then activates it in the portal.
