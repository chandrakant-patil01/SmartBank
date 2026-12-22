@IsTest
private class ProfileControllerTest {
    @IsTest
    static void initialsAreBuilt() {
        System.assertEquals('AS', ProfileController.initialsOf('Aarav Kumar Sharma'));
        System.assertEquals('P', ProfileController.initialsOf('priya'));
        System.assertEquals('?', ProfileController.initialsOf(null));
    }

    @IsTest
    static void profileReturnsCurrentUser() {
        ProfileController.ProfileView v = ProfileController.getMyProfile();
        System.assertEquals(UserInfo.getUserEmail(), v.email);
        System.assert(String.isNotBlank(v.initials));
    }
}
