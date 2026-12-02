import { useSyncExternalStore } from "react";

// One shared 1-second clock. Only the small components that show a live time
// subscribe, so the rest of the dashboard does not re-render every second.
let now = 0;
let timer: ReturnType<typeof setInterval> | undefined;
const listeners = new Set<() => void>();

const read = () => Math.floor(Date.now() / 1000);

function subscribe(listener: () => void) {
  listeners.add(listener);
  if (timer === undefined) {
    now = read();
    timer = setInterval(() => {
      now = read();
      listeners.forEach((l) => l());
    }, 1000);
  }
  return () => {
    listeners.delete(listener);
    if (listeners.size === 0 && timer !== undefined) {
      clearInterval(timer);
      timer = undefined;
    }
  };
}

function getSnapshot() {
  if (now === 0) now = read();
  return now;
}

/** Current Unix time in seconds, ticking once a second (0 while server-rendering). */
export function useNow(): number {
  return useSyncExternalStore(subscribe, getSnapshot, () => 0);
}
