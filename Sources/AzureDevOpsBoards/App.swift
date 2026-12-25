import SwiftUI
import AppKit

// MARK: - App Delegate for Window Activation
@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    var activationTimer: Timer?
    var attempts = 0
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Set activation policy to show in dock
        NSApp.setActivationPolicy(.regular)
        
        // Wait for window to be created, then activate
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.activateWindow()
            
            // Set up timer for a few attempts
            self?.activationTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
                guard let self = self else { return }
                Task { @MainActor in
                    self.attempts += 1
                    self.activateWindow()
                    
                    if self.attempts >= 5 {
                        self.activationTimer?.invalidate()
                        self.activationTimer = nil
                    }
                }
            }
        }
    }
    
    func applicationDidBecomeActive(_ notification: Notification) {
        activateWindow()
    }
    
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        activateWindow()
        return true
    }
    
    private func activateWindow() {
        // Activate the application
        NSApp.activate(ignoringOtherApps: true)
        
        // Only activate windows with content (not system/utility windows)
        for window in NSApp.windows {
            // Skip windows without titles or that are sheets/panels
            if !window.title.isEmpty && window.isVisible {
                window.makeKeyAndOrderFront(nil)
                window.makeKey()
                window.orderFrontRegardless()
                window.makeFirstResponder(window.contentView)
            }
        }
        
        // Also try the main window
        if let mainWindow = NSApp.mainWindow, !mainWindow.title.isEmpty {
            mainWindow.makeKeyAndOrderFront(nil)
            mainWindow.makeKey()
            mainWindow.orderFrontRegardless()
            mainWindow.makeFirstResponder(mainWindow.contentView)
        }
    }
}

@main
struct AzureDevOpsBoardsApp: App {
    // Use the app delegate to handle activation
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        WindowGroup {
            // Switch between testing view and production view
            // Use TextFieldTestingView() for testing different text field implementations
            // Use ContentView() for the production Azure DevOps Boards app
            ContentView()
                .onAppear {
                    // Additional activation when view appears
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        NSApp.activate(ignoringOtherApps: true)
                        if let window = NSApp.windows.first {
                            window.makeKeyAndOrderFront(nil)
                        }
                    }
                }
        }
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.unified)
        .commands {
            // Add standard commands to help with focus
            CommandGroup(replacing: .newItem) {}
        }
        
        Settings {
            SettingsView()
        }
    }
}
