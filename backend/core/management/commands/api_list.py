"""Writes docs/API.md from the code: python manage.py api_list"""

from django.conf import settings
from django.core.management.base import BaseCommand
from drf_spectacular.generators import SchemaGenerator

GROUPS = {
    "الإعداد والصحة": ("setup", "health"),
    "التسجيل والدخول": ("auth",),
    "حسابي والناس": ("me", "people", "follow-requests"),
    "المنشورات والقصص": ("posts", "recruit-requests", "comments", "tags", "stories", "uploads"),
    "البحث": ("search",),
    "الملاعب والحجز": ("venues", "availability", "bookings"),
    "إدارة الملعب (صاحبه وموظفوه)": ("manage",),
    "المحفظة والدفع": ("wallet", "payments"),
    "الفرق": ("teams",),
    "المباريات والتحديات": ("matches", "challenges"),
    "البطولات": ("tournaments",),
    "الرسائل": ("threads", "messages"),
    "الإشعارات والدعم": ("notifications", "tickets"),
}

# \u200e keeps an address in its order inside an Arabic line.
HEAD = """<div dir="rtl">

# عناوين الخادم (API)

كل العناوين تبدأ بـ \u200e`/api/v1`. الصفحة نفسها تفاعلية على الخادم: \u200e`/api/docs/`\u200e.

- **الدخول:** أرسل المفتاح مع كل طلب: `Authorization: Bearer <access>`\u200e. العناوين المعلّمة بـ «نعم» تعمل للزائر أيضاً.
- **الأخطاء** كلها بشكل واحد: \u200e`{"error": {"code": "slot_taken", "message": "…"}}`\u200e. التطبيق يختار جملته من `code`.
- **الأوقات** بصيغة ISO 8601، و**المبالغ** دنانير صحيحة.
- **الاتصال اللحظي:** `ws(s)://<server>/ws/`\u200e، وأول رسالة \u200e`{"type": "hello", "access": "<access>"}`\u200e.
- هذا الملف مولّد من الكود: `python manage.py api_list` (%d عنواناً).

</div>
"""  # noqa: E501


class Command(BaseCommand):
    help = "Writes the list of addresses to docs/API.md, from the code itself."

    def handle(self, **options):
        rows: dict[str, list[str]] = {name: [] for name in GROUPS}
        paths = SchemaGenerator().get_schema(request=None, public=True)["paths"]
        for path, methods in paths.items():
            short = path.replace("/api/v1", "")
            first = short.split("/")[1]
            group = next(name for name, parts in GROUPS.items() if first in parts)
            for method, about in methods.items():
                text = (about.get("summary") or about.get("description") or "").split("\n\n")[0]
                text = " ".join(text.split()).replace("|", "/")
                guests = "نعم" if not about.get("security") or {} in about["security"] else ""
                rows[group].append(f"| {method.upper()} | `{short}` | {text} | {guests} |")
        out = HEAD % sum(map(len, rows.values()))
        for name, lines in rows.items():
            out += f"\n## {name}\n\n| الطريقة | العنوان | ما يفعله | للزائر |\n|---|---|---|---|\n"
            out += "\n".join(lines) + "\n"
        file = settings.BASE_DIR.parent / "docs" / "API.md"
        file.parent.mkdir(exist_ok=True)
        file.write_text(out, encoding="utf-8")
        self.stdout.write(f"{file}: {sum(map(len, rows.values()))}")
