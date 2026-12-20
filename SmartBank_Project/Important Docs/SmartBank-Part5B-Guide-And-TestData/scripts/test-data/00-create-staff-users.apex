// SmartBank - create 3 internal demo users (employee, manager, admin) and assign permission sets.
// Run in Execute Anonymous as a System Administrator.
// 1) CHANGE SUFFIX to something unique to your org (usernames are global across Salesforce), e.g. '.patil1'
String suffix = '.smartbank.demo';
String domain = 'yourname' + suffix;        // <-- edit 'yourname'
Id profileId = [SELECT Id FROM Profile WHERE Name IN ('Standard User', 'Minimum Access - Salesforce') ORDER BY Name DESC LIMIT 1].Id;
String myEmail = UserInfo.getUserEmail();   // notifications go to you

Map<String, String> psByUser = new Map<String, String>{
    'employee1' => 'SmartBank_Employee', 'manager1' => 'SmartBank_Manager', 'admin1' => 'SmartBank_Admin'
};
Map<String, String> names = new Map<String, String>{ 'employee1' => 'Asha Employee', 'manager1' => 'Manoj Manager', 'admin1' => 'Anil Admin' };
List<User> users = new List<User>();
for (String u : psByUser.keySet()) {
    String full = names.get(u);
    users.add(new User(
        Username = u + '@' + domain, Email = myEmail, FirstName = full.substringBefore(' '), LastName = full.substringAfter(' '),
        Alias = u.left(8), CommunityNickname = u + String.valueOf(Crypto.getRandomInteger()).right(5), ProfileId = profileId,
        TimeZoneSidKey = 'Asia/Kolkata', LocaleSidKey = 'en_IN', EmailEncodingKey = 'UTF-8', LanguageLocaleKey = 'en_US', IsActive = true));
}
insert users;
Map<String, Id> psIds = new Map<String, Id>();
for (PermissionSet p : [SELECT Id, Name FROM PermissionSet WHERE Name IN :psByUser.values()]) { psIds.put(p.Name, p.Id); }
List<PermissionSetAssignment> asg = new List<PermissionSetAssignment>();
for (User u : users) {
    String key = u.Username.substringBefore('@');
    asg.add(new PermissionSetAssignment(AssigneeId = u.Id, PermissionSetId = psIds.get(psByUser.get(key))));
}
insert asg;
for (User u : users) { System.debug('CREATED ' + u.Username + ' - set password: Setup > Users > ' + u.LastName + ' > Reset Password'); }
