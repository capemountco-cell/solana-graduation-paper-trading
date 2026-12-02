import { createContext, useContext, useRef, useState, type ReactNode } from "react";

import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import {
  fmtAgo,
  fmtHeld,
  strategyColor,
  strategyName,
  type Safety,
  type TradeSize,
} from "@/lib/solbot";
import { useNow } from "@/lib/use-now";
import { cn } from "@/lib/utils";

export const SizeContext = createContext<TradeSize>(10);
export const useSize = () => useContext(SizeContext);

export function Panel({
  title,
  hint,
  right,
  children,
  className,
  bodyClassName,
}: {
  title: string;
  hint?: ReactNode;
  right?: ReactNode;
  children: ReactNode;
  className?: string;
  bodyClassName?: string;
}) {
  return (
    <section className={cn("min-w-0 rounded-lg border bg-card", className)}>
      <header className="flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1 border-b px-3 py-2.5 sm:px-4">
        <div className="min-w-0">
          <h2 className="text-sm font-semibold tracking-wide text-foreground uppercase">{title}</h2>
          {hint ? <p className="mt-0.5 text-xs text-muted-foreground">{hint}</p> : null}
        </div>
        {right ? <div className="num text-xs text-muted-foreground">{right}</div> : null}
      </header>
      <div className={cn("min-w-0", bodyClassName)}>{children}</div>
    </section>
  );
}

export function EmptyState({ title, hint }: { title: string; hint?: string }) {
  return (
    <div className="m-3 rounded-md border border-dashed px-4 py-8 text-center sm:m-4">
      <p className="text-sm font-medium text-foreground">{title}</p>
      {hint ? <p className="mx-auto mt-1 max-w-sm text-xs text-muted-foreground">{hint}</p> : null}
    </div>
  );
}

/** Tooltip that also opens on tap, so it works on phones. */
export function Hint({
  content,
  children,
  className,
}: {
  content: ReactNode;
  children: ReactNode;
  className?: string;
}) {
  const [open, setOpen] = useState(false);
  return (
    <Tooltip open={open} onOpenChange={setOpen}>
      <TooltipTrigger asChild>
        <button
          type="button"
          onClick={() => setOpen(true)}
          className={cn(
            "cursor-help rounded-sm text-left focus-visible:ring-2 focus-visible:ring-ring focus-visible:outline-hidden",
            className,
          )}
        >
          {children}
        </button>
      </TooltipTrigger>
      <TooltipContent className="max-w-64 border bg-popover text-xs leading-relaxed text-popover-foreground">
        {content}
      </TooltipContent>
    </Tooltip>
  );
}

export function StrategyChip({ id, className }: { id: string; className?: string }) {
  const color = strategyColor(id);
  return (
    <span
      className={cn(
        "inline-flex max-w-full items-center gap-1.5 rounded-sm border px-1.5 py-0.5 text-[11px] leading-4 font-medium",
        className,
      )}
      style={{
        color,
        borderColor: `color-mix(in oklab, ${color} 35%, transparent)`,
        backgroundColor: `color-mix(in oklab, ${color} 10%, transparent)`,
      }}
    >
      <span className="size-1.5 shrink-0 rounded-full" style={{ backgroundColor: color }} />
      <span className="truncate">{strategyName(id)}</span>
    </span>
  );
}

const SAFETY: Record<Safety, { label: string; cls: string }> = {
  pass: { label: "Safe", cls: "border-gain/40 bg-gain/10 text-gain" },
  fail: { label: "Failed", cls: "border-loss/40 bg-loss/10 text-loss" },
  pending: { label: "Checking", cls: "border-border bg-muted text-muted-foreground" },
};

export function SafetyPill({ safety, reasons }: { safety: Safety; reasons?: string | null }) {
  const s = SAFETY[safety];
  const pill = (
    <span
      className={cn(
        "inline-flex items-center rounded-full border px-2 py-0.5 text-[10px] leading-4 font-semibold tracking-wide uppercase",
        s.cls,
      )}
    >
      {s.label}
    </span>
  );
  const why =
    reasons ??
    (safety === "pass"
      ? "Passed every safety check."
      : safety === "pending"
        ? "Safety checks are still running."
        : null);
  if (!why) return pill;
  return <Hint content={why}>{pill}</Hint>;
}

export function Ago({ ts }: { ts: number | null }) {
  const now = useNow();
  return <>{fmtAgo(ts, now)}</>;
}

export function Held({ since }: { since: number | null }) {
  const now = useNow();
  return <>{fmtHeld(since === null ? null : now - since)}</>;
}

/** Thin inline bar; value and max share a unit. */
export function Bar({
  value,
  max,
  className,
}: {
  value: number | null;
  max: number;
  className?: string;
}) {
  const pct = value === null || max <= 0 ? 0 : Math.min(100, Math.max(0, (value / max) * 100));
  return (
    <span className="block h-1.5 w-full overflow-hidden rounded-full bg-muted">
      <span
        className={cn("block h-full rounded-full transition-[width] duration-500", className)}
        style={{ width: `${pct}%` }}
      />
    </span>
  );
}

/**
 * Marks ids that appeared after the first load, so new rows can flash once.
 * Everything present on the first render counts as already seen.
 */
export function useNewIds(ids: string[]): Set<string> {
  const seen = useRef<Map<string, boolean> | null>(null);
  if (seen.current === null) {
    seen.current = new Map(ids.map((id) => [id, false]));
  } else {
    for (const id of ids) if (!seen.current.has(id)) seen.current.set(id, true);
  }
  const fresh = new Set<string>();
  for (const id of ids) if (seen.current.get(id)) fresh.add(id);
  return fresh;
}
