import type { IDGenerating, Instant, LearningClock } from "../core/types";
import { LocalCalendar } from "../core/time";

export class SystemClock implements LearningClock {
  now(): Instant {
    return new Date().toISOString().replace(/\.\d{3}Z$/, "Z");
  }
}

export class FixedClock implements LearningClock {
  constructor(private current: Instant) {}
  now(): Instant {
    return this.current;
  }
  set(now: Instant) {
    this.current = now;
  }
}

export class RandomIDs implements IDGenerating {
  newID(): string {
    return crypto.randomUUID();
  }
}

export class SequentialIDs implements IDGenerating {
  private counter = 0;
  newID(): string {
    this.counter += 1;
    return `00000000-0000-0000-0000-${String(this.counter).padStart(12, "0")}`;
  }
}

export class CalendarProvider {
  constructor(private readonly make: () => LocalCalendar) {}
  calendar(): LocalCalendar {
    return this.make();
  }
  static system(): CalendarProvider {
    return new CalendarProvider(() => new LocalCalendar(Intl.DateTimeFormat().resolvedOptions().timeZone));
  }
  static fixed(identifier: string): CalendarProvider {
    return new CalendarProvider(() => new LocalCalendar(identifier));
  }
}
