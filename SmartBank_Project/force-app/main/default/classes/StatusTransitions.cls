/** Generic, bulk-safe status-transition guard used by the trigger handlers. */
public class StatusTransitions {

    public static void validate(List<SObject> newRecords, Map<Id, SObject> oldMap, String statusField, Map<String, Set<String>> allowed) {
        for (SObject rec : newRecords) {
            SObject old = oldMap.get(rec.Id);
            String newValue = (String) rec.get(statusField);
            String oldValue = (String) old.get(statusField);
            if (newValue == oldValue) {
                continue;
            }
            Set<String> permitted = allowed.get(oldValue);
            if (permitted == null || !permitted.contains(newValue)) {
                rec.addError('Status cannot change from "' + oldValue + '" to "' + newValue + '".');
            }
        }
    }

    public static Boolean changed(SObject rec, Map<Id, SObject> oldMap, String field) {
        return rec.get(field) != oldMap.get(rec.Id).get(field);
    }
}
