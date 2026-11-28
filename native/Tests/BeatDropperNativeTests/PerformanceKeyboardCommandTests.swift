import AppKit
import BeatDropperApplication
import Testing
@testable import BeatDropperNative

struct PerformanceKeyboardCommandTests {
    @Test
    func numberRowAndKeypadMapToHotCueSlots() {
        #expect(command(keyCode: 18) == .triggerHotCue(1))
        #expect(command(keyCode: 28) == .triggerHotCue(8))
        #expect(command(keyCode: 83) == .triggerHotCue(1))
        #expect(command(keyCode: 91) == .triggerHotCue(8))
    }

    @Test
    func modifiersMapSetAndClearWithoutStealingSystemCommands() {
        #expect(command(keyCode: 20, modifiers: .shift) == .setHotCue(3))
        #expect(command(keyCode: 20, modifiers: .option) == .clearHotCue(3))
        #expect(command(keyCode: 20, modifiers: [.shift, .option]) == nil)
        #expect(command(keyCode: 20, modifiers: .command) == nil)
        #expect(command(keyCode: 20, modifiers: .control) == nil)
    }

    @Test
    func performanceUtilityKeysMapWithoutModifiers() {
        #expect(command(characters: "t") == .tapBPM)
        #expect(command(characters: "[") == .seekPreview(-5))
        #expect(command(characters: "]") == .seekPreview(5))
        #expect(command(characters: "n") == .beatAlignedNext)
        #expect(command(characters: "t", modifiers: .command) == nil)
    }

    @Test
    @MainActor
    func focusPolicySuppressesCommandsWhileTypingOrPresentingASheet() {
        #expect(!PerformanceKeyboardFocusPolicy.shouldHandle(
            firstResponder: NSTextField(),
            hasAttachedSheet: false
        ))
        #expect(!PerformanceKeyboardFocusPolicy.shouldHandle(
            firstResponder: NSTextView(),
            hasAttachedSheet: false
        ))
        #expect(!PerformanceKeyboardFocusPolicy.shouldHandle(
            firstResponder: NSView(),
            hasAttachedSheet: true
        ))
        #expect(PerformanceKeyboardFocusPolicy.shouldHandle(
            firstResponder: NSView(),
            hasAttachedSheet: false
        ))
    }

    private func command(
        keyCode: UInt16 = 0,
        characters: String = "",
        modifiers: NSEvent.ModifierFlags = []
    ) -> DJPerformanceCommand? {
        PerformanceKeyboardCommandMapper.command(for: PerformanceKeyInput(
            keyCode: keyCode,
            charactersIgnoringModifiers: characters,
            modifiers: modifiers,
            isRepeat: false
        ))
    }
}
