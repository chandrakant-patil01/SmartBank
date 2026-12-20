# 12 - Reports and dashboard (UI path, no deployment needed)

You already deployed 11 reports (folder "SmartBank Reports"). Staff need permission to run them.

## Part A - give report access
1. Setup > Permission Sets > **New** > Label `SmartBank Reports Access`. Save.
2. **System Permissions** > Edit > tick **Run Reports**, **Create and Customize Reports**(optional), **View Dashboards in Public Folders** > Save.
3. Manage Assignments > add manager1, admin1 (and yourself).
4. Reports tab > folder **SmartBank Reports** > Share (arrow) > share with Role "SmartBank Manager" (Viewer).

## Part B - run the reports
App Launcher > **Reports** > All Folders > SmartBank Reports. Open e.g. "Posted Transactions Last 7 Days". Expect rows from your loaded data.

## Part C - dashboard (if the deploy still fails)
1. App Launcher > **Dashboards** > **New Dashboard**. Name `SmartBank Operations`. Folder: **SmartBank Dashboards** (create one under New Folder if needed). Create.
2. Click **+ Component**.
3. Report: choose **Applications by Status** > Next. Display as **Vertical Bar Chart**; X-Axis: Status, Y-Axis: Record Count > Add.
4. Repeat for: Accounts by Status (bar), Posted Transactions Last 7 Days (horizontal bar, group by Type), Loans by Status (donut), Open Reconciliation Exceptions (bar by Status), Failed Notifications (bar by Channel).
5. **Save** > **Done**. Set **View Dashboard As** to a manager user.
For a Table component on a tabular report: choose Table, pick columns.

## Part D - the in-app tiles
The Staff Desk page already shows live KPI tiles via the **SmartBank Ops Dashboard** LWC (no setup needed).
Next: doc 13.
