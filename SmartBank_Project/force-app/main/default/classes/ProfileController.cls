/** Identity of the logged-in portal user, shown behind the profile icon. */
public with sharing class ProfileController {

    public class ProfileView {
        @AuraEnabled public String name;
        @AuraEnabled public String email;
        @AuraEnabled public String username;
        @AuraEnabled public String initials;
    }

    @AuraEnabled(cacheable=true)
    public static ProfileView getMyProfile() {
        ProfileView v = new ProfileView();
        v.name = UserInfo.getName();
        v.email = UserInfo.getUserEmail();
        v.username = UserInfo.getUserName();
        try {
            Id contactId = CustomerContext.requireContactId();
            List<Contact> c = [SELECT Name FROM Contact WHERE Id = :contactId WITH USER_MODE LIMIT 1];
            if (!c.isEmpty() && String.isNotBlank(c[0].Name)) {
                v.name = c[0].Name;
            }
        } catch (Exception e) {
            // keep the user's own name
        }
        v.initials = initialsOf(v.name);
        return v;
    }

    @TestVisible
    private static String initialsOf(String fullName) {
        if (String.isBlank(fullName)) {
            return '?';
        }
        List<String> parts = fullName.trim().split('\\s+');
        String first = parts[0].left(1);
        String last = parts.size() > 1 ? parts[parts.size() - 1].left(1) : '';
        return (first + last).toUpperCase();
    }
}
