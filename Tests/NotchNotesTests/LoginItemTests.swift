import Testing
@testable import NotchNotes

@Suite struct LoginItemTests {
    @Test(arguments: [
        ("/Applications/Notch Notes.app", true),
        ("/Users/sam/Applications/Notch Notes.app", true),
        ("/Volumes/Notch Notes/Notch Notes.app", false),
        ("/private/var/folders/ab/cd/T/AppTranslocation/1234/d/Notch Notes.app", false),
    ])
    func onlyAnInstalledAppCanOpenAtLogin(path: String, canOpen: Bool) {
        #expect(LoginItem.isLasting(path) == canOpen)
    }
}
