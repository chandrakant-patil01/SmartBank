/** Records the outcome of asynchronous jobs in Async_Job_Log__c for monitoring (complements AsyncApexJob). */
public without sharing class AsyncJobLogger {
    public static void log(String jobType, Integer processed, Integer failed, String details, Id jobId) {
        insert new Async_Job_Log__c(
            Job_Type__c = jobType,
            Status__c = failed == 0 ? 'Success' : (failed >= processed && processed > 0 ? 'Failed' : 'Partial'),
            Records_Processed__c = processed,
            Records_Failed__c = failed,
            Details__c = details == null ? null : details.left(5000),
            Async_Job_Id__c = jobId == null ? null : String.valueOf(jobId),
            Run_At__c = System.now()
        );
    }
}
