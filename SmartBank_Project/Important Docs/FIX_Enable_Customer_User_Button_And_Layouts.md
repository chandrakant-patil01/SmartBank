# Part 9: page layouts and the Enable Customer User button

## A. Page layouts for all 18 SmartBank objects
Each object had only the empty default layout. The zip replaces each default layout ("<Object> Layout") with one that has every field:
- Information (two columns), Details (long text), System Information.
- Fields written only by Apex (balances, ledger, transactions, audit) are Read-only.

Deploy:  sf project deploy start --source-dir force-app/main/default/layouts
If a deploy says a field is not found, deploy the objects first (Part 1), then the layouts.
Field access still comes from the permission sets: assign SmartBank Employee / Manager / Admin to staff.
Related lists (for example Transactions on a Bank Account): Object Manager > object > Page Layouts > Related Lists, or use Lightning App Builder.

## B. "Enable Customer User" button on Contact (Lightning)
This standard button cannot be safely deployed (it would overwrite your whole Contact layout), so add it in the UI. It is a Contact action, not an Account one.

1. Setup > Object Manager > Contact > Page Layouts > open "Contact Layout" (the one your profile uses).
2. Click "Mobile & Lightning Actions" in the palette (top of the layout editor). If you only see "Buttons", click "override the predefined actions" in the Salesforce Mobile and Lightning Experience Actions section first.
3. Drag "Enable Customer User" into that section. Save.
4. Setup > Object Manager > Contact > Lightning Record Pages: if a custom record page is active, edit it and make sure the Highlights Panel shows actions (the action list comes from the layout).
5. Open the Contact. The button is in the actions dropdown (down arrow next to Edit).

If "Enable Customer User" is not in the palette, one of these is missing:
- Setup > Digital Experiences > Settings > "Enable Digital Experiences" is on (and a domain is saved).
- Your user has "Manage External Users" permission (System Administrator has it).
- The Contact has an Account (account must be set, and the Account owner must have a Role).
- Customer Community licences exist (Setup > Company Information > User Licenses).

## C. Account page
Account has no "Enable Customer User" button for Customer Community. Open the Contact and use the button there.
If you use Person Accounts: not supported in this project; use Business Account + Contact.
