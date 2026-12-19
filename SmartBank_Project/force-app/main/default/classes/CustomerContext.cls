/**
 * Resolves the Contact that belongs to the running Experience Cloud user.
 * Every customer-facing Apex entry point derives identity from here, never from client input.
 */
public with sharing class CustomerContext {
    @TestVisible private static Id contactIdOverride;

    public static Id currentContactId() {
        if (contactIdOverride != null) {
            return contactIdOverride;
        }
        List<User> users = [SELECT ContactId FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
        return users.isEmpty() ? null : users[0].ContactId;
    }

    public static Id requireContactId() {
        Id contactId = currentContactId();
        if (contactId == null) {
            throw new BankingException('Your customer profile could not be found. Please contact SmartBank support.');
        }
        return contactId;
    }
}
