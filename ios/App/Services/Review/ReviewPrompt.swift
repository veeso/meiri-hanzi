// SPDX-License-Identifier: MPL-2.0

/// The one review decision of an app launch, shared by every scene.
@MainActor
enum ReviewPrompt {
    /// Holds the encoded `ReviewState`.
    static let key = "reviewState"

    private static var claimed = false

    /// True only the first time it is called in this process.
    static func claimLaunch() -> Bool {
        defer { claimed = true }
        return !claimed
    }
}
