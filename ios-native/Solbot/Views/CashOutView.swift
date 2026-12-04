import SwiftUI
import UIKit

struct CashOutView: View {
    @AppStorage("exchangeAddress") private var exchangeAddress = ""

    init() {}

    var body: some View {
        Screen(title: "Cash out") { feed in
            let live = feed.live
            if let live, live.isSetUp {
                let cash = feed.cashout?.ready == true ? feed.cashout : nil
                AvailableCard(live: live, cash: cash)
                if let cash { CashNowCard(cash: cash) }
                let profitSol = cash?.profitSol ?? live.withdrawableSol
                let profitUsd = cash?.profitUsd ?? live.withdrawableUsd
                CopyRow(
                    label: "Amount to send (SOL)",
                    value: Fmt.sol(profitSol),
                    hint: (profitUsd ?? 0) > 0
                        ? "Profit only; the money you put in stays in to keep trading."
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
    var cash: CashOutCheck?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Profit available to take out").font(.subheadline.weight(.medium)).foregroundStyle(Color.white.opacity(0.8))
            Text(Fmt.usd(cash?.profitUsd ?? live.withdrawableUsd))
                .font(.system(size: 44, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(Color.white)
            Text(cash.map { "Worth \(Fmt.usd($0.worth)) · put in \(Fmt.usd($0.putIn)) · \(live.armed ? "trading live" : "paused")" }
                 ?? "Wallet \(Fmt.usd(live.walletUsd)) · deposited \(Fmt.usd(live.deposit)) · \(live.armed ? "trading live" : "paused")")
                .font(.footnote.weight(.semibold)).foregroundStyle(Theme.mint)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.brand, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// "Cash out now?": what you'd lock in at today's prices, split into trading vs SOL's price, plus the SOL price at which
/// cashing out breaks even. Facts only; it never predicts SOL.
private struct CashNowCard: View {
    var cash: CashOutCheck

    var body: some View {
        let total = cash.total ?? 0
        Card(title: "Cash out now?", subtitle: "Live: SOL's price and your wallet, updated every 10 seconds") {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("SOL now").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    Text(Fmt.usd(cash.solUsd)).font(.title2.weight(.semibold)).monospacedDigit()
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Last 24 h").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    Text(Fmt.pct(cash.solChange24h)).font(.title3.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(Color.tone(cash.solChange24h))
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(total >= 0 ? "Cashing out now: \(Fmt.money(total)) profit" : "Cashing out now: \(Fmt.money(total)) loss")
                    .font(.headline).foregroundStyle(Color.tone(total))
                Text(verdict).font(.subheadline).fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.tone(total).opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(spacing: 8) {
                row("Money put in", Fmt.usd(cash.putIn))
                row((cash.openTrades ?? 0) > 0 ? "Worth now (incl. \(Fmt.int(cash.openTrades)) open)" : "Worth now", Fmt.usd(cash.worth))
                row("From trading", Fmt.money(cash.trading), tone: .tone(cash.trading))
                row("From SOL's price", Fmt.money(cash.solEffect), tone: .tone(cash.solEffect))
                row("Break-even SOL price", Fmt.usd(cash.breakevenSol))
                if let lo = cash.solLow24h, let hi = cash.solHigh24h {
                    row("SOL 24 h range", "\(Fmt.usd(lo)) – \(Fmt.usd(hi))")
                }
            }
            Text("What you'd lock in at today's prices, not a forecast: nobody can reliably predict SOL. \"From trading\" compares with simply holding the SOL you put in. Taking everything out stops the bot trading.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var verdict: String {
        let total = cash.total ?? 0, trading = cash.trading ?? 0, sol = cash.solEffect ?? 0
        let be = Fmt.usd(cash.breakevenSol)
        if total >= 0 {
            return "You'd take out more than you put in. You stay in profit while SOL is above \(be)."
        }
        if trading >= 0 {
            return "Trading is up \(Fmt.money(trading)), but SOL's price is down since you put money in (\(Fmt.money(sol))). Cashing out now turns that SOL drop into a real loss; you'd break even with SOL back at \(be)."
        }
        if sol >= 0 {
            return "SOL's price helped (\(Fmt.money(sol))), but trading is down \(Fmt.money(trading)). You'd break even with SOL at \(be)."
        }
        return "Both are down: trading \(Fmt.money(trading)) and SOL's price \(Fmt.money(sol)). You'd break even with SOL at \(be)."
    }

    @ViewBuilder
    private func row(_ label: String, _ value: String, tone: Color = .primary) -> some View {
        HStack {
            Text(label).font(.subheadline).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(tone)
        }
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
