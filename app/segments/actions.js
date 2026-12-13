"use server";

import { redirect } from "next/navigation";
import { db, q } from "@/lib/db";
import { criteriaFromParams } from "@/lib/criteria";

// Saving a segment saves the DEFINITION (the rule as JSON), never the list of people.
export async function saveSegment(formData) {
  const name = String(formData.get("name") || "").trim().slice(0, 80);
  const description = String(formData.get("description") || "").trim().slice(0, 300);
  let raw = {};
  try {
    raw = JSON.parse(String(formData.get("criteria") || "{}"));
  } catch {
    raw = {};
  }
  // Re-validate on the server: only known keys survive.
  const criteria = criteriaFromParams({
    ...raw,
    touchup_due: raw.touchup_due ? "on" : undefined,
    top_decile: raw.top_decile ? "on" : undefined,
    no_email: raw.no_email ? "on" : undefined,
  });
  if (!name) throw new Error("A segment needs a name.");

  const [row] = await q(
    db().from("segment").insert({ name, description: description || null, criteria }).select("segment_id")
  );
  redirect(`/segments/${row.segment_id}`);
}
