# 02 - Set passwords for the staff users and test them

Your script 00 created employee1, manager1 and admin1 with permission sets already assigned. Their emails point to YOUR email address.

## Part A - find the usernames
1. Setup > Quick Find `Users` > **Users**.
2. Look for the three users (names Asha Employee, Manoj Manager, Anil Admin). Usernames look like `employee1@yourname.smartbank.demo`.

## Part B - set a password for each
1. Click the user's **name** to open them.
2. Click **Reset Password** (top of the page) > confirm. Salesforce emails a reset link to the user's email, which is YOUR mailbox.
3. Open the email "Salesforce: Your new password" (check Spam) > click the link > choose a password.
   Use something like `SmartBank#2026x` (8+ characters, letters and numbers, one symbol). Write it down.
Repeat for all three.
Tip: do each in a separate Chrome profile or an Incognito window so you stay logged in as yourself.

## Part C - check the permission sets
Setup > Users > (user) > scroll to **Permission Set Assignments**:
| User | Must show |
|---|---|
| employee1 | SmartBank Employee |
| manager1 | SmartBank Manager |
| admin1 | SmartBank Admin |
If missing: Setup > Permission Sets > SmartBank Employee (etc.) > **Manage Assignments** > **Add Assignment** > tick the user > **Assign** > Done.

## Part D - first login test (Incognito window)
1. Log in as `employee1@...` with the new password.
2. Click the App Launcher (9 dots) > search **SmartBank** > open the app.
3. You should see tabs such as Bank Accounts, Transactions, Loans and the Staff Desk page.
4. If the SmartBank app is not listed: Setup > Permission Sets > SmartBank Employee > **Assigned Apps** - SmartBank must be ticked (the set grants it). If still missing, open Setup > App Manager > SmartBank > make sure it is "Lightning" and shows in the app list.
5. If the Staff Desk shows "insufficient privileges" for Apex classes: Setup > Permission Sets > SmartBank Employee > **Apex Class Access** - StaffOperationsController must be listed. If not, the Part 3 permission sets were not deployed (re-deploy Part 3).
6. Log out. Repeat as manager1 and admin1 (admin should additionally see Audit Logs and Async Job Logs).

Done - go to doc 03.
