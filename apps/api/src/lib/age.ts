import type { AgeBand } from "@auracare/shared-types";

/** Age in completed years from a date of birth, evaluated in UTC. */
export function calculateAge(dateOfBirth: Date, now = new Date()): number {
  let age = now.getUTCFullYear() - dateOfBirth.getUTCFullYear();
  const monthDiff = now.getUTCMonth() - dateOfBirth.getUTCMonth();
  if (monthDiff < 0 || (monthDiff === 0 && now.getUTCDate() < dateOfBirth.getUTCDate())) {
    age -= 1;
  }
  return age;
}

export function ageBandFromDob(dateOfBirth: Date, now = new Date()): { ageBand: AgeBand; isMinor: boolean; age: number } {
  const age = calculateAge(dateOfBirth, now);
  if (age < 13) return { ageBand: "under_13", isMinor: true, age };
  if (age < 16) return { ageBand: "teen_13_15", isMinor: true, age };
  if (age < 18) return { ageBand: "teen_16_17", isMinor: true, age };
  return { ageBand: "adult", isMinor: false, age };
}

export function checkDateLocal(now = new Date()): string {
  return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, "0")}-${String(now.getDate()).padStart(2, "0")}`;
}
