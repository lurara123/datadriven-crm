"""
Generate the three invented source files for Aguja Negra (a fictional tattoo studio)
plus an answer key of every defect injected on purpose.

Everything here is fictional: names are combined at random from common Spanish
first names and surnames, emails use the reserved example.com / example.org /
example.net domains, and phone numbers are random.

Run:  python3 scripts/generate_data.py
Out:  data/bookings.csv, data/shop_orders.csv, data/flash_day_sheets.csv,
      data/_truth/truth_rows.csv, data/_truth/defects.md
"""
import csv
import random
import unicodedata
from datetime import datetime, timedelta
from pathlib import Path

random.seed(20261213)
ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data"
TRUTH = DATA / "_truth"
TRUTH.mkdir(parents=True, exist_ok=True)

FIRST = ["María", "Lucía", "Sofía", "Martina", "Paula", "Julia", "Carmen", "Ana", "Laura", "Elena",
         "Irene", "Sara", "Noa", "Alba", "Claudia", "Marta", "Andrea", "Nerea", "Inés", "Valeria",
         "Hugo", "Martín", "Lucas", "Mateo", "Leo", "Daniel", "Pablo", "Álvaro", "Adrián", "David",
         "Javier", "Diego", "Sergio", "Iván", "Raúl", "Óscar", "Jorge", "Rubén", "Marcos", "Andrés",
         "Íker", "Gonzalo", "Nico", "Aitana", "Jimena", "Ainhoa", "Rocío", "Begoña", "Ramón", "Tomás"]
LAST = ["García", "Fernández", "González", "Rodríguez", "López", "Martínez", "Sánchez", "Pérez",
        "Gómez", "Martín", "Jiménez", "Ruiz", "Hernández", "Díaz", "Moreno", "Muñoz", "Álvarez",
        "Romero", "Alonso", "Gutiérrez", "Navarro", "Torres", "Domínguez", "Vázquez", "Ramos",
        "Gil", "Ramírez", "Serrano", "Blanco", "Molina", "Morales", "Suárez", "Ortega", "Delgado",
        "Castro", "Ortiz", "Rubio", "Marín", "Sanz", "Núñez", "Iglesias", "Medina", "Garrido",
        "Cortés", "Castillo", "Santos", "Lozano", "Guerrero", "Cano", "Prieto"]
DOMAINS = ["example.com", "example.org", "example.net"]
ARTISTS = ["Vera", "Kenji", "Lola", "Bastian"]
STYLES = ["fine line", "blackwork", "neo-traditional", "lettering", "realism", "botanical"]
AREAS = ["forearm", "upper arm", "back", "ankle", "ribs", "calf", "shoulder", "wrist"]
PRODUCTS = [("Aftercare balm 50ml", 14.0), ("Aftercare balm 100ml", 22.0), ("Fragrance-free wash", 9.5),
            ("SPF50 tattoo stick", 16.0), ("Studio tote bag", 18.0), ("Signed flash print", 35.0),
            ("Gift card 50", 50.0), ("Gift card 100", 100.0)]
START = datetime(2023, 1, 9)
END = datetime(2026, 12, 10)


def strip_accents(s):
    return "".join(c for c in unicodedata.normalize("NFD", s) if unicodedata.category(c) != "Mn")


def rand_date(a=START, b=END):
    d = a + timedelta(seconds=random.randint(0, int((b - a).total_seconds())))
    return d.replace(hour=random.choice([10, 11, 12, 13, 16, 17, 18, 19]), minute=random.choice([0, 30]), second=0)


def new_phone(used):
    while True:
        p = random.choice("67") + "".join(random.choice("0123456789") for _ in range(8))
        if p not in used:
            used.add(p)
            return p


def fmt_phone(p):
    """Write the same Spanish mobile in one of the ways people actually type it."""
    style = random.random()
    if style < 0.35:
        return f"{p[0:3]} {p[3:6]} {p[6:9]}"
    if style < 0.55:
        return p
    if style < 0.70:
        return f"+34 {p[0:3]} {p[3:5]} {p[5:7]} {p[7:9]}"
    if style < 0.82:
        return f"{p[0:3]}-{p[3:6]}-{p[6:9]}"
    if style < 0.92:
        return f"0034{p}"
    return f"({p[0:3]}) {p[3:6]} {p[6:9]}"


def messy_email(e):
    """Same address, typed inconsistently."""
    r = random.random()
    if r < 0.25:
        return e.upper()
    if r < 0.45:
        return e.capitalize() + " "
    if r < 0.55:
        return "  " + e
    return e


def messy_name(n):
    r = random.random()
    if r < 0.3:
        return strip_accents(n).upper()
    if r < 0.45:
        return n.upper()
    if r < 0.6:
        return strip_accents(n)
    if r < 0.7:
        return n.replace(" ", "  ")
    return n


used_phones, used_emails = set(), set()


def make_person(pid, with_email=True):
    first, last = random.choice(FIRST), random.choice(LAST)
    email = None
    if with_email:
        while True:
            local = strip_accents(f"{first}.{last}").lower()
            local = random.choice([local, local + str(random.randint(1, 99)), local.replace(".", "_"),
                                   strip_accents(first[0] + last).lower() + str(random.randint(70, 99))])
            email = f"{local}@{random.choice(DOMAINS)}"
            if email not in used_emails:
                used_emails.add(email)
                break
    return {"pid": f"T{pid:04d}", "first": first, "last": last, "name": f"{first} {last}",
            "email": email, "phone": new_phone(used_phones),
            "artist": random.choice(ARTISTS), "style": random.choice(STYLES),
            "opt_in": random.random() < 0.62, "whatsapp_ok": random.random() < 0.55}


people = []
pid = 1
def add(n, **kw):
    global pid
    out = []
    for _ in range(n):
        p = make_person(pid, **kw)
        pid += 1
        people.append(p)
        out.append(p)
    return out

# --- Who exists --------------------------------------------------------------
clients = add(150)                 # booked at least one appointment
prospect_bookers = add(32)         # booked a consultation, never got tattooed
shop_only = add(40)                # bought aftercare/merch online, never booked
walkins = add(56, with_email=False)  # only ever came to a flash day (no email on paper)
shop_and_walkin = add(5)           # shop online AND a flash walk-in, but never booked: no shared key

truth = []          # (source, row_id, pid)
defects = {}
def count(k, n=1):
    defects[k] = defects.get(k, 0) + n

bookings, shop, flash = [], [], []
bk_id, sh_id, fl_id = 10001, 50001, 90001

# Twelve clients who used two different emails with the same phone
two_email_clients = random.sample(clients[:100], 12)
for p in two_email_clients:
    while True:
        alt = strip_accents(f"{p['first'][0]}{p['last']}").lower() + str(random.randint(100, 999)) + "@" + random.choice(DOMAINS)
        if alt not in used_emails:
            used_emails.add(alt); p["alt_email"] = alt; break

# Two households: a second, different person sharing a phone with a client
households = []
for host in random.sample(clients[100:125], 2):
    other = add(1)[0]
    other["last"] = host["last"]; other["name"] = f"{other['first']} {other['last']}"
    if other["first"] == host["first"]:
        other["first"] = "Tomás" if host["first"] != "Tomás" else "Begoña"; other["name"] = f"{other['first']} {other['last']}"
    other["phone"] = host["phone"]
    households.append((host, other))
    clients.append(other)
count("households: two different people sharing one phone, different emails and first names", 2)

# Three couples sharing one family email (different people!)
shared_email_pairs = []
for host in random.sample(clients[125:150], 3):
    other = add(1)[0]
    other["last"] = host["last"]; other["name"] = f"{other['first']} {other['last']}"
    if other["first"] == host["first"]:
        other["first"] = "Ramón" if host["first"] != "Ramón" else "Elena"; other["name"] = f"{other['first']} {other['last']}"
    fam = f"familia.{strip_accents(host['last']).lower()}{random.randint(10,99)}@{random.choice(DOMAINS)}"
    host["email"] = fam; other["email"] = fam
    shared_email_pairs.append((host, other))
    clients.append(other)
count("shared family email: two different people booking with the same address", 3)

# --- Bookings -----------------------------------------------------------------
def booking_row(p, service, when, status, email_override=None, piece=None):
    global bk_id
    price = {"consultation": 0, "touch_up": 0}.get(service, random.choice([90, 120, 150, 180, 220, 280, 350, 450, 600]))
    deposit = 0 if service == "touch_up" else random.choice([30, 50])
    email = email_override if email_override is not None else (p["email"] or "")
    row = {"booking_id": f"BK{bk_id}", "client_name": messy_name(p["name"]) if random.random() < 0.3 else p["name"],
           "email": messy_email(email) if email else "", "phone": fmt_phone(p["phone"]),
           "artist": p["artist"] if random.random() < 0.8 else random.choice(ARTISTS),
           "service": service, "style": p["style"], "body_area": random.choice(AREAS),
           "piece_ref": piece or "", "booked_at": when.strftime("%Y-%m-%d %H:%M"),
           "status": status, "deposit_eur": f"{deposit:.2f}", "price_eur": f"{price:.2f}",
           "marketing_opt_in": ("yes" if p["opt_in"] else "no") if random.random() < 0.85 else ""}
    bk_id += 1
    bookings.append(row); truth.append(("bookings", row["booking_id"], p["pid"]))
    return row

for p in clients:
    when = rand_date(START, END - timedelta(days=40))
    if random.random() < 0.5 or p in prospect_bookers:
        booking_row(p, "consultation", when, "completed")
    n_sessions = random.choices([1, 2, 3, 4], weights=[60, 25, 10, 5])[0]
    piece = f"PC-{random.randint(1000, 9999)}"
    for i in range(n_sessions):
        when = when + timedelta(days=random.randint(14, 160))
        if when > END:
            break
        status = random.choices(["completed", "no_show", "cancelled"], weights=[88, 6, 6])[0]
        booking_row(p, "session", when, status, piece=piece)
        if random.random() < 0.15 and when + timedelta(days=45) < END:
            booking_row(p, "touch_up", when + timedelta(days=random.randint(35, 60)), "completed", piece=piece)

for p in prospect_bookers:
    booking_row(p, "consultation", rand_date(), random.choice(["completed", "completed", "no_show"]))

# A cohort of recent first-timers (first tattoo in the last ~3 months), so the
# onboarding and touch-up audiences are not empty
recent = add(24)
for p in recent:
    first = END - timedelta(days=random.randint(12, 95))
    if random.random() < 0.6:
        booking_row(p, "consultation", first - timedelta(days=random.randint(10, 30)), "completed")
    booking_row(p, "session", first.replace(hour=random.choice([11, 16, 18])), "completed", piece=f"PC-{random.randint(1000, 9999)}")
clients.extend(recent)

# The two-email clients: their later bookings use the alternative address (same phone)
for p in two_email_clients:
    rows = [r for r, t in zip(bookings, truth) if t[2] == p["pid"]]
    if len(rows) == 1:  # make sure they have a second booking to carry the second email
        booking_row(p, "session", datetime.strptime(rows[0]["booked_at"], "%Y-%m-%d %H:%M") + timedelta(days=30), "completed")
        rows = [r for r, t in zip(bookings, truth) if t[2] == p["pid"]]
    for r in rows[1:]:
        r["email"] = messy_email(p["alt_email"])
count("clients who used two different emails with the same phone (bookings)", len(two_email_clients))

# Pad / trim bookings to exactly 392 unique rows
while len(bookings) < 392:
    booking_row(random.choice(clients), "session", rand_date(), "completed")
while len(bookings) > 392:
    prot = {q["pid"] for q in two_email_clients} | {h["pid"] for pair in households + shared_email_pairs for h in pair}
    for i in range(len(bookings) - 1, -1, -1):
        t = truth[i]
        if t[2] not in prot and bookings[i]["service"] != "consultation" and sum(1 for x in truth if x[2] == t[2]) > 2:
            bookings.pop(i); truth.pop(i); break
    else:
        raise SystemExit("cannot trim bookings")

# 25 booking rows with an empty email (phone still present)
protected = {p["pid"] for p in two_email_clients} | {h["pid"] for pair in households for h in pair}
candidates = [i for i, t in enumerate(truth) if t[0] == "bookings" and t[2] not in protected
              and bookings[i]["email"].strip()]
for i in random.sample(candidates, 25):
    bookings[i]["email"] = ""
count("booking rows with an empty email (phone still there)", 25)

# 4 invalid emails, 3 invalid phones in bookings
for i in random.sample([i for i in candidates if bookings[i]["email"]], 4):
    bookings[i]["email"] = random.choice(["n/a", "sin email", "no-tiene", "laura.gomez@example"])
count("booking rows with an unusable email (e.g. 'n/a', missing domain ending)", 4)
for i in random.sample([i for i in candidates if bookings[i]["email"]], 3):
    bookings[i]["phone"] = bookings[i]["phone"].replace(" ", "")[:-2]
count("booking rows with a phone that is too short to be valid", 3)

# --- Shop orders (email only: no name, no phone) -------------------------------
def shop_row(p, email):
    global sh_id
    prod, price = random.choice(PRODUCTS)
    row = {"order_id": f"WEB-{sh_id}", "customer_email": messy_email(email),
           "ordered_at": rand_date().strftime("%d/%m/%Y"), "product": prod,
           "qty": "1", "amount_eur": f"{price:.2f}",
           "newsletter": ("true" if p["opt_in"] else "false") if random.random() < 0.9 else ""}
    sh_id += 1
    shop.append(row); truth.append(("shop", row["order_id"], p["pid"]))

shop_buyers = random.sample([c for c in clients if c["email"]], 58)
for p in shop_buyers:
    shop_row(p, p.get("alt_email") if p.get("alt_email") and random.random() < 0.5 else p["email"])
for p in shop_only:
    for _ in range(random.choice([1, 1, 2])):
        shop_row(p, p["email"])
for p in shop_and_walkin:
    shop_row(p, p["email"])
while len(shop) < 146:
    p = random.choice(shop_buyers + shop_only); shop_row(p, p["email"])
shop = shop[:146]; truth = [t for t in truth if t[0] != "shop" or t[1] in {r["order_id"] for r in shop}]

# --- Flash-day sheets (paper, typed up later: name + mobile, NO email) --------
FLASH_DAYS = [datetime(2023, 10, 28), datetime(2024, 3, 16), datetime(2024, 10, 26), datetime(2025, 5, 17),
              datetime(2025, 10, 25), datetime(2026, 4, 18), datetime(2026, 10, 31)]
FLASH = ["swallow", "dagger", "moth", "snake", "rose", "eye", "moon", "anchor", "cherry", "spider web"]

def flash_row(p, name=None, phone=None, day=None):
    global fl_id
    day = day or random.choice(FLASH_DAYS)
    row = {"sheet_id": f"FL-{fl_id}", "full_name": name if name is not None else messy_name(p["name"]),
           "mobile": phone if phone is not None else fmt_phone(p["phone"]),
           "design": random.choice(FLASH), "artist": random.choice(ARTISTS),
           "flash_date": day.strftime("%d/%m/%Y"), "price_eur": f"{random.choice([60, 70, 80, 90, 100]):.2f}",
           "whatsapp_ok": ("Y" if p["whatsapp_ok"] else "N") if random.random() < 0.8 else ""}
    fl_id += 1
    flash.append(row); truth.append(("flash", row["sheet_id"], p["pid"]))
    return row

flash_clients = random.sample([c for c in clients if c not in two_email_clients], 24)
for p in flash_clients:
    flash_row(p)
for p in walkins:
    flash_row(p)
    if random.random() < 0.18:
        flash_row(p)
for p in shop_and_walkin:
    flash_row(p)
count("people who bought in the online shop AND came to a flash day but never booked: no shared identifier exists", 5)

# Same person, NEW phone number at a flash day (only the name links them) -> should go to review
same_person_new_phone = random.sample([c for c in clients if c not in flash_clients and c not in two_email_clients], 4)
for p in same_person_new_phone:
    flash_row(p, name=p["name"], phone=fmt_phone(new_phone(used_phones)))
count("clients who came to a flash day with a NEW phone number (only the name matches)", 4)

# Different people who just share a common name with a client -> review, must NOT merge
namesakes = []
for host in random.sample([c for c in clients if c not in same_person_new_phone], 4):
    twin = add(1, with_email=False)[0]
    twin["first"], twin["last"], twin["name"] = host["first"], host["last"], host["name"]
    walkins.append(twin); namesakes.append((host, twin))
    flash_row(twin, name=twin["name"])
count("different people at a flash day with exactly the same name as an existing client", 4)

# 8 rows where the phone was written in the name box and the mobile box left empty
for p in random.sample(walkins[:56], 8):
    flash_row(p, name=fmt_phone(p["phone"]), phone="")
count("flash rows with a phone typed into the name field (mobile left empty)", 8)

while len(flash) < 117:
    flash_row(random.choice(walkins))
assert len(flash) == 117, len(flash)

# 3 impossible dates on the flash sheets
for i in random.sample(range(len(flash)), 3):
    flash[i]["flash_date"] = random.choice(["31/02/2025", "00/10/2024", "2024-13-26"])
count("flash rows with an impossible date (e.g. 31/02/2025)", 3)

count("date formats: bookings use yyyy-mm-dd hh:mm, shop and flash use dd/mm/yyyy", 1)

# --- 15 exact duplicate rows (same ID, same everything) -------------------------
for src, rows, k in (("bookings", bookings, 8), ("shop", shop, 4), ("flash", flash, 3)):
    for r in random.sample(rows, k):
        rows.append(dict(r))
count("exact duplicate rows (8 bookings, 4 shop, 3 flash)", 15)

# --- Write ----------------------------------------------------------------------
def write(name, rows):
    with open(DATA / name, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
        w.writeheader(); w.writerows(rows)

random.shuffle(bookings)
bookings.sort(key=lambda r: r["booked_at"])
write("bookings.csv", bookings)
write("shop_orders.csv", shop)
write("flash_day_sheets.csv", flash)

with open(TRUTH / "truth_rows.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.writer(f); w.writerow(["source_name", "source_row_id", "true_person"])
    for t in sorted(set(truth)):
        w.writerow(t)

pids_by_src = {}
for s, _, p in set(truth):
    pids_by_src.setdefault(p, set()).add(s)
multi = sum(1 for v in pids_by_src.values() if len(v) > 1)

with open(TRUTH / "defects.md", "w", encoding="utf-8") as f:
    f.write("# Answer key: defects injected on purpose\n\n")
    f.write("Generated by `scripts/generate_data.py` (random seed 20261213). All people are invented.\n\n")
    f.write(f"- Rows: bookings {len(bookings)}, shop {len(shop)}, flash {len(flash)} = {len(bookings)+len(shop)+len(flash)}\n")
    f.write(f"- Real (invented) people behind those rows: {len(pids_by_src)}\n")
    f.write(f"- People who appear in more than one file: {multi}\n\n")
    f.write("| Defect | Count |\n|---|---|\n")
    for k, v in defects.items():
        f.write(f"| {k} | {v} |\n")
    f.write("\nAlso everywhere: mixed-case emails with stray spaces, names with/without accents and in capitals, "
            "and phones written as `612 345 678`, `+34 612 34 56 78`, `612-345-678`, `0034612345678`, `(612) 345 678`.\n")

print(f"bookings {len(bookings)}  shop {len(shop)}  flash {len(flash)}  people {len(pids_by_src)}  multi-file {multi}")
for k, v in defects.items():
    print(f"  {v:>3}  {k}")
