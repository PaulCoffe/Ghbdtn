import Foundation

public final class HotkeyTapTracker {
    private var isTargetModifierDown = false
    private var otherKeyPressedWhileDown = false
    private var tapTimestamps: [TimeInterval] = []

    public init() {}

    public func reset() {
        isTargetModifierDown = false
        otherKeyPressedWhileDown = false
        tapTimestamps.removeAll()
    }

    public func noteOtherKeyDown() {
        if isTargetModifierDown {
            otherKeyPressedWhileDown = true
        }
        tapTimestamps.removeAll()
    }

    /// Call on modifier flags change. Returns true when the configured 1x/2x/3x tap sequence completes.
    public func handleModifierChange(
        isTargetDown: Bool,
        hasOtherModifiers: Bool,
        tapCount: Int,
        tapWindowMs: Int,
        now: TimeInterval = Date().timeIntervalSinceReferenceDate
    ) -> Bool {
        if hasOtherModifiers {
            isTargetModifierDown = false
            otherKeyPressedWhileDown = true
            tapTimestamps.removeAll()
            return false
        }

        if isTargetDown && !isTargetModifierDown {
            isTargetModifierDown = true
            otherKeyPressedWhileDown = false
            return false
        }

        if !isTargetDown && isTargetModifierDown {
            let validTap = !otherKeyPressedWhileDown
            isTargetModifierDown = false
            otherKeyPressedWhileDown = false

            guard validTap else {
                tapTimestamps.removeAll()
                return false
            }

            let window = Double(tapWindowMs) / 1000.0
            tapTimestamps = tapTimestamps.filter { (now - $0) <= window }
            tapTimestamps.append(now)

            if tapTimestamps.count >= tapCount {
                tapTimestamps.removeAll()
                return true
            }
            return false
        }

        return false
    }
}
