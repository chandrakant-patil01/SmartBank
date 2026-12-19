public with sharing class CardController {

    public class CardView {
        @AuraEnabled public Id id;
        @AuraEnabled public String name;
        @AuraEnabled public String maskedNumber;
        @AuraEnabled public String status;
        @AuraEnabled public String expiry;
        @AuraEnabled public String accountMasked;
        @AuraEnabled public String blockReason;
    }

    @AuraEnabled
    public static List<CardView> getMyCards() {
        try {
            Id contactId = CustomerContext.requireContactId();
            List<CardView> out = new List<CardView>();
            for (Bank_Card__c c : [
                SELECT Id, Name, Card_Last4__c, Status__c, Expiry_Month_Year__c, Block_Reason__c, Bank_Account__r.Account_Number__c
                FROM Bank_Card__c WHERE Customer__c = :contactId WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 50
            ]) {
                CardView v = new CardView();
                v.id = c.Id;
                v.name = c.Name;
                v.maskedNumber = 'XXXX XXXX XXXX ' + c.Card_Last4__c;
                v.status = c.Status__c;
                v.expiry = c.Expiry_Month_Year__c;
                v.accountMasked = MaskingUtil.maskAccount(c.Bank_Account__r.Account_Number__c);
                v.blockReason = c.Block_Reason__c;
                out.add(v);
            }
            return out;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static Id requestCard(Id accountId) {
        try {
            return CardService.requestCard(CustomerContext.requireContactId(), accountId).Id;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static void activateCard(Id cardId) {
        try {
            CardService.activate(CustomerContext.requireContactId(), cardId);
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static void blockCard(Id cardId, String reason) {
        try {
            CardService.block(CustomerContext.requireContactId(), cardId, reason);
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }

    @AuraEnabled
    public static Id replaceCard(Id cardId, String reason) {
        try {
            return CardService.replace(CustomerContext.requireContactId(), cardId, reason).Id;
        } catch (Exception e) {
            throw ControllerSupport.wrap(e);
        }
    }
}
