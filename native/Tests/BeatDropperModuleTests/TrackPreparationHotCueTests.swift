import BeatDropperDomain
import BeatDropperLibrary
import Foundation
import Testing

struct TrackPreparationHotCueTests {
    @Test
    func legacyCuesDecodeIntoStablePerformanceSlots() throws {
        let json = """
        {
          "track": {"id":"legacy","title":"Legacy","durationSec":120,"format":"wav"},
          "filePath":"/tmp/legacy.wav",
          "missing":false,
          "addedAt":"2024-01-01T00:00:00Z",
          "updatedAt":"2024-01-01T00:00:00Z",
          "preparation": {
            "hotCues": [
              {"id":"a","kind":"intro","timeSec":4,"label":"Intro"},
              {"id":"b","kind":"drop","timeSec":32,"label":"Drop"}
            ]
          }
        }
        """

        let record = try JSONDecoder().decode(NativeTrackRecord.self, from: Data(json.utf8))

        #expect(record.preparation.hotCues.map(\.slotIndex) == [1, 2])
        #expect(record.preparation.hotCues.map(\.id) == ["a", "b"])
    }

    @Test
    func normalizationKeepsValidSlotsAndReassignsDuplicatesAndInvalidValues() {
        var preparation = TrackPreparation(hotCues: [
            TrackPreparationCue(id: "one", kind: .intro, timeSec: 1, label: "One", slotIndex: 4),
            TrackPreparationCue(id: "duplicate", kind: .drop, timeSec: 2, label: "Duplicate", slotIndex: 4),
            TrackPreparationCue(id: "invalid", kind: .outro, timeSec: 3, label: "Invalid", slotIndex: 99),
            TrackPreparationCue(id: "legacy", kind: .custom, timeSec: 4, label: "Legacy")
        ])

        preparation.normalizeHotCueSlots()

        #expect(preparation.hotCues.map(\.slotIndex) == [4, 1, 2, 3])
        #expect(Set(preparation.hotCues.compactMap(\.slotIndex)).count == 4)
    }

    @Test
    func overflowCuesRemainPreservedButUnslotted() {
        var preparation = TrackPreparation(hotCues: (0..<10).map { index in
            TrackPreparationCue(
                id: "cue-\(index)",
                kind: .custom,
                timeSec: Double(index),
                label: "Cue \(index)"
            )
        })

        preparation.normalizeHotCueSlots()

        #expect(preparation.hotCues.count == 10)
        #expect(preparation.hotCues.compactMap(\.slotIndex).count == performanceHotCueSlotCount)
        #expect(preparation.hotCues.filter { $0.slotIndex == nil }.count == 2)
    }

    @Test
    func slottedCueRoundTripsThroughCurrentLibrarySchema() throws {
        let original = NativeTrackRecord(
            track: Track(id: "current", title: "Current", durationSec: 90, format: .wav),
            filePath: "/tmp/current.wav",
            addedAt: "2024-01-01T00:00:00Z",
            updatedAt: "2024-01-01T00:00:00Z",
            preparation: TrackPreparation(hotCues: [
                TrackPreparationCue(kind: .breakdown, timeSec: 48, label: "Break", slotIndex: 6)
            ])
        )

        let decoded = try JSONDecoder().decode(
            NativeTrackRecord.self,
            from: JSONEncoder().encode(original)
        )

        #expect(decoded.preparation.hotCue(inSlot: 6)?.label == "Break")
        #expect(decoded.preparation.hotCue(inSlot: 6)?.timeSec == 48)
    }
}
