import { db, q } from "@/lib/db";
import { criteriaFromParams, describe } from "@/lib/criteria";
import { eur, STAGES } from "@/lib/format";
import Builder from "./Builder";
import { saveSegment } from "./actions";

export const dynamic = "force-dynamic";

export default async function Segments({ searchParams }) {
  const sp = (await searchParams) || {};
  const criteria = criteriaFromParams(sp);
  const sb = db();

  const [count, preview, saved] = await Promise.all([
    q(sb.rpc("segment_count", { criteria })),
    q(sb.rpc("segment_members", { criteria, p_limit: 12 })),
    q(sb.from("segment").select("*").order("segment_id")),
  ]);
  const savedCounts = await Promise.all(saved.map((s) => q(sb.rpc("segment_count", { criteria: s.criteria }))));
  const excluded = count.match_before_consent - count.audience;

  return (
    <section>
      <h1>Segments</h1>
      <p className="lead">
        A segment is a <strong>rule</strong>, not a list. Saving one stores the rule. Reopening it runs the rule again
        on today&rsquo;s data, so the count can change by tomorrow, and that is the point.
      </p>

      <h2>Saved segments</h2>
      <div className="table-wrap">
        <table>
          <thead><tr><th>Segment</th><th>Rule</th><th className="num">Live count</th><th>What we would do</th></tr></thead>
          <tbody>
            {saved.map((s, i) => (
              <tr key={s.segment_id}>
                <td><a href={`/segments/${s.segment_id}`}><strong>{s.name}</strong></a></td>
                <td className="small">{describe(s.criteria)}</td>
                <td className="num"><strong>{savedCounts[i].audience}</strong></td>
                <td className="small muted">{s.activation_idea || s.description || "—"}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      <h2>Build a segment</h2>
      <div className="grid grid-2" style={{ alignItems: "start" }}>
        <div className="card">
          <Builder criteria={criteria} />
        </div>
        <div className="grid" style={{ gap: 14 }}>
          <div className="card">
            <div className="muted small">Live audience</div>
            <div className="count-big">{count.audience}</div>
            <div className="small muted">of {count.live_contacts} people</div>
            <div className="notice lock small" style={{ marginBottom: 0 }}>
              {count.match_before_consent} people match the rule.{" "}
              <strong>{excluded}</strong> of them are left out automatically because they have no{" "}
              {criteria.channel} consent or no usable {criteria.channel === "whatsapp" ? "phone" : "email"}.
            </div>
            <p className="small" style={{ marginTop: 10 }}><code>{JSON.stringify(criteria)}</code></p>
          </div>

          <form action={saveSegment} className="card">
            <h3 style={{ marginTop: 0 }}>Save this rule</h3>
            <input type="hidden" name="criteria" value={JSON.stringify(criteria)} />
            <div className="grid" style={{ gap: 8 }}>
              <label className="field">Name<input name="name" required maxLength={80} placeholder="e.g. Lola's clients due a touch-up" /></label>
              <label className="field">Why (optional)<input name="description" maxLength={300} /></label>
              <button type="submit">Save segment</button>
            </div>
          </form>
        </div>
      </div>

      <h3>First {preview.length} people in this audience</h3>
      <div className="table-wrap">
        <table>
          <thead><tr><th>ID</th><th>Name</th><th>Stage</th><th className="num">Tattoos</th><th className="num">Spend</th><th className="num">Days since last</th></tr></thead>
          <tbody>
            {preview.map((p) => (
              <tr key={p.contact_id}>
                <td><a href={`/contacts/${p.contact_id}`}>#{p.contact_id}</a></td>
                <td>{p.display_name || "—"}</td>
                <td>{STAGES[p.lifecycle_stage]}</td>
                <td className="num">{p.tattoo_visits}</td>
                <td className="num">{eur(p.total_spend_eur)}</td>
                <td className="num">{p.days_since_last_interaction ?? "—"}</td>
              </tr>
            ))}
            {preview.length === 0 && <tr><td colSpan={6} className="muted">Nobody: the rule plus consent leaves an empty audience.</td></tr>}
          </tbody>
        </table>
      </div>
    </section>
  );
}
