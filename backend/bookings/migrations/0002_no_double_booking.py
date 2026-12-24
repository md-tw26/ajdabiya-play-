"""The rule that makes a double booking impossible.

`EXCLUDE` is like UNIQUE for ranges: PostgreSQL refuses a row when another row
has the same pitch *and* a period that overlaps (`&&`). It is checked by the
database itself at the moment of writing, so no two requests can slip past it.
Bookings that end when the next one starts do not overlap.

Ranges can be compared for overlap out of the box, ids cannot without an
extension. Writing the pitch's id as a range of one id avoids the extension,
which keeps the rule working on every PostgreSQL, the small built-in one too.
"""

from django.db import migrations

ADD = """
CREATE TYPE uuidrange AS RANGE (subtype = uuid);

ALTER TABLE bookings_booking ADD CONSTRAINT booking_no_overlap
EXCLUDE USING gist (
    uuidrange(venue_id, venue_id, '[]') WITH &&,
    period WITH &&
) WHERE (state IN ('held', 'confirmed', 'blocked', 'noShow'));
"""
REMOVE = """
ALTER TABLE bookings_booking DROP CONSTRAINT booking_no_overlap;
DROP TYPE uuidrange;
"""


class Migration(migrations.Migration):
    dependencies = [("bookings", "0001_initial")]
    operations = [migrations.RunSQL(ADD, REMOVE)]
