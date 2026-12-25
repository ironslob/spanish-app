/** A calendar and timezone used only for local-day boundaries. */
export class LocalCalendar {
  readonly timeZoneIdentifier: string;

  constructor(timeZoneIdentifier: string) {
    this.timeZoneIdentifier = isValidTimeZone(timeZoneIdentifier) ? timeZoneIdentifier : "UTC";
  }

  dayKey(forInstant: string): string {
    const parts = new Intl.DateTimeFormat("en-CA", {
      timeZone: this.timeZoneIdentifier,
      year: "numeric",
      month: "2-digit",
      day: "2-digit",
    }).formatToParts(new Date(forInstant));
    const year = parts.find((part) => part.type === "year")?.value ?? "0000";
    const month = parts.find((part) => part.type === "month")?.value ?? "00";
    const day = parts.find((part) => part.type === "day")?.value ?? "00";
    return `${year}-${month}-${day}`;
  }
}

function isValidTimeZone(identifier: string): boolean {
  try {
    new Intl.DateTimeFormat("en-GB", { timeZone: identifier });
    return true;
  } catch {
    return false;
  }
}
