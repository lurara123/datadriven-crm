// Server-only database access.
// The secret key is read from an environment variable that is NOT prefixed with
// NEXT_PUBLIC_, so Next.js never sends it to the browser. Only server components,
// server actions and route handlers import this file.
import { createClient } from "@supabase/supabase-js";

let client;

export function db() {
  const url = process.env.SUPABASE_URL;
  const key = process.env.SUPABASE_SECRET_KEY;
  if (!url || !key) {
    throw new Error(
      "Missing SUPABASE_URL or SUPABASE_SECRET_KEY. Add them in Vercel → Settings → Environment Variables and redeploy."
    );
  }
  if (!client) client = createClient(url, key, { auth: { persistSession: false } });
  return client;
}

// Run a query and throw a readable error instead of silently returning nothing.
export async function q(promise) {
  const { data, error } = await promise;
  if (error) throw new Error(error.message);
  return data;
}
