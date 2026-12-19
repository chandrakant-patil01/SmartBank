/**
 * Generates unique 12-digit demo account numbers: '5601' + 8 random digits.
 * Uniqueness is guaranteed by the unique index on Bank_Account__c.Account_Number__c;
 * this service avoids collisions up-front with one bulk lookup.
 */
public without sharing class AccountNumberService {
    private static final String PREFIX = '5601';

    public static List<String> generate(Integer count) {
        List<String> result = new List<String>();
        if (count == null || count <= 0) {
            return result;
        }
        Set<String> used = new Set<String>();
        Integer attempts = 0;
        while (result.size() < count && attempts < 5) {
            attempts++;
            Set<String> candidates = new Set<String>();
            while (candidates.size() < (count - result.size()) + 3) {
                candidates.add(candidate());
            }
            for (Bank_Account__c existing : [SELECT Account_Number__c FROM Bank_Account__c WHERE Account_Number__c IN :candidates]) {
                candidates.remove(existing.Account_Number__c);
            }
            for (String c : candidates) {
                if (result.size() < count && !used.contains(c)) {
                    used.add(c);
                    result.add(c);
                }
            }
        }
        if (result.size() < count) {
            throw new BankingException('Unable to allocate account numbers. Please retry.');
        }
        return result;
    }

    private static String candidate() {
        Long n = Math.mod(Math.abs(Crypto.getRandomLong()), 90000000L) + 10000000L;
        return PREFIX + String.valueOf(n);
    }
}
