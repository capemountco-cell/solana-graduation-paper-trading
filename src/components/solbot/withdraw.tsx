import { useEffect, useState } from "react";
import { Check, Copy } from "lucide-react";

import { Panel } from "./primitives";
import { Input } from "@/components/ui/input";
import { DASH, fmtSol, fmtUsd, withdrawable, type LiveAccount } from "@/lib/solbot";
import { cn } from "@/lib/utils";

const EXCHANGE_KEY = "solbot.exchangeAddress";

/** Copies to the clipboard, with a textarea fallback for older iOS web views. */
async function copyText(value: string): Promise<boolean> {
  try {
    await navigator.clipboard.writeText(value);
    return true;
  } catch {
    try {
      const el = document.createElement("textarea");
      el.value = value;
      el.setAttribute("readonly", "");
      el.style.position = "fixed";
      el.style.opacity = "0";
      document.body.appendChild(el);
      el.select();
      const ok = document.execCommand("copy");
      document.body.removeChild(el);
      return ok;
    } catch {
      return false;
    }
  }
}

export function CopyButton({ value, label }: { value: string | null; label: string }) {
  const [state, setState] = useState<"idle" | "done" | "failed">("idle");
  useEffect(() => {
    if (state === "idle") return;
    const t = setTimeout(() => setState("idle"), 1600);
    return () => clearTimeout(t);
  }, [state]);
  return (
    <button
      type="button"
      disabled={!value}
      aria-label={`Copy ${label}`}
      onClick={async () => value && setState((await copyText(value)) ? "done" : "failed")}
      className={cn(
        "inline-flex min-h-11 shrink-0 items-center gap-1.5 rounded-full px-4 text-sm font-semibold transition-colors disabled:opacity-40",
        state === "done"
          ? "bg-gain/15 text-gain"
          : "bg-primary text-primary-foreground hover:opacity-90",
      )}
    >
      {state === "done" ? (
        <Check className="size-4" aria-hidden="true" />
      ) : (
        <Copy className="size-4" aria-hidden="true" />
      )}
      {state === "done" ? "Copied" : state === "failed" ? "Hold to copy" : "Copy"}
    </button>
  );
}

function CopyRow({
  label,
  value,
  hint,
}: {
  label: string;
  value: string | null;
  hint?: string | undefined;
}) {
  return (
    <div className="rounded-2xl bg-muted px-3 py-3">
      <p className="text-[11px] font-medium text-muted-foreground">{label}</p>
      <div className="mt-1 flex items-center gap-3">
        <p className="num min-w-0 flex-1 text-sm font-semibold break-all text-foreground select-all">
          {value ?? DASH}
        </p>
        <CopyButton value={value} label={label} />
      </div>
      {hint ? <p className="mt-1 text-xs text-muted-foreground">{hint}</p> : null}
    </div>
  );
}

function Stat({ label, value, tone }: { label: string; value: string; tone?: string | undefined }) {
  return (
    <div className="rounded-2xl bg-muted px-3 py-2.5">
      <p className="text-[11px] font-medium text-muted-foreground">{label}</p>
      <p className={cn("num mt-0.5 text-lg font-semibold", tone)}>{value}</p>
    </div>
  );
}

/** Your exchange's SOL deposit address, kept only in this browser so it is one tap away next time. */
function ExchangeAddress() {
  const [addr, setAddr] = useState("");
  useEffect(() => {
    try {
      setAddr(localStorage.getItem(EXCHANGE_KEY) ?? "");
    } catch {
      /* storage blocked: the field just starts empty */
    }
  }, []);
  const save = (v: string) => {
    setAddr(v);
    try {
      localStorage.setItem(EXCHANGE_KEY, v.trim());
    } catch {
      /* not saved; still usable this session */
    }
  };
  return (
    <div className="rounded-2xl bg-muted px-3 py-3">
      <label htmlFor="exchange-address" className="text-[11px] font-medium text-muted-foreground">
        Your exchange's SOL deposit address (Coinbase, Kraken…)
      </label>
      <div className="mt-1 flex items-center gap-3">
        <Input
          id="exchange-address"
          value={addr}
          onChange={(e) => save(e.target.value)}
          placeholder="Paste it once; it stays on this device"
          autoComplete="off"
          spellCheck={false}
          className="num h-11 min-w-0 flex-1 bg-background text-sm"
        />
        <CopyButton value={addr.trim() || null} label="exchange address" />
      </div>
    </div>
  );
}

/** Cash out: how much the live account has made and the one-tap pieces needed to send it to an exchange. */
export function Withdraw({ live }: { live: LiveAccount | null }) {
  const ready = !!live?.wallet_address;
  const out = live ? withdrawable(live) : null;
  const status = !ready ? "Not set up" : live?.armed ? "Live · real money" : "Off";
  return (
    <Panel
      title="Cash out"
      hint="Live account (real money). You send funds yourself from Phantom; the bot never moves money out."
      right={
        <span
          className={cn(
            "rounded-full px-2.5 py-1 text-[11px] font-semibold",
            live?.armed && ready ? "bg-loss/10 text-loss" : "bg-muted text-muted-foreground",
          )}
        >
          {status}
        </span>
      }
    >
      <div className="space-y-4 p-3 sm:p-4">
        {!ready ? (
          <div className="rounded-2xl bg-muted px-4 py-4 text-sm">
            <p className="font-semibold text-foreground">
              Live trading isn't set up yet. Nothing real is traded.
            </p>
            <ol className="mt-2 list-decimal space-y-1 pl-5 text-muted-foreground">
              <li>In Phantom, create a new wallet used only for the bot.</li>
              <li>
                Export its private key and add it yourself in Supabase → Edge Functions → Secrets as
                SOLBOT_WALLET_KEY. Never paste it in a chat.
              </li>
              <li>Send ${live?.deposit_usd ?? 10} of SOL to that wallet.</li>
              <li>
                Tell Claude "go live". This page then shows the wallet, the profit and the copy
                buttons.
              </li>
            </ol>
          </div>
        ) : (
          <>
            <div className="grid grid-cols-2 gap-2 sm:grid-cols-3">
              <Stat label="Wallet value" value={fmtUsd(live?.wallet_usd ?? null, 2)} />
              <Stat label="Deposited" value={fmtUsd(live?.deposit_usd ?? null, 2)} />
              <Stat
                label="Profit you can take out"
                value={fmtUsd(out?.usd ?? null, 2)}
                tone={out && out.usd > 0 ? "text-gain" : undefined}
              />
            </div>
            <CopyRow
              label="Amount to send (SOL)"
              value={out && out.sol && out.sol > 0 ? fmtSol(out.sol) : null}
              hint={
                out && out.usd > 0
                  ? "Profit only; your deposit stays in to keep trading."
                  : "No profit to take out yet."
              }
            />
            <CopyRow
              label="Bot wallet address (to find it in Phantom)"
              value={live?.wallet_address ?? null}
            />
            <ExchangeAddress />
            {(live?.open ?? 0) > 0 ? (
              <p className="rounded-2xl bg-loss/10 px-3 py-2 text-xs font-medium text-loss">
                {live?.open} trade{live?.open === 1 ? " is" : "s are"} open. Wait until it closes
                before sending, so the bot keeps enough SOL to sell.
              </p>
            ) : null}
            <ol className="list-decimal space-y-1 pl-5 text-sm text-muted-foreground">
              <li>Open Phantom on the bot wallet → Send → SOL.</li>
              <li>
                Paste your exchange address and the amount (copy buttons above). Choose the Solana
                network.
              </li>
              <li>Send a tiny test first, then the rest. It arrives in seconds.</li>
              <li>
                On the exchange: sell for USD, then withdraw to your bank (ACH is usually free, 1–3
                days).
              </li>
            </ol>
          </>
        )}
      </div>
    </Panel>
  );
}
