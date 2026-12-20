# 09 - Schedulers, policy values and optional Flows

## Part A - schedule the background jobs
1. Developer Console > Debug > **Open Execute Anonymous Window**.
2. Run:
       DailyBankingScheduler.scheduleDaily();
       MonthlyBankingScheduler.scheduleMonthly();
   Untick "Open Log" if you wish. Run it once only (running twice creates duplicate schedules).
3. Check: Setup > Quick Find `Scheduled Jobs` > **Scheduled Jobs**: two SmartBank jobs listed.
4. Test a batch immediately without waiting: Developer Console > Execute Anonymous:
       Database.executeBatch(new LoanDueBatch());   // class names: see Setup > Apex Classes (search "Batch")
   Then Setup > **Apex Jobs** shows Completed. Results appear in the **Async Job Logs** tab (SmartBank app).
   (If the class name differs, open the Scheduler class to see which batches it starts.)

## Part B - policy values (limits and charges)
Setup > Quick Find `Custom Metadata Types` > **Banking Policy** > **Manage Records**. 20 records: transaction limits, charges, FD/RD rates, dormancy days, manager-approval loan amount (INR 500,000), cooling-off hours for new beneficiaries. Click **Edit** to change a value and Save. Loan rates and loan min/max (12/8.5/9/10 %, INR 10,000 to 50,00,000) are defaults in code (BankingPolicyService); to override add records named `LOAN_RATE_PERSONAL`, `LOAN_RATE_HOME`, `LOAN_RATE_EDUCATION`, `LOAN_RATE_VEHICLE`, `LOAN_MIN_AMOUNT`, `LOAN_MAX_AMOUNT` (same fields as the others).

## Part C - optional Flows (skip if short of time)
Deploy: `sf project deploy start --source-dir optional-flows`. Or build in the UI:
1. Setup > **Flows** > **New Flow** > **Record-Triggered Flow**.
2. Flow 1 "Fraud case priority": Object **Case**, trigger **A record is created**, **Fast Field Updates** (before save). Entry condition: Formula `CONTAINS(LOWER({!$Record.Subject}),"fraud") || CONTAINS(LOWER({!$Record.Subject}),"unauthorized")`. Add **Update Triggering Record** element: Priority = High. Save as `SmartBank Case Flag Fraud Priority`, **Activate**.
3. Flow 2 "KYC received": Object **KYC Document**, created, **Actions and Related Records**. Add **Action** > search "Queue SmartBank Notification". Inputs: Customer (Contact Id) = {!$Record.Customer__c}; Subject = `We received your KYC document`; Body = `Our team will review it shortly.`; Delivery key = `KYC-RECEIVED:` & {!$Record.Id}. Save, Activate.
Test: create a Case with subject "Unauthorized transaction" > Priority becomes High.

## Part D - email deliverability
Setup > Deliverability > Access level **All email** (done in doc 05).
Next: doc 10.
