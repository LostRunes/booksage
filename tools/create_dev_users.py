"""Create the demo logins (email + password, already confirmed). Safe to re-run.
The role comes from the school ID (see supabase/migrations/002_school_ids.sql), not from here."""
from supa import call

PASSWORD = "BookSage#2026"
USERS = [
    ("student@booksage.demo", "Maya Johnson", "STU-BADGYN", "🌱"),
    ("student2@booksage.demo", "Leo Martinez", "STU-MA96ET", "🍉"),
    ("student3@booksage.demo", "Ava Chen", "STU-VYMFXW", "🌸"),
    ("teacher@booksage.demo", "Ms. Rivera", "TCH-PVM7E9", "🍵"),
]

existing = {u["email"]: u for u in call("GET", "/auth/v1/admin/users?per_page=200")["users"]}
for email, name, school_id, emoji in USERS:
    meta = {"full_name": name, "school_id": school_id, "avatar_emoji": emoji}
    if email in existing:
        call("PUT", f"/auth/v1/admin/users/{existing[email]['id']}",
             {"password": PASSWORD, "user_metadata": meta, "email_confirm": True})
        print("updated", email)
    else:
        call("POST", "/auth/v1/admin/users",
             {"email": email, "password": PASSWORD, "email_confirm": True, "user_metadata": meta})
        print("created", email)
print("password for all:", PASSWORD)
