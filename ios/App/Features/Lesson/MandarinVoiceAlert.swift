// SPDX-License-Identifier: MPL-2.0

import SwiftUI

extension View {
    /// Explains how to get a voice when speech found none.
    func mandarinVoiceAlert(isPresented: Binding<Bool>) -> some View {
        alert("Mandarin voice unavailable", isPresented: isPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("In Settings, open Accessibility > Spoken Content > Voices > Chinese (China mainland) and download a voice. Then try again.")
        }
    }
}
