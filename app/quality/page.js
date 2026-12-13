import { db, q } from "@/lib/db";
import { pct } from "@/lib/format";

export const dynamic = "force-dynamic";

export default async function Quality() {
  const sb = db();
  const [rows, s] = await Promise.all([q(sb.rpc("data_quality")), q(sb.rpc("resolution_summary"))]);

  return (
    <section>
      <h1>Data quality</h1>
      <p className="lead">
        Six numbers, computed live from the tables every time this page loads. Each one shows its denominator,
        because a figure without one is decoration. The SQL is the <code>data_quality()</code> function in{" "}
        <code>supabase/02_logic.sql</code>.
      </p>

      <div className="grid grid-3" style={{ marginTop: 18 }}>
        {rows.map((r) => (
          <div key={r.sort} className="card stat">
            <div className="num">{r.value}</div>
            <div className="of">of {r.denominator} {r.denominator_label} · <span className="pct">{pct(r.value, r.denominator)}</span></div>
            <div className="label">{r.metric}</div>
            <p className="small muted" style={{ marginTop: 6 }}>{r.why}</p>
          </div>
        ))}
      </div>

      <h2>Smaller findings from the cleaning step</h2>
      <div className="table-wrap">
        <table>
          <tbody>
            <tr><td>Rows that arrived (all three sources)</td><td className="num">{s.raw_rows}</td></tr>
            <tr><td>Exact duplicate rows ignored (same ID loaded twice)</td><td className="num">{s.exact_duplicates}</td></tr>
            <tr><td>Rows with an impossible or unreadable date (kept, but no timeline entry)</td><td className="num">{s.rows_bad_date}</td></tr>
            <tr><td>Rows with no usable email and no usable phone</td><td className="num">{s.unidentifiable_rows}</td></tr>
            <tr><td>Possible matches waiting for a human</td><td className="num">{s.review_pending}</td></tr>
          </tbody>
        </table>
      </div>
      <p className="small muted">
        Normalisation never guesses: an email like &ldquo;n/a&rdquo;, a phone with 7 digits or a date like 31/02/2025
        becomes &ldquo;unknown&rdquo;, and is counted here instead of being silently &ldquo;fixed&rdquo;.
      </p>
    </section>
  );
}
