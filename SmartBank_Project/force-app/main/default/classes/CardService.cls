/**
 * Simulated debit cards. Only the last four digits are stored; PAN, PIN and CVV never exist here.
 */
public without sharing class CardService {

    public static Bank_Card__c requestCard(Id customerId, Id accountId) {
        Integer owned = [SELECT COUNT() FROM Bank_Account__c WHERE Id = :accountId AND Customer__c = :customerId AND Status__c = 'Active'];
        if (owned == 0) {
            throw new BankingException('The selected account is not available.');
        }
        return createCard(customerId, accountId);
    }

    public static void activate(Id customerId, Id cardId) {
        Bank_Card__c card = ownedCard(customerId, cardId);
        if (card.Status__c != 'Issued') {
            throw new BankingException('Only an issued card can be activated.');
        }
        card.Status__c = 'Active';
        update card;
    }

    public static void block(Id customerId, Id cardId, String reason) {
        Bank_Card__c card = ownedCard(customerId, cardId);
        if (card.Status__c != 'Active' && card.Status__c != 'Issued') {
            throw new BankingException('This card cannot be blocked.');
        }
        card.Status__c = 'Blocked';
        card.Block_Reason__c = String.isBlank(reason) ? 'Blocked by customer' : reason.left(255);
        update card;
        AuditService.log('CARD_BLOCKED', 'Bank_Card__c', cardId, card.Block_Reason__c, 'Warning');
    }

    public static Bank_Card__c replace(Id customerId, Id cardId, String reason) {
        Bank_Card__c card = ownedCard(customerId, cardId);
        if (card.Status__c == 'Replaced') {
            throw new BankingException('This card has already been replaced.');
        }
        card.Status__c = 'Replaced';
        card.Block_Reason__c = String.isBlank(reason) ? 'Replacement requested' : reason.left(255);
        update card;
        return createCard(customerId, card.Bank_Account__c);
    }

    private static Bank_Card__c createCard(Id customerId, Id accountId) {
        Long n = Math.mod(Math.abs(Crypto.getRandomLong()), 10000L);
        String last4 = String.valueOf(n).leftPad(4, '0');
        Date expiry = Date.today().addYears(5);
        String mm = String.valueOf(expiry.month()).leftPad(2, '0');
        String yy = String.valueOf(expiry.year()).right(2);
        Bank_Card__c card = new Bank_Card__c(
            Customer__c = customerId,
            Bank_Account__c = accountId,
            Card_Last4__c = last4,
            Card_Type__c = 'Debit',
            Status__c = 'Requested',
            Expiry_Month_Year__c = mm + '/' + yy
        );
        insert card;
        StaffAlertService.notifyStaff('Debit card requested', 'A new debit card request is waiting to be issued.', card.Id, false);
        return card;
    }

    private static Bank_Card__c ownedCard(Id customerId, Id cardId) {
        List<Bank_Card__c> rows = [SELECT Id, Bank_Account__c, Status__c, Block_Reason__c FROM Bank_Card__c WHERE Id = :cardId AND Customer__c = :customerId FOR UPDATE];
        if (rows.isEmpty()) {
            throw new BankingException('The selected card is not available.');
        }
        return rows[0];
    }
}
