// SmartBank - enable the 5 demo customers as Experience Cloud users and assign SmartBank_Customer.
// Prerequisites (see guide): profile "SmartBank Customer" exists, the Experience site exists and has this profile as a member,
// the owner of Account "SmartBank Customers" has a Role, Digital Experiences enabled.
// 1) edit 'yourname' so usernames are globally unique.
String domain = 'yourname.smartbank.demo';
Profile prof = [SELECT Id FROM Profile WHERE Name = 'SmartBank Customer' LIMIT 1];
PermissionSet ps = [SELECT Id FROM PermissionSet WHERE Name = 'SmartBank_Customer' LIMIT 1];
List<Contact> cons = [SELECT Id, FirstName, LastName, Email FROM Contact WHERE Account.Name = 'SmartBank Customers' AND Email LIKE '%@example.com'
                      AND Id NOT IN (SELECT ContactId FROM User WHERE ContactId != null)];
List<User> users = new List<User>();
for (Contact c : cons) {
    String local = c.Email.substringBefore('@');
    users.add(new User(
        Username = local + '@' + domain, Email = UserInfo.getUserEmail(), FirstName = c.FirstName, LastName = c.LastName,
        Alias = local.left(8), CommunityNickname = local + String.valueOf(Crypto.getRandomInteger()).right(5), ContactId = c.Id,
        ProfileId = prof.Id, TimeZoneSidKey = 'Asia/Kolkata', LocaleSidKey = 'en_IN', EmailEncodingKey = 'UTF-8', LanguageLocaleKey = 'en_US', IsActive = true));
}
Database.SaveResult[] res = Database.insert(users, false);
List<PermissionSetAssignment> asg = new List<PermissionSetAssignment>();
for (Integer i = 0; i < res.size(); i++) {
    if (res[i].isSuccess()) { asg.add(new PermissionSetAssignment(AssigneeId = users[i].Id, PermissionSetId = ps.Id)); System.debug('CREATED ' + users[i].Username); }
    else { System.debug(LoggingLevel.ERROR, 'FAILED ' + users[i].Username + ': ' + res[i].getErrors()[0].getMessage()); }
}
insert asg;
System.debug('Now set each password: Setup > Users > (user) > Reset Password, or use the welcome email (sent to YOUR email).');
