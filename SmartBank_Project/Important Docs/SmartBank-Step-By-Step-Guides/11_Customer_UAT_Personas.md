# 11 - Customer UAT (log in to the site as each customer)

Site URL: Setup > Digital Experiences > All Sites > SmartBank Portal > URL. Log in with the usernames from doc 06.

## Aarav Sharma (active card, cheque book, beneficiary)
| # | Action | Expected |
|---|---|---|
| 1 | Home | Account card with masked number (XXXXXXXX1234 style) and ledger balance ~INR 36,000; recent transactions |
| 2 | Transfer INR 100 to Priya's account number (internal) | Receipt; balance -100; Priya +100; duplicate click does not double-post |
| 3 | Transfer INR 999,999 | Refused: limit / insufficient funds |
| 4 | Transfer to a beneficiary by NEFT | Fee applied |
| 5 | Statements tab: PDF and CSV, date range last 30 days | Files download; CSV opens in Excel; account number masked; simulation banner |
| 6 | Cheques: stop payment on one leaf (reason "lost") | Status Stopped |
| 7 | Cards: Block | Status Blocked |
| 8 | Bills: Electricity, "City Power", ref 1234, INR 500 | Receipt; list shows bill |
| 9 | Notifications | Transfer/bill notices; Mark all read works |

## Priya Nair (FD + RD, card to activate)
1. Deposits tab: FD INR 10,000 and RD INR 1,000/month listed with maturity amounts. Pay RD installment -> installments count +1, balance -1,000.
2. Open new FD INR 5,000, 12 months -> appears; balance reduced.
3. Cards tab: card status Issued -> **Activate** -> Active.

## Rohan Mehta (disbursed loan)
1. Loans tab: loan Disbursed, EMI shown, outstanding, next due date.
2. View schedule: 24 rows, balance reaches 0.00 at the end.
3. Pay next EMI -> receipt, outstanding reduced, paid installments 1.
4. Apply new loan INR 50,000, 12 months, Personal -> status Submitted; preview EMI matches.

## Sneha Iyer (pending items)
1. Loans: application shows Submitted/Approved/Disbursed depending on doc 10 steps.
2. Cheques: cheque book request shows Requested -> Issued after staff action.
3. Request a card -> "Requested".

## Vikram Singh (low balance / rejected)
1. Loans: rejected loan shown.
2. Transfer INR 10,000 -> refused for insufficient funds.
3. Open account application tab: duplicate application refused when one is open.

## Security tests
| # | Test | Expected |
|---|---|---|
| 1 | As Aarav open a URL of Priya's Bank Account record (copy Id from staff app) | "No access"/page not found |
| 2 | Aarav tries Statements for Priya's account (not selectable) | Only own accounts listed |
| 3 | Log out; open the site /portal page | Redirected to login |
| 4 | Guest (logged out) calls nothing | no data |
Next: doc 12.
