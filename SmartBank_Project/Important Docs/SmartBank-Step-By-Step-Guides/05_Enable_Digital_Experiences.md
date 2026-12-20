# 05 - Enable Digital Experiences (Experience Cloud)

1. Setup > Quick Find `Digital Experiences` > **Settings**.
2. Tick **Enable Digital Experiences**.
3. **Domain Name:** type something unique, e.g. `smartbank-demo` (the page appends the Salesforce sites domain). Click **Check Availability**, then **Save**. Confirm the warning (it cannot be changed easily later).
4. After saving, the left menu shows **All Sites** and **Settings**. Under Settings also tick (if offered):
   - **Allow using standard external profiles for self-registration and user creation** - leave OFF (we use our own profile).
5. Check licences again (Company Information > User Licenses): **Customer Community** rows should now appear.
6. Setup > Quick Find `Sharing Settings`:
   - **Organization-Wide Defaults > Edit**. Find **External Sharing Model**.
   - Set **Account** and **Contact** external access to **Private** (Default Internal can stay Public Read/Write). Save. (This may take a few minutes to recalculate - wait for the confirmation email/banner.)
7. Setup > Quick Find `Deliverability` > **Deliverability** > Access level **All email** > Save (needed for notification emails and welcome emails).

Next: doc 06 (portal users).
