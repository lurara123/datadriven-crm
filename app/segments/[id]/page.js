import { notFound } from "next/navigation";
import { db, q } from "@/lib/db";
import { criteriaToQuery, describe } from "@/lib/criteria";
import { eur, day, STAGES } from "@/lib/format";

export const dynamic = "force-dynamic";

export default async function SegmentDetail({ params }) {
  const { id: raw } = await params;
  const id = Number(raw);
  if (!Number.isInteger(id) || id <= 0) notFound();
  const sb = db();

  const [seg] = await q(sb.from("segment").select("*").eq("segment_id", id));
  if (!seg) notFound();
  const [count, members] = await Promise.all([
    q(sb.rpc("segment_count", { criteria: seg.criteria })),
    q(sb.rpc("segment_members", { criteria: seg.criteria, p_limit: 50 })),
  ]);

  return (
    <section>
      <p className="small"><a href="/segments">← All segments</a></p>
      <h1>{seg.name}</h1>
      {seg.description && <p className="lead">{seg.description}</p>}

      <div className="grid grid-2" style={{ marginTop: 16 }}>
        <div className="card">
          <div className="muted small">Audience right now (rule re-run on open)</div>
          <div className="count-big">{count.audience}</div>
          <p className="small muted">
            {count.match_before_consent} match the rule · {count.match_before_consent - count.audience} removed for
            missing consent or address · saved {day(seg.created_at)}
          </p>
          <div className="row">
            <a className="button" href={`/segments/${id}/export`}>Download CSV ({count.audience} rows)</a>
            <a className="button light" href={`/segments?${criteriaToQuery(seg.criteria)}`}>Open in builder</a>
          </div>
        </div>
        <div className="card">
          <h3 style={{ marginTop: 0 }}>The saved rule</h3>
          <p>{describe(seg.criteria)}</p>
          <pre>{JSON.stringify(seg.criteria, null, 2)}</pre>
          {seg.activation_idea && <p><strong>What we would do:</strong> {seg.activation_idea}</p>}
          <p className="small muted">
            The CSV holds only what a campaign needs: CRM ID, first name, channel and the one address for that
            channel. Spend, history, other emails and phones stay in the CRM.
          </p>
        </div>
      </div>

      <h2>Who is in it today{members.length < count.audience ? ` (first ${members.length})` : ""}</h2>
      <div className="table-wrap">
        <table>
          <thead><tr><th>ID</th><th>Name</th><th>Stage</th><th className="num">Tattoos</th><th className="num">Spend</th><th>Last seen</th><th>Usual artist</th></tr></thead>
          <tbody>
            {members.map((p) => (
              <tr key={p.contact_id}>
                <td><a href={`/contacts/${p.contact_id}`}>#{p.contact_id}</a></td>
                <td>{p.display_name || "—"}</td>
                <td>{STAGES[p.lifecycle_stage]}</td>
                <td className="num">{p.tattoo_visits}</td>
                <td className="num">{eur(p.total_spend_eur)}</td>
                <td>{day(p.last_interaction_at)}</td>
                <td>{p.preferred_artist || "—"}</td>
              </tr>
            ))}
            {members.length === 0 && <tr><td colSpan={7} className="muted">Nobody today.</td></tr>}
          </tbody>
        </table>
      </div>
    </section>
  );
}
