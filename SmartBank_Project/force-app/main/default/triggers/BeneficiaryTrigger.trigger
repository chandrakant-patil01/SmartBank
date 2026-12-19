trigger BeneficiaryTrigger on Beneficiary__c (before insert, before update) {
    if (Trigger.isInsert) {
        BeneficiaryTriggerHandler.beforeInsert(Trigger.new);
    } else {
        BeneficiaryTriggerHandler.beforeUpdate(Trigger.new, Trigger.oldMap);
    }
}
