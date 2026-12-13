import { notFound } from "next/navigation";
import { db, q } from "@/lib/db";
import { eur, day, STAGES, SOURCES, METHODS, TYPES } from "@/lib/format";

export const dynamic = "force-dynamic";

export default async function ContactDetail({ params }) {
  const { id: raw } = await params;
  const id = Number(raw);
  if (!Number.isInteger(id) || id <= 0) notFound();
  const sb = db();

  const [person] = await q(sb.from("contact_360").select("*").eq("contact_id", id));

  // Not a live contact: maybe a dead ID from a merge. It must still resolve.
  if (!person) {
    const [dead] = await q(sb.from("contact").select("contact_id, display_name, merged_into, merged_at").eq("contact_id", id));
    if (!dead) notFound();
    const [m] = await q(sb.from("identity_merge").select("*").eq("merged_id", id));
    return (
      <section>
        <h1>Contact #{id} no longer exists on its own</h1>
        <div className="notice">
          On {day(dead.merged_at)} this ID was merged into{" "}
          <a href={`/contacts/${dead.merged_into}`}>contact #{dead.merged_into}</a>.
          {m && <> Rule: <code>{m.rule}</code>. Evidence: {m.evidence}.</>}
          <br />
          The old ID is kept (pointing at the survivor) so anything that still refers to #{id} resolves instead of breaking.
        </div>
        <a className="button" href={`/contacts/${dead.merged_into}`}>Go to contact #{dead.merged_into} →</a>
      </section>
    );
  }

  const [interactions, links, mergedIn, reviews] = await Promise.all([
    q(sb.from("interaction_live").select("*").eq("live_id", id).order("occurred_at", { ascending: false })),
    q(sb.from("link_detail").select("*").eq("live_id", id).order("source_name").order("source_row_id")),
    q(sb.from("identity_merge").select("*").eq("survivor_id", id)),
    q(sb.from("identity_review").select("*").or(`contact_a.eq.${id},contact_b.eq.${id}`)),
  ]);
  const allIds = [id, ...mergedIn.map((m) => m.merged_id)];
  const consents = await q(
    sb.from("consent_event").select("*").in("contact_id", allIds).order("recorded_at", { ascending: false })
  );

  return (
    <section>
      <p className="small"><a href="/contacts">← All contacts</a></p>
      <h1>
        {person.display_name || <em>No name on file</em>}{" "}
        <span className="muted" style={{ fontWeight: 400 }}>#{person.contact_id}</span>
      </h1>
      <p>
        <span className="badge stage">{STAGES[person.lifecycle_stage]}</span>{" "}
        <span className={`badge ${person.email_consent ? "ok" : "no"}`}>
          email {person.email_consent ? "consented" : "no consent"}
        </span>{" "}
        <span className={`badge ${person.whatsapp_consent ? "ok" : "no"}`}>
          WhatsApp {person.whatsapp_consent ? "consented" : "no consent"}
        </span>{" "}
        {person.touchup_due && <span className="badge warn">touch-up due</span>}{" "}
        {person.value_decile === 10 && <span className="badge warn">top 10% by value</span>}{" "}
        {person.sources.map((s) => (
          <span key={s} className="badge src" style={{ marginRight: 4 }}>{SOURCES[s]}</span>
        ))}
      </p>

      {reviews.length > 0 && (
        <div className="notice">
          <strong>Waiting for a human decision:</strong>
          <ul style={{ margin: "6px 0 0" }}>
            {reviews.map((r) => (
              <li key={r.review_id}>
                {r.reason.replaceAll("_", " ")} — {r.evidence}
                {r.contact_b && (
                  <> (compare <a href={`/contacts/${r.contact_a === id ? r.contact_b : r.contact_a}`}>
                    #{r.contact_a === id ? r.contact_b : r.contact_a}</a>)</>
                )}
              </li>
            ))}
          </ul>
        </div>
      )}

      <div className="grid grid-2" style={{ marginTop: 16 }}>
        <div className="card">
          <h3 style={{ marginTop: 0 }}>Who they are</h3>
          <dl className="kv">
            <dt>CRM ID</dt><dd>#{person.contact_id} (minted by this CRM, never changes)</dd>
            <dt>Emails</dt><dd>{person.emails.length ? person.emails.join(", ") : <span className="muted">none</span>}</dd>
            <dt>Phones</dt><dd>{person.phones.length ? person.phones.join(", ") : <span className="muted">none</span>}</dd>
            <dt>Usual artist</dt><dd>{person.preferred_artist || "—"}</dd>
            <dt>First seen</dt><dd>{day(person.first_seen_at)}</dd>
            {mergedIn.length > 0 && (
              <>
                <dt>Old IDs merged in</dt>
                <dd>
                  {mergedIn.map((m) => (
                    <div key={m.merge_id}>
                      <a href={`/contacts/${m.merged_id}`}>#{m.merged_id}</a> · {m.evidence}{" "}
                      {m.flagged && <span className="badge warn">flagged</span>}
                    </div>
                  ))}
                </dd>
              </>
            )}
          </dl>
        </div>
        <div className="card">
          <h3 style={{ marginTop: 0 }}>Computed from the data (never typed in)</h3>
          <dl className="kv">
            <dt>Recency</dt><dd>{person.days_since_last_interaction ?? "—"} days since last interaction</dd>
            <dt>Frequency</dt><dd>{person.tattoo_visits} tattoos ({person.studio_sessions} studio, {person.flash_tattoos} flash) · {person.shop_orders} shop orders · {person.no_shows} no-shows</dd>
            <dt>Value</dt><dd>{eur(person.total_spend_eur)}{person.value_decile ? ` · decile ${person.value_decile} of 10` : ""}</dd>
            <dt>Lifecycle</dt><dd>{STAGES[person.lifecycle_stage]}</dd>
            <dt>Email consent</dt>
            <dd>{person.email_consent_at ? `${person.email_consent ? "yes" : "no"}, said on ${day(person.email_consent_at)} via ${SOURCES[person.email_consent_source]}` : "never asked"}</dd>
            <dt>WhatsApp consent</dt>
            <dd>{person.whatsapp_consent_at ? `${person.whatsapp_consent ? "yes" : "no"}, said on ${day(person.whatsapp_consent_at)} via ${SOURCES[person.whatsapp_consent_source]}` : "never asked"}</dd>
          </dl>
        </div>
      </div>

      <h2>Timeline · everything they did, from every source</h2>
      <div className="card">
        {interactions.length === 0 && <p className="muted">No dated interactions.</p>}
        <ul className="timeline">
          {interactions.map((i) => (
            <li key={i.interaction_id}>
              <span>{day(i.occurred_at)}</span>
              <span><strong>{TYPES[i.type] || i.type}</strong></span>
              <span className="small">
                {i.detail}{i.artist ? ` · with ${i.artist}` : ""}{" "}
                <span className="badge src">{SOURCES[i.source_name]} {i.source_row_id}</span>
              </span>
              <span className="num" style={{ textAlign: "right" }}>{Number(i.amount_eur) ? eur(i.amount_eur) : ""}</span>
            </li>
          ))}
        </ul>
      </div>

      <h2>Source rows resolved into this person</h2>
      <p className="muted small">Exactly as they arrived, and the rule that attached each one. This is the answer to &ldquo;why do you think these are the same person?&rdquo;</p>
      <div className="table-wrap">
        <table>
          <thead>
            <tr>
              <th>Source</th><th>Row ID</th><th>Name as typed</th><th>Email as typed</th><th>Phone as typed</th>
              <th>Matched by</th><th className="num">Score</th><th>Linked to ID</th>
            </tr>
          </thead>
          <tbody>
            {links.map((l) => (
              <tr key={l.link_id}>
                <td>{SOURCES[l.source_name]}</td>
                <td><code>{l.source_row_id}</code></td>
                <td>{l.raw_name ?? <span className="muted">—</span>}</td>
                <td><code>{l.raw_email ? JSON.stringify(l.raw_email) : "—"}</code></td>
                <td><code>{l.raw_phone ?? "—"}</code></td>
                <td>
                  {METHODS[l.match_method] || l.match_method}
                  {l.contact_id !== id && <><br /><span className="badge warn">then pass 3 merge into #{id}</span></>}
                </td>
                <td className="num">{l.match_score ?? "—"}</td>
                <td>#{l.contact_id}{l.contact_id !== id && <span className="muted"> → #{id}</span>}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      <h2>Consent history</h2>
      <div className="table-wrap">
        <table>
          <thead><tr><th>Date</th><th>Channel</th><th>Said</th><th>Where</th></tr></thead>
          <tbody>
            {consents.map((c) => (
              <tr key={c.consent_event_id}>
                <td>{day(c.recorded_at)}</td>
                <td>{c.channel}</td>
                <td><span className={`badge ${c.granted ? "ok" : "no"}`}>{c.granted ? "yes" : "no"}</span></td>
                <td>{SOURCES[c.source_name]} <code>{c.source_row_id}</code></td>
              </tr>
            ))}
            {consents.length === 0 && <tr><td colSpan={4} className="muted">Never asked. Treated as NO.</td></tr>}
          </tbody>
        </table>
      </div>
      <p className="muted small">Rule: the most recent explicit answer per channel wins. No answer counts as no.</p>
    </section>
  );
}
