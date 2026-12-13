import { db, q } from "@/lib/db";

export const dynamic = "force-dynamic";

export default async function Home() {
  const s = await q(db().rpc("resolution_summary"));

  return (
    <section>
      <h1>Aguja Negra · one customer, one record</h1>
      <p className="lead">
        A tattoo shop needs a CRM (Customer Relationship Management) system to manage client information,
        appointments, and customer enquiries efficiently. It helps the shop keep track of clients&rsquo; tattoo
        preferences, previous sessions, deposits, and upcoming bookings, ensuring a more personalised experience.
        A CRM also improves communication, saves time on administrative tasks, and helps build long-term
        relationships with customers, ultimately increasing customer satisfaction and business growth.
      </p>
      <p className="lead">
        <strong>What Aguja Negra cannot do today.</strong> Each visit lands in a different place: the booking app
        knows people by email and phone, the online aftercare shop only by email, and the paper flash-day sheets
        only by a name and a mobile. So the studio counts the same person two or three times, cannot tell who is due
        a touch-up, and cannot say how many of its &ldquo;customers&rdquo; it is legally allowed to email. This CRM
        gives every person one ID, minted here, and hangs everything they did, from every source, off that ID.
      </p>

      <div className="grid grid-4" style={{ marginTop: 20 }}>
        <div className="card stat">
          <div className="num">{s.raw_rows}</div>
          <div className="label">rows arrived</div>
          <div className="of">from 3 sources, {s.exact_duplicates} of them exact duplicates</div>
        </div>
        <div className="card stat">
          <div className="num">{s.live_contacts}</div>
          <div className="label">real people</div>
          <div className="of">after resolving {s.distinct_rows} distinct rows</div>
        </div>
        <div className="card stat">
          <div className="num">{s.pass3_merged}</div>
          <div className="label">merges flagged</div>
          <div className="of">same phone, two emails (the old IDs still resolve)</div>
        </div>
        <div className="card stat">
          <div className="num">{s.review_pending}</div>
          <div className="label">waiting for a human</div>
          <div className="of">possible matches we refuse to guess</div>
        </div>
      </div>

      <h2>What you can do here</h2>
      <div className="grid grid-2">
        <a className="card" href="/contacts">
          <strong>Contacts →</strong>
          <p className="muted small">Search every person. Open one to see all three sources joined on a single timeline.</p>
        </a>
        <a className="card" href="/segments">
          <strong>Segments →</strong>
          <p className="muted small">Build an audience as a rule, watch the count change live, save it, export it. Non-consented people can never get in.</p>
        </a>
        <a className="card" href="/quality">
          <strong>Data quality →</strong>
          <p className="muted small">Six numbers, each with its denominator, computed live from the data.</p>
        </a>
        <a className="card" href="/identity">
          <strong>Identity rule →</strong>
          <p className="muted small">The rule that decides when two rows are one person, its count per pass, and the review queue.</p>
        </a>
      </div>
    </section>
  );
}
