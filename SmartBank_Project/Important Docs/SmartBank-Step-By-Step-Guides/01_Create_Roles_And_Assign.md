# 01 - Create the role hierarchy and assign roles

Why: Salesforce refuses to create a portal user when the owner of the customer's Account has no Role. This is your script 05 error. Roles also let managers see subordinates' standard records (Contacts, Accounts, Cases).

## Part A - create the roles
1. Click the gear icon (top right) > **Setup**.
2. In **Quick Find** (left), type `Roles` and click **Roles**.
3. If a page "Understanding Roles" appears, click **Set Up Roles**.
4. You see a tree starting with your company name (for example "Your Company Name"). Click **Expand All**.
5. Under the company name, click **Add Role**.
   - Label: `SmartBank Admin` (Role Name fills automatically). "This role reports to" is the company name. Click **Save**.
6. On the tree, find "SmartBank Admin" and click **Add Role** beneath it.
   - Label: `SmartBank Manager`. Save.
7. Under "SmartBank Manager" click **Add Role**.
   - Label: `SmartBank Employee`. Save.
Result:
    SmartBank Admin
      +-- SmartBank Manager
            +-- SmartBank Employee

## Part B - find who owns the customer Account (the user that must have a role)
1. App Launcher (9 dots) > search **Accounts** > open **SmartBank Customers**.
2. Look at **Account Owner** in the header or details. Note the name. This is usually YOUR admin user (the one that ran script 01).

## Part C - assign roles to users
For each row: Setup > Quick Find `Users` > **Users** > click **Edit** next to the user > set **Role** > **Save**.
| User | Role |
|---|---|
| Your own admin user (also the Account Owner from Part B) | SmartBank Admin |
| admin1 (Anil Admin) | SmartBank Admin |
| manager1 (Manoj Manager) | SmartBank Manager |
| employee1 (Asha Employee) | SmartBank Employee |
Tips:
- On the Edit page the **Role** field sits near the top right (the field that showed `<None Specified>` in your earlier screenshot).
- If the Account Owner is NOT you, give that owner the role "SmartBank Admin" too.
- If Save shows "Cannot deactivate the Default Workflow User" you opened the wrong user / untick Active by accident. Leave Active ticked.

## Part D - verify
Open each user's detail page: Role shows the name you set.
Then continue with doc 02 (staff passwords). Script 05 is doc 06 (after docs 04 and 05).
