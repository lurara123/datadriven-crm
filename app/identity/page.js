import { db, q } from "@/lib/db";
import { day } from "@/lib/format";

export const dynamic = "force-dynamic";

const REASONS = {
  same_name_only: "Pass 4 · same name, nothing else in common",
  shared_phone_different_names: "Pass 3 refused · same phone, different first names (household?)",
  different_first_names_in_one_contact: "Check · one email used by people with different first names",
};

export default async function Identity() {
  const sb = db();
  const [s, t, reviews, merges, contacts] = await Promise.all([
    q(sb.rpc("resolution_summary")),
    q(sb.rpc("truth_check")),
    q(sb.from("identity_review").select("*").order("reason").order("review_id")),
    q(sb.from("identity_merge").select("*").order("merge_id")),
    q(sb.from("contact").select("contact_id, display_name")),
  ]);
  const name = Object.fromEntries(contacts.map((c) => [c.contact_id, c.display_name]));
  const who = (id) => (
    <a href={`/contacts/${id}`}>#{id} {name[id] || "(no name)"}</a>
  );

  return (
    <section>
      <h1>The identity rule</h1>
      <p className="lead">
        When are two rows the same person? Every person gets an ID minted here. Emails and phones are only the
        evidence we use to find them. The rule runs in passes, strongest evidence first. A row resolved by one pass is
        never looked at again, so running it twice changes nothing.
      </p>

      <div className="table-wrap" style={{ marginTop: 14 }}>
        <table className="pass-table">
          <thead><tr><th>Pass</th><th>Rule</th><th>Decision</th><th className="num">Result</th></tr></thead>
          <tbody>
            <tr><td>1</td><td>Exact match on cleaned email (trimmed, lower-case)</td><td>Merge automatically</td><td className="num">{s.pass1_email} rows attached</td></tr>
            <tr><td>2</td><td>Row has no email: exact match on cleaned phone (+34XXXXXXXXX), only if that phone belongs to exactly one person</td><td>Merge automatically</td><td className="num">{s.pass2_phone} rows attached</td></tr>
            <tr><td>3</td><td>Two people share a phone but have different emails</td><td>Same first name: merge <strong>and flag</strong>. Different first names: <strong>refuse</strong>, send to review (a family sharing a number)</td><td className="num">{s.pass3_merged} merged · {s.pass3_refused} refused</td></tr>
            <tr><td>4</td><td>Same cleaned name, no email or phone in common</td><td><strong>Never merge.</strong> Send to a human</td><td className="num">{s.pass4_review} pairs queued</td></tr>
            <tr><td>5</td><td>Nothing matched</td><td>Its own contact, counted</td><td className="num">{s.pass5_singletons} people with a single row</td></tr>
          </tbody>
        </table>
      </div>

      <div className="notice">
        <strong>The sentence:</strong> of {s.raw_rows} rows that arrived, {s.exact_duplicates} were exact duplicates.
        Of the {s.distinct_rows} distinct rows, {s.new_contact_rows} created a person, {s.pass1_email} attached on email
        and {s.pass2_phone} on phone. Then {s.pass3_merged} people were merged because they shared a phone (flagged),{" "}
        {s.pass3_refused} shared phones were refused, and {s.pass4_review} same-name pairs wait for review. Result:{" "}
        <strong>{s.live_contacts} real people</strong>.
      </div>

      <h2>Why the name rule never merges on its own</h2>
      <p>
        Names are not identifiers. Two different clients can easily both be called María García, and merging them
        mixes their consent, their history and their money. A wrong merge is worse than a missed
        one: a missed match costs a duplicate row; a wrong one can send a message to someone who never agreed to it.
        So pass 4 only queues the pair for a person at the studio to check.
      </p>

      <h2>Graded against the answer key</h2>
      <p className="muted small">
        The fake data generator wrote down who every row really belongs to (<code>data/_truth</code>). This compares the rule&rsquo;s result with that key.
      </p>
      <div className="grid grid-4">
        <div className="card stat"><div className="num">{t.true_people}</div><div className="label">real people (key)</div></div>
        <div className="card stat"><div className="num">{t.crm_contacts}</div><div className="label">people in the CRM</div></div>
        <div className="card stat"><div className="num">{t.people_split}</div><div className="label">real people split in two</div><div className="of">no shared email/phone, or only a name in common</div></div>
        <div className="card stat"><div className="num">{t.contacts_mixing_people}</div><div className="label">contacts mixing two people</div><div className="of">shared family emails, all flagged for review</div></div>
      </div>

      <h2>Merges (old IDs still resolve)</h2>
      <div className="table-wrap">
        <table>
          <thead><tr><th>Survivor</th><th>Merged ID</th><th>Rule</th><th>Evidence</th><th>When</th></tr></thead>
          <tbody>
            {merges.map((m) => (
              <tr key={m.merge_id}>
                <td>{who(m.survivor_id)}</td>
                <td><a href={`/contacts/${m.merged_id}`}>#{m.merged_id}</a></td>
                <td><code>{m.rule}</code> {m.flagged && <span className="badge warn">flagged</span>}</td>
                <td className="small">{m.evidence}</td>
                <td className="small">{day(m.merged_at)}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      <h2>Review queue ({reviews.filter((r) => r.status === "pending").length} pending)</h2>
      <div className="table-wrap">
        <table>
          <thead><tr><th>Why</th><th>Contact</th><th>Possibly the same as</th><th>Evidence</th></tr></thead>
          <tbody>
            {reviews.map((r) => (
              <tr key={r.review_id}>
                <td className="small">{REASONS[r.reason] || r.reason}</td>
                <td>{who(r.contact_a)}</td>
                <td>{r.contact_b ? who(r.contact_b) : <span className="muted">—</span>}</td>
                <td className="small">{r.evidence}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </section>
  );
}
