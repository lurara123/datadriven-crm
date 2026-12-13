import { db, q } from "@/lib/db";

export const dynamic = "force-dynamic";

// Minimum fields for a campaign. Everything else stays inside the CRM on purpose.
function cell(v) {
  const s = v === null || v === undefined ? "" : String(v);
  return /[",\n]/.test(s) ? `"${s.replaceAll('"', '""')}"` : s;
}

export async function GET(_req, { params }) {
  const { id: raw } = await params;
  const id = Number(raw);
  const [seg] = await q(db().from("segment").select("*").eq("segment_id", id));
  if (!seg) return new Response("Segment not found", { status: 404 });

  const channel = seg.criteria.channel === "whatsapp" ? "whatsapp" : "email";
  const members = await q(db().rpc("segment_members", { criteria: seg.criteria }));

  const lines = [["contact_id", "first_name", "channel", "address"].join(",")];
  for (const m of members) {
    const address = channel === "email" ? m.email_norm : (m.phones || [])[0];
    lines.push([m.contact_id, m.first_name, channel, address].map(cell).join(","));
  }
  const slug = seg.name.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
  return new Response(lines.join("\n") + "\n", {
    headers: {
      "Content-Type": "text/csv; charset=utf-8",
      "Content-Disposition": `attachment; filename="segment-${id}-${slug}.csv"`,
      "Cache-Control": "no-store",
    },
  });
}
