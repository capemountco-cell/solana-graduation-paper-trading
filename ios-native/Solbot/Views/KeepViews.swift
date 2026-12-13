import SwiftUI

/// Home: "Set up one-tap Keep" (no PIN yet) or "Keep it" for the open real coin(s).
struct KeepCard: View {
    var openCount: Int
    var keepOn: Bool
    @State private var hasPin = PinStore.isSet
    @State private var showSetup = false
    @State private var busy = false
    @State private var note: String?

    var body: some View {
        if !hasPin {
            Button { showSetup = true } label: {
                HStack(spacing: 10) {
                    Image(systemName: "hand.raised.fill")
                    Text("Set up one-tap Keep").font(.system(size: 15, weight: .medium))
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 13))
                }
                .foregroundStyle(Theme.text)
                .padding(.horizontal, 16).frame(height: 52)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.border, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .sheet(isPresented: $showSetup) { PinSetupSheet { hasPin = PinStore.isSet } }
        } else if openCount > 0 {
            VStack(alignment: .leading, spacing: 8) {
                if keepOn {
                    Label("Kept: holding up to 3 h, stop and floors still on", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 14, weight: .medium)).foregroundStyle(Color.gain)
                } else {
                    Button {
                        Task { await keep() }
                    } label: {
                        HStack {
                            Image(systemName: "hand.raised.fill")
                            Text(busy ? "Telling the bot…" : (openCount == 1 ? "Keep this coin" : "Keep these coins"))
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .frame(maxWidth: .infinity).frame(height: 52)
                        .foregroundStyle(Color(hex: 0x1A1406))
                        .background(Color(hex: 0xF5C04A), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(busy)
                    Text("Holds up to 3 hours instead of 90 minutes, without the 25%-off-the-high sell. The -12% stop and profit floors still protect it.")
                        .font(.system(size: 12)).foregroundStyle(Theme.sub)
                }
                if let note { Text(note).font(.system(size: 12)).foregroundStyle(Theme.sub) }
            }
        }
    }

    private func keep() async {
        guard let pin = PinStore.read() else { hasPin = false; return }
        busy = true
        let r = await SolbotControl.send(pin: pin, action: "keep")
        busy = false
        if r.ok { note = "Done. The bot picks it up within a minute." }
        else if r.why == "Wrong PIN" { PinStore.clear(); hasPin = false; note = "That PIN no longer works. Set it up again." }
        else { note = r.why.isEmpty ? "Didn't go through. Try again." : r.why }
    }
}

/// Enter the PIN once; it is checked with the bot and saved in the Keychain.
struct PinSetupSheet: View {
    var onDone: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var pin = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("One-tap Keep").font(.system(size: 26, weight: .bold)).foregroundStyle(Theme.text)
            Text("Enter the same PIN you use in your other app. It's checked with the bot and saved on this phone only.")
                .font(.system(size: 14)).foregroundStyle(Theme.sub)
            SecureField("PIN", text: $pin)
                .keyboardType(.numberPad).textContentType(.password)
                .font(.system(size: 22, weight: .semibold)).foregroundStyle(Theme.text)
                .padding(.horizontal, 16).frame(height: 56)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            if let error { Text(error).font(.system(size: 13)).foregroundStyle(Color.loss) }
            Button {
                Task {
                    busy = true
                    let r = await SolbotControl.send(pin: pin, action: "check")
                    busy = false
                    if r.ok { PinStore.set(pin); onDone(); dismiss() }
                    else { error = r.why.isEmpty ? "Didn't go through. Try again." : r.why }
                }
            } label: {
                Text(busy ? "Checking…" : "Save PIN").font(.system(size: 16, weight: .semibold))
                    .frame(maxWidth: .infinity).frame(height: 52)
                    .foregroundStyle(Theme.onSelected)
                    .background(Theme.selected, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(busy || pin.isEmpty)
            Spacer()
        }
        .padding(24)
        .background(Theme.ground.ignoresSafeArea())
        .presentationDetents([.medium])
        .preferredColorScheme(.light)
    }
}
