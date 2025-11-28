global class Apfs_AzureFileRetrieverScheduler implements Schedulable {
    
    global void execute(SchedulableContext sc) {
        // Instantiate and execute the batch class
        Apfs_AzureFileRetrieverBatch batch = new Apfs_AzureFileRetrieverBatch();
        Database.executeBatch(batch, 50); // Batch size of 50 to manage governor limits
    }
    
    // Method to schedule the job to run daily at 1 AM
    global static String scheduleDaily() {
        // Cron expression for 1 AM daily: Seconds, Minutes, Hours, Day_of_month, Month, Day_of_week, Year
        String cronExp = '0 0 1 * * ?';
        String jobName = 'Apfs_AzureFileRetrieverBatch_Daily_1AM';
        
        // Schedule the job
        return System.schedule(jobName, cronExp, new Apfs_AzureFileRetrieverScheduler());
    }
}