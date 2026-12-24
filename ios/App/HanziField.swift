// SPDX-License-Identifier: MPL-2.0

import SwiftUI
import UIKit

/// The Search text field. SwiftUI's `TextField` hides marked text, such as the Pinyin letters a Chinese
/// keyboard shows before the learner picks a Hanzi.
struct HanziField: UIViewRepresentable {
    @Binding var text: String
    /// True while `text` still holds marked text, which is not an answer yet.
    @Binding var isComposing: Bool
    @Binding var isEditing: Bool
    let onSubmit: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.placeholder = "Hanzi or pinyin"
        field.font = .preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = true
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        field.spellCheckingType = .no
        field.returnKeyType = .search
        field.accessibilityLabel = "Hanzi or pinyin"
        field.accessibilityIdentifier = "hanziQuery"
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.changed), for: .editingChanged)
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.parent = self
        // Only a new value from outside, such as Clear, may replace the text. The first marked letter can
        // arrive here before the query has caught up, and writing the old value back would end the composition.
        guard text != context.coordinator.query else { return }
        context.coordinator.query = text
        // Clearing empties the field even mid-composition.
        if field.text != text, field.markedTextRange == nil || text.isEmpty {
            field.text = text
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextField, context _: Context) -> CGSize? {
        CGSize(width: proposal.replacingUnspecifiedDimensions().width, height: max(44, uiView.intrinsicContentSize.height))
    }

    @MainActor
    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: HanziField
        /// The query as the field last received it.
        var query = ""

        init(_ parent: HanziField) {
            self.parent = parent
        }

        @objc func changed(_ field: UITextField) {
            let isComposing = field.markedTextRange != nil
            // Raise the flag before the text and drop it after, so marked letters never read as a query.
            if isComposing { parent.isComposing = true }
            parent.text = field.text ?? ""
            parent.isComposing = isComposing
        }

        func textFieldDidBeginEditing(_: UITextField) {
            parent.isEditing = true
        }

        func textFieldDidEndEditing(_ field: UITextField) {
            parent.isEditing = false
            // Leaving the field commits marked text without always reporting a change.
            if parent.isComposing { changed(field) }
        }

        func textFieldShouldReturn(_ field: UITextField) -> Bool {
            if field.markedTextRange == nil { parent.onSubmit() }
            return false
        }
    }
}
