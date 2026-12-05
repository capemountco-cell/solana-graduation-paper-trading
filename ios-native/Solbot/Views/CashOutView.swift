import SwiftUI
import UIKit

/// Cash out (Ember layout): "Cash out now?", the profit card with the lock-in breakdown, SOL / wallet tiles,
/// copy fields for the amount and addresses, then the steps to the bank.
struct CashOutView: View {
    @AppStorage("exchangeAddress") private var exchangeAddress = ""
    @EnvironmentObject private var store: FeedStore
    @State private var showAddFunds = false

    init() {}

    var body: some View {
        Screen {
            EmberHeader(icon: "arrow.up", crumb: "Cash out", title: "Cash out", grey: "now?") {
                if let live = store.feed?.live, live.isSetUp {
                    DotLabel(text: live.armed ? "trading live" : "paused", color: live.armed ? Color.gain : .orange)
                }
            }
        } content: { feed in
            let live = feed.live
            if let live, live.isSetUp {
                let cash = feed.cashout?.ready == true ? feed.cashout : nil
                ProfitCard(live: live, cash: cash)
                HStack(spacing: 10) {
                    BigStat(label: "SOL now", value: Fmt.usd(cash?.solUsd ?? live.solUsd),
                            note: cash?.solChange24h.map { "\(Fmt.pct($0)) · 24 h" })
                    WalletTile(live: live, cash: cash)
                }
                let profitSol = cash?.profitSol ?? live.withdrawableSol
                let profitUsd = cash?.profitUsd ?? live.withdrawableUsd
                CopyRow(
                    label: "Amount to send (SOL)",
                    value: Fmt.sol(profitSol),
                    hint: (profitUsd ?? 0) > 0
                        ? "Profit only; the money you put in stays in to keep trading."
                        : "No profit to take out yet."
                )
                ExchangeField(address: $exchangeAddress)
                CopyRow(label: "Bot wallet address", value: live.walletAddress, hint: "To find it in Phantom, or to add funds.")
                if (live.open ?? 0) > 0 {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color.loss)
                        Text("A trade is still open. Wait until it closes before sending, so the bot keeps enough SOL to sell.")
                            .font(.footnote).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .emberSurface(radius: 14, fill: Color.loss.opacity(0.08), stroke: Color.loss.opacity(0.3))
                }
                Steps()
                Button { showAddFunds = true } label: {
                    Text("Add funds").font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.text)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .emberSurface(radius: 14)
                }
                .buttonStyle(.plain)
            } else {
                SetupCard(deposit: live?.deposit)
                ExchangeField(address: $exchangeAddress)
            }
        }
        .sheet(isPresented: $showAddFunds) { AddFundsSheet(live: store.feed?.live) }
    }
}

/// "Profit to take out $0.00 / −$30.03 if you take it all now", then put in / worth / trading / SOL / break-even rows.
private struct ProfitCard: View {
    var live: LiveAccount
    var cash: CashOutCheck?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Profit to take out").font(.subheadline).foregroundStyle(Theme.sub)
            Text(Fmt.usd(cash?.profitUsd ?? live.withdrawableUsd))
                .font(.system(size: 38, weight: .semibold)).tracking(-0.8).monospacedDigit().foregroundStyle(Theme.text)
                .padding(.top, 6)
            if let total = cash?.total {
                (Text(Fmt.money(total)).foregroundColor(Color.tone(total)) + Text(" if you take it all now").foregroundColor(Theme.muted))
                    .font(.system(size: 12, design: .monospaced)).monospacedDigit().padding(.top, 6)
            }
            if let cash {
                VStack(spacing: 0) {
                    row("Put in", Fmt.usd(cash.putIn))
                    row((cash.openTrades ?? 0) > 0 ? "Worth now (incl. \(Fmt.int(cash.openTrades)) open)" : "Worth now", Fmt.usd(cash.worth))
                    row("From trading", Fmt.money(cash.trading), tone: .tone(cash.trading))
                    row("From SOL's price", Fmt.money(cash.solEffect), tone: .tone(cash.solEffect))
                    row("Break-even SOL", Fmt.usd(cash.breakevenSol))
                    if let lo = cash.solLow24h, let hi = cash.solHigh24h {
                        row("SOL 24 h range", "\(Fmt.usd(lo)) – \(Fmt.usd(hi))")
                    }
                }
                .padding(.top, 10)
                Text(verdict(cash)).font(.footnote).foregroundStyle(Theme.sub)
                    .fixedSize(horizontal: false, vertical: true).padding(.top, 10)
            } else {
                Mono("Wallet \(Fmt.usd(live.walletUsd)) · deposited \(Fmt.usd(live.deposit))").padding(.top, 6)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .emberSurface()
    }

    private func verdict(_ cash: CashOutCheck) -> String {
        let total = cash.total ?? 0, trading = cash.trading ?? 0, sol = cash.solEffect ?? 0
        let be = Fmt.usd(cash.breakevenSol)
        if total >= 0 { return "You'd take out more than you put in. You stay in profit while SOL is above \(be)." }
        if trading >= 0 { return "Trading is up \(Fmt.money(trading)), but SOL's price is down since you put money in (\(Fmt.money(sol))). You'd break even with SOL back at \(be)." }
        if sol >= 0 { return "SOL's price helped (\(Fmt.money(sol))), but trading is down \(Fmt.money(trading)). You'd break even with SOL at \(be)." }
        return "Both are down: trading \(Fmt.money(trading)) and SOL's price \(Fmt.money(sol)). You'd break even with SOL at \(be). Not a forecast: nobody can reliably predict SOL."
    }

    private func row(_ label: String, _ value: String, tone: Color = Theme.text) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(Theme.line).frame(height: 1)
            HStack {
                Text(label).font(.subheadline).foregroundStyle(Theme.muted)
                Spacer()
                Text(value).font(.system(size: 13, design: .monospaced)).monospacedDigit().foregroundStyle(tone)
            }
            .padding(.vertical, 9)
        }
    }
}

/// "Bot wallet 0.70 SOL · 7xKp…9fQa"
private struct WalletTile: View {
    var live: LiveAccount
    var cash: CashOutCheck?
    var body: some View {
        let price = cash?.solUsd ?? live.solUsd
        let sol: String = {
            guard let w = live.walletUsd, let p = price, p > 0 else { return Fmt.dash }
            return String(format: "%.2f SOL", w / p)
        }()
        BigStat(label: "Bot wallet", value: sol, note: short(live.walletAddress))
    }
    private func short(_ a: String?) -> String? {
        guard let a, a.count > 10 else { return a }
        return "\(a.prefix(4))…\(a.suffix(4))"
    }
}

private struct ExchangeField: View {
    @Binding var address: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Your exchange address").font(.subheadline).foregroundStyle(Theme.sub)
            HStack(spacing: 8) {
                TextField("", text: $address, prompt: Text("Paste once; stays on this phone").foregroundColor(Theme.muted))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .padding(.horizontal, 12).frame(height: 44)
                    .emberSurface(radius: 12, fill: Color(hex: 0x0F0F10), stroke: Theme.borderHi)
                    .accessibilityLabel("Exchange SOL deposit address")
                CopyButton(value: address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil
                    : address.trimmingCharacters(in: .whitespacesAndNewlines), label: "exchange address")
            }
            Mono("Coinbase, Kraken… · Phantom → Send → SOL → paste → Solana network")
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .emberSurface()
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
            Mono("The bot never moves money out; you send it yourself.")
        }
    }
}

private struct SetupCard: View {
    var deposit: Double?

    var body: some View {
        Card(title: "Real money isn't set up", subtitle: "Paper trading keeps running either way.") {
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
            .background(Theme.selected, in: Circle()).foregroundStyle(Theme.text)
        Text(text).font(.subheadline).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
    }
}
