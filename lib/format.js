export function eur(n) {
  if (n === null || n === undefined) return "—";
  return new Intl.NumberFormat("es-ES", { style: "currency", currency: "EUR", maximumFractionDigits: 0 }).format(Number(n));
}

export function day(d) {
  if (!d) return "—";
  return new Intl.DateTimeFormat("en-GB", { day: "2-digit", month: "short", year: "numeric", timeZone: "Europe/Madrid" }).format(new Date(d));
}

export function pct(part, whole) {
  if (!whole) return "—";
  return `${((100 * Number(part)) / Number(whole)).toFixed(1)}%`;
}

export const STAGES = {
  prospect: "Prospect",
  first_timer: "First-timer",
  collector: "Collector",
  lapsed: "Lapsed",
};

export const SOURCES = { bookings: "Booking app", shop: "Online shop", flash: "Flash-day sheet" };

export const METHODS = {
  new_contact: "Created this contact (nothing matched yet)",
  email_exact: "Pass 1 · same email",
  phone_exact: "Pass 2 · same phone, no email",
};

export const TYPES = {
  consultation: "Consultation",
  tattoo_session: "Tattoo session",
  touch_up: "Touch-up",
  no_show: "No-show",
  cancelled: "Cancelled",
  shop_order: "Shop order",
  flash_tattoo: "Flash tattoo",
};
