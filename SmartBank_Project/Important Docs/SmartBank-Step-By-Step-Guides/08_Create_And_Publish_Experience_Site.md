# 08 - Create and publish the Experience site

You need ONE page. The custom component **SmartBank Portal** contains all customer screens as tabs.

## Part A - create the site
1. Setup > Digital Experiences > **All Sites** > **New**.
2. Choose a template. Easiest that supports custom LWC: **Customer Service** (Aura) - or **Build Your Own (Aura)**. (LWR also works; the guide below uses Aura names.)
3. Click **Get Started**.
4. **Name:** `SmartBank Portal`. **URL:** `https://<your-domain>.my.site.com/` + path `portal` (path prefix `portal`). Click **Create** (takes a minute).
5. When created, click **Builder** (or All Sites > Builder next to the site).

## Part B - add the SmartBank Portal component
1. In Builder: top-left page selector > **Home** (or New Page > Standard Page > Blank page named `Portal`, URL `portal`, then edit it).
2. Left toolbar > **Components** (puzzle icon). Under **Custom Components** find **SmartBank Portal**. If not listed: it needs the target `lightningCommunity__Page` (Part 3 deployed it) - re-deploy Part 3 and refresh Builder.
3. Drag it into the page body (full width).
4. Remove default clutter you do not want (banners, search).
5. Click **Settings** (gear) > **General**: tick **Require login to access this site**? Leave guest access OFF.

## Part C - set the landing page
1. Builder > **Settings** > **General**: Home page = the page containing SmartBank Portal.
2. **Administration > Login & Registration**: Login Page = standard; Self-Registration OFF (customers are created by staff).

## Part D - members
1. Builder top bar: **Workspaces** (or Experience Workspaces icon) > **Administration** > **Members**.
2. In Select Profile: Customer Community profiles... add **SmartBank Customer** to **Selected Members** > Save.

## Part E - guest access (security)
1. Setup > Digital Experiences > All Sites > Workspaces > Administration > **Pages** > guest user profile: no object permissions, no Apex class access.
2. Setup > Sharing Settings > **Secure guest user record access** = ON (default in new orgs).

## Part F - publish and test
1. Builder > **Publish** (top right) > Publish. Wait for the email "Your site is published".
2. Open site URL, log in as `aarav.sharma@<domain>` (doc 06). Tabs: Home, Open account, Statements, Cheques, Loans, Deposits, Cards, Bills, Notifications.
3. Shortcut without passwords: Setup > Users > (customer user) > **Log in to Experience as User** (needs "Allow login as" - ok for admins).
4. If the page says "You are not linked to a customer" the user has no Contact (doc 06). If a tab shows "Something went wrong... Ref: ..." the permission set or sharing set is missing (doc 13).
5. Add a footer text: "SmartBank is a simulation. No real money moves."
Next: doc 09.
