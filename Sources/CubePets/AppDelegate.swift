import AppKit
import PetCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var petController: PetWindowController!
    private var menuController: StatusMenuController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        petController = PetWindowController()
        menuController = StatusMenuController(petController: petController)
        petController.window.orderFrontRegardless()
        petController.showInitialGreeting()
    }

    func applicationWillTerminate(_ notification: Notification) {
        petController?.stop()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if let petController, petController.isHiddenByUser {
            petController.setHidden(false)
        } else {
            petController?.window.orderFrontRegardless()
        }
        return false
    }
}
