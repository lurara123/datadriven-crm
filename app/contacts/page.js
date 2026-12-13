import { db, q } from "@/lib/db";
import { eur, day, STAGES, SOURCES } from "@/lib/format";

export const dynamic = "force-dynamic";
const PAGE_SIZE = 25;

export default async function Contacts({ searchParams }) {
  const sp = (await searchParams) || {};
  const term = typeof sp.q === "string" ? sp.q : "";
  const stage = typeof sp.stage === "string" ? sp.stage : "";
  const page = Math.max(1, parseInt(sp.page || "1", 10) || 1);

  const rows = await q(
    db().rpc("search_contacts", { q: term, p_stage: stage, p_limit: PAGE_SIZE, p_offset: (page - 1) * PAGE_SIZE })
  );
  const total = rows.length ? Number(rows[0].total_count) : 0;
  const pages = Math.max(1, Math.ceil(total / PAGE_SIZE));
  const link = (p) => `/contacts?${new URLSearchParams({ q: term, stage, page: String(p) })}`;

  return (
    <section>
      <h1>Contacts</h1>
      <p className="lead">
        One row per real person (merged IDs are hidden here but still resolve). Consent is shown per channel:
        nobody without a green badge can enter an audience on that channel.
      </p>

      <form className="inline" method="get">
        <label className="field">
          Search name, email, phone or ID
          <input name="q" defaultValue={term} placeholder="e.g. maria, @example.org, 612…" style={{ width: 280 }} />
        </label>
        <label className="field">
          Lifecycle stage
          <select name="stage" defaultValue={stage}>
            <option value="">All stages</option>
            {Object.entries(STAGES).map(([k, v]) => (
              <option key={k} value={k}>{v}</option>
            ))}
          </select>
        </label>
        <button type="submit">Search</button>
        {(term || stage) && <a className="button light" href="/contacts">Clear</a>}
      </form>

      <p className="muted small">{total} people found · page {page} of {pages}</p>

      <div className="table-wrap">
        <table>
          <thead>
            <tr>
              <th>ID</th>
              <th>Name</th>
              <th>Email / phone</th>
              <th>Stage</th>
              <th className="num">Tattoos</th>
              <th className="num">Spend</th>
              <th>Last seen</th>
              <th>Consent</th>
              <th>Sources</th>
            </tr>
          </thead>
          <tbody>
            {rows.map((r) => (
              <tr key={r.contact_id}>
                <td><a href={`/contacts/${r.contact_id}`}>#{r.contact_id}</a></td>
                <td>
                  <a href={`/contacts/${r.contact_id}`}>{r.display_name || <em className="muted">no name</em>}</a>
                  {Number(r.open_reviews) > 0 && <> <span className="badge warn">review</span></>}
                </td>
                <td className="small">
                  {r.email_norm || <span className="muted">no email</span>}
                  <br />
                  <span className="muted">{(r.phones || []).join(", ") || "no phone"}</span>
                </td>
                <td><span className="badge stage">{STAGES[r.lifecycle_stage]}</span></td>
                <td className="num">{r.tattoo_visits}</td>
                <td className="num">{eur(r.total_spend_eur)}</td>
                <td className="small">{day(r.last_interaction_at)}</td>
                <td>
                  <span className={`badge ${r.email_consent ? "ok" : "no"}`}>email {r.email_consent ? "✓" : "✗"}</span>{" "}
                  <span className={`badge ${r.whatsapp_consent ? "ok" : "no"}`}>WhatsApp {r.whatsapp_consent ? "✓" : "✗"}</span>
                </td>
                <td>
                  {(r.sources || []).map((s) => (
                    <span key={s} className="badge src" style={{ marginRight: 4 }}>{SOURCES[s]}</span>
                  ))}
                </td>
              </tr>
            ))}
            {rows.length === 0 && (
              <tr><td colSpan={9} className="muted">Nobody matches that search.</td></tr>
            )}
          </tbody>
        </table>
      </div>

      <div className="pager">
        {page > 1 && <a className="button light" href={link(page - 1)}>← Previous</a>}
        {page < pages && <a className="button light" href={link(page + 1)}>Next →</a>}
      </div>
    </section>
  );
}
