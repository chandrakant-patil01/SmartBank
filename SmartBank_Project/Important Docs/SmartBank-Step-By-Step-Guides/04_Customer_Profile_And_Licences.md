# 04 - Create the profile "SmartBank Customer" and check licences

Portal customers need (a) a Customer Community licence with a free seat and (b) a profile named exactly `SmartBank Customer`.

## Part A - check licences
1. Setup > Quick Find `Company Information` > **Company Information**.
2. Scroll to **User Licenses**. Find a row **Customer Community** (or "Customer Community Login").
   - Total Licenses >= 5 and Remaining >= 5 -> OK (you have 5 demo customers).
   - Not listed / 0 -> your org has no external licences. See "No licence" below.
3. Also note **Salesforce** (internal) used/remaining - the staff users already took theirs.

## Part B - create the profile
1. Setup > Quick Find `Profiles` > **Profiles**.
2. Find **Customer Community User** in the list (if you cannot find it, search the list for "Customer Community"; the Login variant works too: "Customer Community Login User").
3. Click **Clone** next to it (or open it and click Clone).
4. **Profile Name:** `SmartBank Customer` (exact spelling and capitals - scripts look for this name). Save.
5. On the new profile click **Edit** (or "Object Settings" in the enhanced UI):
   - **Contacts:** Read + Edit (customers update their own contact details) - leave as cloned.
   - **Cases:** Read + Create (complaints) - leave as cloned.
   - Do NOT give any SmartBank object access here; the permission set `SmartBank_Customer` carries it.
6. **Tab/app visibility:** not needed for the site.
7. Save.

## Part C - confirm
Setup > Profiles > SmartBank Customer: **User License** shows Customer Community.

## No licence? (typical Developer Edition)
Developer Edition orgs normally include Customer Community licences after you enable Digital Experiences (doc 05). Do doc 05 first, then re-check Company Information. If there are still none, you cannot create customer portal users; you can still test the customer LWCs as staff by adding the SmartBank Portal component to a Lightning App Page and setting `CustomerContext` via a test Contact - ask me for that variant.

Next: doc 05.
