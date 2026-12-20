# 06 - Run script 05: create the 5 portal customer users

Prerequisites checklist (all must be true):
- [ ] doc 01 done: the owner of Account "SmartBank Customers" has the role SmartBank Admin.
- [ ] doc 04 done: profile `SmartBank Customer` exists; Customer Community licences remaining >= 5.
- [ ] doc 05 done: Digital Experiences enabled.

## Part A - edit the script (optional but recommended)
Open `05-create-portal-users.apex`. The line `String domain = 'yourname.smartbank.demo';` controls usernames: `aarav.sharma@yourname.smartbank.demo`. Usernames must be unique in all of Salesforce. If the script reports "duplicate username", change `yourname` to something personal (e.g. `chandrakant`) and rerun.

## Part B - run it
1. Gear icon > **Developer Console** > **Debug** > **Open Execute Anonymous Window**.
2. Paste the entire script. Tick **Open Log**.
3. Click **Execute**.
4. In the log use the filter box: type `USER_DEBUG`.
   - `CREATED aarav.sharma@...` x5 = success.
   - `FAILED ...: portal account owner must have a role` = doc 01 not complete (check the Account Owner's role).
   - `FAILED ... duplicate username` = change the domain (Part A).
   - `FAILED ... license limit` = no Customer Community seats (doc 04).
5. The script is safe to rerun: it only handles contacts that do not yet have a user.

## Part C - set passwords
1. Setup > Users > Users. Change the list view to **All Users** or **Active Users**; type "Sharma" etc. in the search.
2. Open each customer user > **Reset Password** > check your email inbox (all welcome emails land in YOUR mailbox) > set a password, e.g. `Customer#2026x`.
3. Record:
| Customer | Username | Password |
|---|---|---|
| Aarav Sharma | aarav.sharma@<domain> | |
| Priya Nair | priya.nair@<domain> | |
| Rohan Mehta | rohan.mehta@<domain> | |
| Sneha Iyer | sneha.iyer@<domain> | |
| Vikram Singh | vikram.singh@<domain> | |
(You cannot log in until the Experience site exists and is published - doc 08. Resetting passwords now is fine; or use "Log in to Experience as User" later, doc 08 Part F.)

## Part D - verify the permission set
Setup > Users > (customer user) > **Permission Set Assignments** must show **SmartBank Customer**. If not: Setup > Permission Sets > SmartBank Customer > Manage Assignments > Add Assignment > pick all five > Assign.

Next: doc 07.
