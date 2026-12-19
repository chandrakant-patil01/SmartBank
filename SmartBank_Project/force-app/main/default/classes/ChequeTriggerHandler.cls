public without sharing class ChequeTriggerHandler {

    private static final Map<String, Set<String>> ALLOWED = new Map<String, Set<String>>{
        'Requested' => new Set<String>{ 'Issued', 'Cancelled' },
        'Issued' => new Set<String>{ 'Deposited', 'Stopped', 'Cancelled' },
        'Deposited' => new Set<String>{ 'Under Clearing', 'Stopped' },
        'Under Clearing' => new Set<String>{ 'Cleared', 'Bounced' }
    };

    public static void beforeUpdate(List<Cheque__c> newList, Map<Id, Cheque__c> oldMap) {
        StatusTransitions.validate(newList, oldMap, 'Status__c', ALLOWED);
        for (Cheque__c c : newList) {
            if (c.Status__c == 'Cleared' && oldMap.get(c.Id).Status__c != 'Cleared' && c.Clearing_Transaction__c == null) {
                c.Status__c.addError('A cheque can only be cleared through the clearing service (no clearing transaction linked).');
            }
        }
    }
}
