# SmartBank - where you are and what to do next

SmartBank is a simulation. No real money moves.

## Your status (from what you told me)
| Done | Item |
|---|---|
| Yes | Metadata deployed (Parts 1-3), tests 91/92 passing (card test fixed in TestFix2 - redeploy it) |
| Yes | Reports deployed; dashboard deploy in progress (optional) |
| Yes | Script 00: admin / manager / employee users created (permission sets assigned by the script) |
| Yes | Scripts 01, 02a, 02b, 02c, 03, 04: branches, 5 customers, accounts, money movements, loans, deposits, cards, cheques |
| **No** | Script 05: portal users - blocked by "portal account owner must have a role" |
| No | Roles, passwords, customer profile, sharing set, Experience site, schedulers, UAT |

## Document order (do them in this order, one at a time)
| Doc | Title | Time |
|---|---|---|
| 01 | Create the role hierarchy and assign roles (fixes script 05) | 10 min |
| 02 | Set passwords and test-login the 3 staff users | 10 min |
| 03 | Check the data that scripts 01-04 loaded | 10 min |
| 04 | Create the profile "SmartBank Customer" and check licences | 10 min |
| 05 | Enable Digital Experiences (domain) | 5 min |
| 06 | Run script 05: create the 5 portal customer users | 10 min |
| 07 | Sharing set: customers see only their own records | 10 min |
| 08 | Create and publish the Experience site | 25 min |
| 09 | Schedulers, policy values, optional Flows | 10 min |
| 10 | Staff UAT (employee, manager, admin) | 30 min |
| 11 | Customer UAT (the 5 personas) | 30 min |
| 12 | Reports and dashboard in the UI | 15 min |
| 13 | Troubleshooting table | reference |

## Facts worth knowing up front
- Roles are NOT needed for staff to see SmartBank records: the Employee/Manager/Admin permission sets all carry "View All" on the SmartBank objects. Roles are needed for one reason only: the owner of the portal Account must have a Role (doc 01).
- The 5 demo customers use example.com emails, so welcome emails go to YOUR email (the sender of the script). You will set passwords yourself.
- If any step says a button is missing or a licence is exhausted, see doc 13.
