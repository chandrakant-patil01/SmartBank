# 13 - Troubleshooting

| Symptom / message | Cause | Fix |
|---|---|---|
| "portal account owner must have a role" | Owner of Account "SmartBank Customers" has no Role | doc 01 Part B/C, then rerun script 05 |
| `LICENSE_LIMIT_EXCEEDED - Salesforce` | no internal licences | free one (deactivate unused user, after changing Default Workflow User in Process Automation Settings) or run `00b-assign-permission-sets-to-me.apex` |
| `LICENSE_LIMIT_EXCEEDED` on portal users | no Customer Community seats | docs 04/05; check Company Information |
| "Enable Customer User" button missing | Digital Experiences off, no licence, contact has no Account, missing Manage External Users, action not on layout | docs 05/04; add the action in Object Manager > Contact > Page Layouts |
| Profile "SmartBank Customer" not found (script 05) | wrong name / not created | doc 04 Part B, exact spelling |
| Duplicate username | `yourname` domain already used | change `yourname` in the script |
| Customer sees "Something went wrong. Ref: ..." | permission set missing, or controller class not in permission set | assign `SmartBank Customer`; Setup > Permission Sets > SmartBank Customer > Apex Class Access has the 12 controllers (redeploy Part 3) |
| Customer sees empty accounts | sharing set missing | doc 07 |
| "You are not linked to a customer" | user has no Contact | create via Enable Customer User or script 05 |
| Staff cannot open SmartBank app | permission set not assigned / app not visible | doc 02 Part C/D |
| Staff Desk "insufficient privileges" on class | old permission sets | redeploy Part 3 permission sets (fixed `<object>` element) |
| Transfer to beneficiary refused | beneficiary still in cooling-off (Activation date in future) | wait or edit Activation date; script 02b sets it to 2 days ago |
| Statement PDF looks plain | Blob.toPdf supports basic HTML only | expected |
| Emails not arriving | Deliverability not All email; example.com demo addresses | set All email; real mail goes to your address only for users created with your email |
| Tests fail with generic "Something went wrong" | test user lacks permission sets | use the TestFix zips (tests run as an Admin-permission user) |
| Dashboard deploy fails | strict dashboard XML | build in UI (doc 12 Part C) |
| Report deploy "no CustomField named X" | custom fields must be `Object__c.Field__c` | use Part 5A reports |
| `Too many SOQL queries: 101` in a script | scripts do many posts | rerun that script's statements in halves |
| Script 02/03: "You do not have permission to post cash operations" | running user lacks permission set | run `00b-assign-permission-sets-to-me.apex` |
| Cannot deactivate user: Default Workflow User | user is the default workflow user | Setup > Process Automation Settings > change Default Workflow User, then deactivate |

## Useful places
Setup > Apex Jobs (async jobs) | Developer Console > Logs (USER_DEBUG) | SmartBank app > Audit Logs, Async Job Logs, Notifications (Status Failed) | Setup > Debug Logs (trace a user).

## When you ask for help
Send: the exact error text, which doc/step, which user you were logged in as, and (for scripts) the USER_DEBUG lines.
