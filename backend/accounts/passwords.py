import re

from django.core.exceptions import ValidationError


class LettersAndDigitsValidator:
    """The same rule the app shows while typing: 8 or more, letters and digits."""

    def validate(self, password, user=None):
        if len(password) < 8:
            raise ValidationError("كلمة المرور أقصر من 8 خانات.", code="short_password")
        if not re.search(r"[A-Za-z]", password) or not re.search(r"\d", password):
            raise ValidationError("استعمل حروفاً وأرقاماً معاً.", code="weak_password")

    def get_help_text(self):
        return "8 خانات أو أكثر، فيها حروف وأرقام."
