import SwiftUI
import UIKit

struct CashOutView: View {
    @AppStorage("exchangeAddress") private var exchangeAddress = ""

    init() {}

    var body: some View {
        Screen(title: "Cash out") { feed in
            let live = feed.live
            if let live, live.isSetUp {
                LiveSummary(live: live)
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

private struct LiveSummary: View {
    var live: LiveAccount

    var body: some View {
        Card {
            HStack {
                Text("Live account").font(.headline)
                Spacer()
                Pill(text: live.armed ? "Live · real money" : "Off", color: live.armed ? .loss : .secondary)
            }
            HStack(spacing: 8) {
                StatTile(label: "Wallet value", value: Fmt.usd(live.walletUsd))
                StatTile(label: "Deposited", value: Fmt.usd(live.deposit))
            }
            StatTile(label: "Profit you can take out", value: Fmt.usd(live.withdrawableUsd),
                     tone: (live.withdrawableUsd ?? 0) > 0 ? .gain : .primary)
            Text("\(Fmt.int(live.trades)) real trades · \(Fmt.money(live.pnl)) closed P&L. You send funds yourself from Phantom; the bot never moves money out.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

private struct ExchangeField: View {
    @Binding var address: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Your exchange's SOL deposit address (Coinbase, Kraken…)").font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 12) {
                TextField("Paste it once; it stays on this phone", text: $address)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.body.monospaced())
                    .padding(10)
                    .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                CopyButton(value: address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil
                    : address.trimmingCharacters(in: .whitespacesAndNewlines), label: "exchange address")
            }
        }
        .padding(12)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct Steps: View {
    var body: some View {
        Card(title: "How to send it to your bank") {
            VStack(alignment: .leading, spacing: 8) {
                step(1, "Open Phantom on the bot wallet → Send → SOL.")
                step(2, "Paste your exchange address and the amount (copy buttons above). Choose the Solana network.")
                step(3, "Send a tiny test first, then the rest. It arrives in seconds.")
                step(4, "On the exchange: sell for USD, then withdraw to your bank (ACH is usually free, 1–3 days).")
            }
        }
    }
}

private struct SetupCard: View {
    var deposit: Double?

    var body: some View {
        Card(title: "Live trading isn't set up yet", subtitle: "Nothing real is traded. The paper account keeps running either way.") {
            VStack(alignment: .leading, spacing: 8) {
                step(1, "In Phantom, add a new account used only for the bot.")
                step(2, "Copy that account's private key (Settings → Manage Accounts → Show Private Key) and add it yourself in Supabase → Edge Functions → Secrets as SOLBOT_WALLET_KEY. Never paste it in a chat. The private key is not the wallet address.")
                step(3, "Send \(Fmt.usd(deposit ?? 10, digits: 0)) of SOL to that account's address.")
                step(4, "Tell Claude \"go live\". This screen then shows the wallet, the profit and the copy buttons.")
            }
        }
    }
}

@ViewBuilder
private func step(_ n: Int, _ text: String) -> some View {
    HStack(alignment: .top, spacing: 10) {
        Text("\(n)").font(.caption.weight(.bold)).frame(width: 22, height: 22)
            .background(Color.accentColor.opacity(0.15), in: Circle()).foregroundStyle(Color.accentColor)
        Text(text).font(.subheadline).fixedSize(horizontal: false, vertical: true)
    }
}
