// A segment is a RULE. This file turns the builder's URL parameters into that rule
// (a small JSON object) and back. Empty fields are dropped so the saved JSON only
// contains the conditions somebody actually chose.

export const NUMBER_FIELDS = [
  "min_days_since_last", "max_days_since_last", "min_spend", "max_spend",
  "min_visits", "max_visits", "first_tattoo_min_days", "first_tattoo_max_days",
  "consent_older_than_days",
];
export const TEXT_FIELDS = ["has_source", "lacks_source", "preferred_artist"];
export const FLAG_FIELDS = ["touchup_due", "top_decile", "no_email"];

export function criteriaFromParams(sp = {}) {
  const c = { channel: sp.channel === "whatsapp" ? "whatsapp" : "email" };
  const life = [].concat(sp.lifecycle || []).filter(Boolean);
  if (life.length) c.lifecycle = life;
  for (const f of NUMBER_FIELDS) {
    const v = sp[f];
    if (v !== undefined && v !== "" && !Number.isNaN(Number(v))) c[f] = Number(v);
  }
  for (const f of TEXT_FIELDS) if (sp[f]) c[f] = String(sp[f]);
  for (const f of FLAG_FIELDS) if (sp[f] === "on" || sp[f] === "true" || sp[f] === true) c[f] = true;
  return c;
}

export function criteriaToQuery(c = {}) {
  const p = new URLSearchParams();
  for (const [k, v] of Object.entries(c)) {
    if (Array.isArray(v)) v.forEach((x) => p.append(k, x));
    else if (v === true) p.set(k, "on");
    else if (v !== null && v !== undefined && v !== "") p.set(k, String(v));
  }
  return p.toString();
}

const LABELS = {
  min_days_since_last: (v) => `last seen ≥ ${v} days ago`,
  max_days_since_last: (v) => `last seen ≤ ${v} days ago`,
  min_spend: (v) => `spent ≥ €${v}`,
  max_spend: (v) => `spent ≤ €${v}`,
  min_visits: (v) => `≥ ${v} tattoos`,
  max_visits: (v) => `≤ ${v} tattoos`,
  first_tattoo_min_days: (v) => `first tattoo ≥ ${v} days ago`,
  first_tattoo_max_days: (v) => `first tattoo ≤ ${v} days ago`,
  consent_older_than_days: (v) => `consent older than ${v} days`,
  has_source: (v) => `appears in ${v}`,
  lacks_source: (v) => `never in ${v}`,
  preferred_artist: (v) => `usual artist ${v}`,
  touchup_due: () => "in touch-up window",
  top_decile: () => "top 10% by value",
  no_email: () => "no email on file",
  lifecycle: (v) => `stage: ${v.join(" or ")}`,
};

export function describe(c = {}) {
  const parts = Object.entries(c)
    .filter(([k]) => k !== "channel" && LABELS[k])
    .map(([k, v]) => LABELS[k](v));
  return `${parts.length ? parts.join(" · ") : "everyone"} — reachable by ${c.channel || "email"} with consent`;
}
