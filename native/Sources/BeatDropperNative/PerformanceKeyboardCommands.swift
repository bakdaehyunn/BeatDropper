import AppKit
import BeatDropperApplication
import Foundation

enum DJPerformanceCommand: Equatable {
    case triggerHotCue(Int)
    case setHotCue(Int)
    case clearHotCue(Int)
    case tapBPM
    case seekPreview(TimeInterval)
    case beatAlignedNext
}

struct PerformanceKeyInput {
    var keyCode: UInt16
    var charactersIgnoringModifiers: String
    var modifiers: NSEvent.ModifierFlags
    var isRepeat: Bool
}

enum PerformanceKeyboardCommandMapper {
    static func command(for input: PerformanceKeyInput) -> DJPerformanceCommand? {
        let modifiers = input.modifiers.intersection(.deviceIndependentFlagsMask)
        guard !modifiers.contains(.command), !modifiers.contains(.control) else { return nil }

        if let slot = hotCueSlot(forKeyCode: input.keyCode) {
            let isShifted = modifiers.contains(.shift)
            let isOptioned = modifiers.contains(.option)
            guard !(isShifted && isOptioned) else { return nil }
            if isOptioned { return .clearHotCue(slot) }
            if isShifted { return .setHotCue(slot) }
            return .triggerHotCue(slot)
        }

        guard !modifiers.contains(.option), !modifiers.contains(.shift) else { return nil }
        return switch input.charactersIgnoringModifiers.lowercased() {
        case "t": .tapBPM
        case "[": .seekPreview(-5)
        case "]": .seekPreview(5)
        case "n": .beatAlignedNext
        default: nil
        }
    }

    private static func hotCueSlot(forKeyCode keyCode: UInt16) -> Int? {
        switch keyCode {
        case 18, 83: 1
        case 19, 84: 2
        case 20, 85: 3
        case 21, 86: 4
        case 23, 87: 5
        case 22, 88: 6
        case 26, 89: 7
        case 28, 91: 8
        default: nil
        }
    }
}

enum PerformanceKeyboardFocusPolicy {
    static func shouldHandle(firstResponder: NSResponder?, hasAttachedSheet: Bool) -> Bool {
        guard !hasAttachedSheet else { return false }
        guard let firstResponder else { return true }
        return !(firstResponder is NSTextView) && !(firstResponder is NSTextField)
    }
}

@MainActor
final class PerformanceCommandRouter {
    private let navigation: AppNavigation
    private let creative: CreativeFeature
    private weak var creativeActions: (any CreativeFeatureActionHandling)?
    private weak var playingActions: (any PlayingFeatureActionHandling)?

    init(
        navigation: AppNavigation,
        creative: CreativeFeature,
        creativeActions: any CreativeFeatureActionHandling,
        playingActions: any PlayingFeatureActionHandling
    ) {
        self.navigation = navigation
        self.creative = creative
        self.creativeActions = creativeActions
        self.playingActions = playingActions
    }

    var isActive: Bool {
        navigation.workspaceMode == .creative && creative.workspaceMode == .perform
    }

    @discardableResult
    func dispatch(_ command: DJPerformanceCommand) -> Bool {
        guard isActive else { return false }
        switch command {
        case .triggerHotCue(let slot):
            creativeActions?.triggerCreativeHotCue(slotIndex: slot)
        case .setHotCue(let slot):
            creativeActions?.setCreativeHotCue(slotIndex: slot)
        case .clearHotCue(let slot):
            creativeActions?.clearCreativeHotCue(slotIndex: slot)
        case .tapBPM:
            creativeActions?.tapBPMForCreativeTrack()
        case .seekPreview(let deltaSec):
            creativeActions?.seekCreativePreview(by: deltaSec)
        case .beatAlignedNext:
            playingActions?.playNextTrack()
        }
        return true
    }
}

@MainActor
final class PerformanceKeyboardMonitor: ObservableObject {
    private let router: PerformanceCommandRouter
    private var eventMonitor: Any?

    init(router: PerformanceCommandRouter) {
        self.router = router
    }

    func start() {
        guard eventMonitor == nil else { return }
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            return self.handle(event)
        }
    }

    func stop() {
        guard let eventMonitor else { return }
        NSEvent.removeMonitor(eventMonitor)
        self.eventMonitor = nil
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
        guard PerformanceKeyboardFocusPolicy.shouldHandle(
            firstResponder: NSApp.keyWindow?.firstResponder,
            hasAttachedSheet: NSApp.keyWindow?.attachedSheet != nil
        ) else { return event }
        let input = PerformanceKeyInput(
            keyCode: event.keyCode,
            charactersIgnoringModifiers: event.charactersIgnoringModifiers ?? "",
            modifiers: event.modifierFlags,
            isRepeat: event.isARepeat
        )
        guard let command = PerformanceKeyboardCommandMapper.command(for: input) else { return event }
        if input.isRepeat, case .seekPreview = command {
            return router.dispatch(command) ? nil : event
        }
        guard !input.isRepeat else { return router.isActive ? nil : event }
        return router.dispatch(command) ? nil : event
    }

}
