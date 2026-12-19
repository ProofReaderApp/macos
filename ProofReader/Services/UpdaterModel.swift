//
//  UpdaterModel.swift
//  ProofReader
//
//  Created by Михайло Грошевий on 19/12/2026.
//

import AppKit
import Combine
import Sparkle

@Observable
final class UpdaterModel: NSObject, SPUUpdaterDelegate, SPUStandardUserDriverDelegate {

    private(set) var canCheckForUpdates = false
    private(set) var isUpdateAvailable = false

    var automaticallyChecksForUpdates: Bool {
        didSet { controller.updater.automaticallyChecksForUpdates = automaticallyChecksForUpdates }
    }

    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""

    @ObservationIgnored private var controller: SPUStandardUpdaterController!
    @ObservationIgnored private var cancellable: AnyCancellable?
    @ObservationIgnored private var didRestoreUpdateIndicator = false

    init(startingUpdater: Bool = true) {
        automaticallyChecksForUpdates = false
        super.init()

        controller = SPUStandardUpdaterController(startingUpdater: startingUpdater, updaterDelegate: self, userDriverDelegate: self)
        automaticallyChecksForUpdates = controller.updater.automaticallyChecksForUpdates
        cancellable = controller.updater.publisher(for: \.canCheckForUpdates)
            .sink { [weak self] canCheck in
                self?.canCheckForUpdates = canCheck
            }
    }

    func checkForUpdates() {
        // ProofReader is a menu bar app that is not active while its popover is open, so Sparkle's
        // window would open behind other apps' windows. Activate first so it comes to the front.
        NSApp.activate()
        controller.checkForUpdates(nil)
    }

    // MARK: - SPUUpdaterDelegate

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        isUpdateAvailable = true
    }

    func updaterDidNotFindUpdate(_ updater: SPUUpdater) {
        isUpdateAvailable = false
    }

    /// `isUpdateAvailable` does not survive a restart, and the next scheduled check may be up to a day away.
    /// Sparkle calls this at launch only when no check is due now (when one is due it runs it, which sets the
    /// button itself), so quietly fetch the appcast here once to bring the button back for a pending update.
    /// It is deferred because Sparkle ignores the request while it is still finishing its own launch scheduling.
    func updater(_ updater: SPUUpdater, willScheduleUpdateCheckAfterDelay delay: TimeInterval) {
        guard !didRestoreUpdateIndicator else { return }
        didRestoreUpdateIndicator = true
        DispatchQueue.main.async {
            updater.checkForUpdateInformation()
        }
    }

    func updater(_ updater: SPUUpdater, userDidMake choice: SPUUserUpdateChoice, forUpdate updateItem: SUAppcastItem, state: SPUUserUpdateState) {
        if choice == .skip {
            isUpdateAvailable = false
        }
    }

    // MARK: - SPUStandardUserDriverDelegate

    var supportsGentleScheduledUpdateReminders: Bool {
        return true
    }

    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool {
        // Right after launch Sparkle may show the update window itself; later checks only show the button.
        return immediateFocus
    }
}
