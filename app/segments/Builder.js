"use client";

// The segment builder. Every change rewrites the page address with the new rule;
// the server re-runs the rule and the count updates before anyone exports anything.
import { useRouter } from "next/navigation";
import { useRef, useTransition } from "react";

const STAGES = [["prospect", "Prospect"], ["first_timer", "First-timer"], ["collector", "Collector"], ["lapsed", "Lapsed"]];
const SOURCES = [["bookings", "Booking app"], ["shop", "Online shop"], ["flash", "Flash-day sheet"]];
const ARTISTS = ["Vera", "Kenji", "Lola", "Bastian"];

function Num({ name, label, c, placeholder }) {
  return (
    <label className="field">
      {label}
      <input type="number" min="0" name={name} defaultValue={c[name] ?? ""} placeholder={placeholder || "any"} />
    </label>
  );
}

export default function Builder({ criteria }) {
  const router = useRouter();
  const form = useRef(null);
  const timer = useRef(null);
  const [pending, start] = useTransition();
  const c = criteria || {};

  function update() {
    clearTimeout(timer.current);
    timer.current = setTimeout(() => {
      const params = new URLSearchParams();
      for (const [k, v] of new FormData(form.current).entries()) if (v !== "") params.append(k, v);
      start(() => router.replace(`/segments?${params.toString()}`, { scroll: false }));
    }, 350);
  }

  return (
    <form ref={form} onChange={update} onSubmit={(e) => { e.preventDefault(); update(); }} className="grid" style={{ gap: 12 }}>
      <fieldset>
        <legend>Channel</legend>
        <div className="row">
          <label className="field">
            Send by
            <select name="channel" defaultValue={c.channel || "email"}>
              <option value="email">Email</option>
              <option value="whatsapp">WhatsApp</option>
            </select>
          </label>
          <p className="small muted" style={{ margin: 0, maxWidth: 520 }}>
            🔒 Consent for this channel and a usable address are applied inside the database to every audience.
            There is no switch to include people who did not say yes.
          </p>
        </div>
      </fieldset>

      <fieldset>
        <legend>Lifecycle stage (none ticked = all)</legend>
        <div className="row">
          {STAGES.map(([k, v]) => (
            <label key={k} className="small">
              <input type="checkbox" name="lifecycle" value={k} defaultChecked={(c.lifecycle || []).includes(k)} /> {v}
            </label>
          ))}
        </div>
      </fieldset>

      <fieldset>
        <legend>Recency, frequency, value</legend>
        <div className="row">
          <Num c={c} name="min_days_since_last" label="Last seen ≥ days ago" />
          <Num c={c} name="max_days_since_last" label="Last seen ≤ days ago" />
          <Num c={c} name="min_visits" label="Tattoos ≥" />
          <Num c={c} name="max_visits" label="Tattoos ≤" />
          <Num c={c} name="min_spend" label="Spend ≥ €" />
          <Num c={c} name="max_spend" label="Spend ≤ €" />
          <Num c={c} name="first_tattoo_min_days" label="First tattoo ≥ days ago" />
          <Num c={c} name="first_tattoo_max_days" label="First tattoo ≤ days ago" />
        </div>
      </fieldset>

      <fieldset>
        <legend>Sources, artist and activation flags</legend>
        <div className="row">
          <label className="field">
            Appears in
            <select name="has_source" defaultValue={c.has_source || ""}>
              <option value="">any source</option>
              {SOURCES.map(([k, v]) => <option key={k} value={k}>{v}</option>)}
            </select>
          </label>
          <label className="field">
            Never in
            <select name="lacks_source" defaultValue={c.lacks_source || ""}>
              <option value="">—</option>
              {SOURCES.map(([k, v]) => <option key={k} value={k}>{v}</option>)}
            </select>
          </label>
          <label className="field">
            Usual artist
            <select name="preferred_artist" defaultValue={c.preferred_artist || ""}>
              <option value="">any</option>
              {ARTISTS.map((a) => <option key={a} value={a}>{a}</option>)}
            </select>
          </label>
          <Num c={c} name="consent_older_than_days" label="Consent older than days" />
        </div>
        <div className="row" style={{ marginTop: 10 }}>
          <label className="small"><input type="checkbox" name="touchup_due" defaultChecked={!!c.touchup_due} /> In touch-up window (session 28–90 days ago, no touch-up)</label>
          <label className="small"><input type="checkbox" name="top_decile" defaultChecked={!!c.top_decile} /> Top 10% by value</label>
          <label className="small"><input type="checkbox" name="no_email" defaultChecked={!!c.no_email} /> No email on file</label>
        </div>
      </fieldset>
      <p className="small muted" style={{ margin: 0 }}>{pending ? "Recounting…" : "Count updates as you change the rule."}</p>
    </form>
  );
}
