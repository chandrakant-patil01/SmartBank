# 07 - Sharing set: customers only see their own records

Customers have read access through the permission set, but because every SmartBank object is Private they only see records shared to them. A sharing set shares "records whose Customer = the user's Contact".

## Option 1 - Deploy it (fast)
After profile `SmartBank Customer` exists (doc 04): in the project folder from Part 4 (`site-setup/`) run
    sf project deploy start --source-dir force-app
Then jump to Part C (verify).

## Option 2 - Create it in the UI
1. Setup > Quick Find `Digital Experiences` > **Settings**.
2. Scroll to **Sharing Sets** > **New**.
3. **Label:** `SmartBank Customer Access`. **Sharing Set Name** fills in.
4. **Select Profiles:** move **SmartBank Customer** to Selected Profiles.
5. **Select Objects:** add these 13 and for each click **Configure Access**:
   | Object | User field mapping | Object field | Access |
   |---|---|---|---|
   | Bank Account | Contact | Customer | Read Only |
   | Transaction | Contact | Customer | Read Only |
   | Beneficiary | Contact | Customer | Read Only |
   | Cheque Book | Contact | Customer | Read Only |
   | Cheque | Contact | Customer | Read Only |
   | Loan | Contact | Customer | Read Only |
   | Fixed Deposit | Contact | Customer | Read Only |
   | Recurring Deposit | Contact | Customer | Read Only |
   | Bank Card | Contact | Customer | Read Only |
   | Bill Payment | Contact | Customer | Read Only |
   | Account Application | Contact | Customer | Read Only |
   | KYC Document | Contact | Customer | Read Only |
   | Notification | Contact | Customer | Read/Write |
   In "Configure Access" pick **User > Contact** on the left and **<Object> > Customer** on the right, choose the access level, Save.
6. Save the sharing set.
Notes: Ledger Entry has no customer field (customers never read it directly). Bank Branch is read for everyone by org-wide default. If an object does not appear in the list, check it has a Customer lookup field to Contact (it does).

## Part C - verify
Setup > Digital Experiences > Settings > Sharing Sets > open it: 13 objects listed, profile SmartBank Customer selected.
Real proof comes in doc 11 (a customer sees only their own accounts).

Next: doc 08.
