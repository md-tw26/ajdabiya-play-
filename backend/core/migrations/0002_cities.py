"""The cities the app starts with, and their districts."""

from django.db import migrations

GENERIC = [
    ("centre", "وسط المدينة", "City centre"),
    ("east", "الحي الشرقي", "East side"),
    ("west", "الحي الغربي", "West side"),
]
CITIES = [
    ("ajdabiya", "أجدابيا", "Ajdabiya", 30.7554, 20.2263, [
        ("centre", "وسط المدينة", "Downtown"),
        ("east", "الحي الشرقي", "East side"),
        ("west", "الحي الغربي", "West side"),
        ("south", "الحي الجنوبي", "South side"),
        ("benghazi-road", "طريق بنغازي", "Benghazi road"),
        ("industrial", "المنطقة الصناعية", "Industrial area"),
    ]),
    ("benghazi", "بنغازي", "Benghazi", 32.1167, 20.0667, GENERIC),
    ("brega", "البريقة", "Brega", 30.4081, 19.5744, GENERIC),
    ("tripoli", "طرابلس", "Tripoli", 32.8872, 13.1913, GENERIC),
    ("misrata", "مصراتة", "Misrata", 32.3754, 15.0925, GENERIC),
    ("sirte", "سرت", "Sirte", 31.2089, 16.5887, GENERIC),
    ("tobruk", "طبرق", "Tobruk", 32.0836, 23.9764, GENERIC),
    ("albayda", "البيضاء", "Al Bayda", 32.7627, 21.7551, GENERIC),
    ("sabha", "سبها", "Sabha", 27.0377, 14.4283, GENERIC),
    ("zawiya", "الزاوية", "Zawiya", 32.7571, 12.7278, GENERIC),
    ("other", "مدينة أخرى", "Another city", None, None, GENERIC),
]  # fmt: skip


def add(apps, schema_editor):
    City, District = apps.get_model("core", "City"), apps.get_model("core", "District")
    for position, (slug, ar, en, lat, lng, districts) in enumerate(CITIES):
        city = City.objects.create(
            slug=slug, name_ar=ar, name_en=en, latitude=lat, longitude=lng, position=position
        )
        District.objects.bulk_create(
            [
                District(city=city, slug=s, name_ar=a, name_en=e, position=i)
                for i, (s, a, e) in enumerate(districts)
            ]
        )


class Migration(migrations.Migration):
    dependencies = [("core", "0001_initial")]
    operations = [migrations.RunPython(add, migrations.RunPython.noop)]
