import SwiftUI
import UIKit

struct CashOutView: View {
    @AppStorage("exchangeAddress") private var exchangeAddress = ""

    init() {}

    var body: some View {
        Screen(title: "Cash out") { feed in
            let live = feed.live
            if let live, live.isSetUp {
                AvailableCard(live: live)
                CopyRow(
                    label: "Amount to send (SOL)",
                    value: Fmt.sol(live.withdrawableSol),
                    hint: (live.withdrawableUsd ?? 0) > 0
                        ? "Profit only; your deposit stays in to keep trading."
                        : "No profit to take out yet."
                )
                CopyRow(label: "Bot wallet address (to find it in Phantom)", value: live.walletAddress)
                ExchangeField(address: $exchangeAddress)
                if (live.open ?? 0) > 0 {
                    Label("A trade is still open. Wait until it closes before sending, so the bot keeps enough SOL to sell.",
                          systemImage: "exclamationmark.triangle.fill")
                        .font(.caption.weight(.medium)).foregroundStyle(Color.loss)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Steps()
            } else {
                SetupCard(deposit: live?.deposit)
                ExchangeField(address: $exchangeAddress)
            }
        }
    }
}

private struct AvailableCard: View {
    var live: LiveAccount

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Available to take out").font(.subheadline.weight(.medium)).foregroundStyle(Color.white.opacity(0.8))
            Text(Fmt.usd(live.withdrawableUsd))
                .font(.system(size: 44, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(Color.white)
            Text("Wallet \(Fmt.usd(live.walletUsd)) · deposited \(Fmt.usd(live.deposit)) · \(live.armed ? "trading live" : "paused")")
                .font(.footnote.weight(.semibold)).foregroundStyle(Theme.mint)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.brand, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

private struct ExchangeField: View {
    @Binding var address: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Your exchange's SOL deposit address (Coinbase, Kraken…)").font(.caption.weight(.medium)).foregroundStyle(.secondary)
            HStack(spacing: 12) {
                TextField("Paste it once; it stays on this phone", text: $address)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.body.monospaced())
                    .padding(10)
                    .background(Theme.chip, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                CopyButton(value: address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil
                    : address.trimmingCharacters(in: .whitespacesAndNewlines), label: "exchange address")
            }
        }
        .padding(14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct Steps: View {
    var body: some View {
        Card(title: "Send it to your bank") {
            VStack(alignment: .leading, spacing: 10) {
                step(1, "Open Phantom on the bot wallet → Send → SOL.")
                step(2, "Paste your exchange address and the amount (copy buttons above). Choose the Solana network.")
                step(3, "Send a tiny test first, then the rest. It arrives in seconds.")
                step(4, "On the exchange: sell for USD, then withdraw to your bank (ACH is usually free, 1–3 days).")
            }
            Text("The bot never moves money out; you send it yourself.").font(.caption).foregroundStyle(.secondary)
        }
    }
}

private struct SetupCard: View {
    var deposit: Double?

    var body: some View {
        Card(title: "Real money isn't set up", subtitle: "The practice account keeps running either way.") {
            VStack(alignment: .leading, spacing: 10) {
                step(1, "In Phantom, add a new account used only for the bot.")
                step(2, "Copy that account's private key (Settings → Manage Accounts → Show Private Key) and add it yourself in Supabase → Edge Functions → Secrets as SOLBOT_WALLET_KEY. Never paste it in a chat. The private key is not the wallet address.")
                step(3, "Send \(Fmt.usd(deposit ?? 10, digits: 0)) of SOL to that account's address.")
                step(4, "Tell Claude \"go live\".")
            }
        }
    }
}

@ViewBuilder
private func step(_ n: Int, _ text: String) -> some View {
    HStack(alignment: .top, spacing: 10) {
        Text("\(n)").font(.caption.weight(.bold)).frame(width: 24, height: 24)
            .background(Color.gain.opacity(0.15), in: Circle()).foregroundStyle(Theme.brand)
        Text(text).font(.subheadline).fixedSize(horizontal: false, vertical: true)
    }
}
