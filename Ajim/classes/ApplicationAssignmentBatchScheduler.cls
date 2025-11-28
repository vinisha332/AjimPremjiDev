global class ApplicationAssignmentBatchScheduler implements Schedulable {
    // Execute method required by Schedulable interface
    global void execute(SchedulableContext sc) {
        try {
            // Instantiate and execute the batch class with a batch size of 10
           if (!Test.isRunningTest()) {    Database.executeBatch(new FlushBatch(), 1);
                System.debug('ApplicationAssignmentBatch scheduled and executed successfully.');
            } 
        } catch (Exception e) {
            System.debug('Error scheduling ApplicationAssignmentBatch: ' + e.getMessage() + '\n' + e.getStackTraceString());
            // Optionally, log the error to a custom object or send a notification
        }
    }
}