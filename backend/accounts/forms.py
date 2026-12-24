from rest_framework import serializers

from accounts.models import (
    SIGN_UP_ROLES,
    Foot,
    Level,
    MessagePolicy,
    Position,
    username_rule,
)


class DeviceIn(serializers.Serializer):
    device = serializers.CharField(max_length=80, required=False, default="", allow_blank=True)
    platform = serializers.CharField(max_length=20, required=False, default="", allow_blank=True)


class SignInForm(DeviceIn):
    identifier = serializers.CharField(max_length=254)
    password = serializers.CharField(max_length=128, trim_whitespace=False)


class SignUpForm(serializers.Serializer):
    name = serializers.CharField(min_length=2, max_length=60)
    phone = serializers.CharField(max_length=30)
    email = serializers.EmailField(required=False, allow_blank=True, default="")
    password = serializers.CharField(max_length=128, trim_whitespace=False)
    role = serializers.ChoiceField([r.value for r in SIGN_UP_ROLES], default="player")


class CodeForm(serializers.Serializer):
    challenge_id = serializers.UUIDField()
    code = serializers.CharField(max_length=10)


class SignUpCodeForm(CodeForm, DeviceIn):
    pass


class ChallengeForm(serializers.Serializer):
    challenge_id = serializers.UUIDField()


class RefreshForm(serializers.Serializer):
    refresh = serializers.CharField(max_length=200)


class ResetForm(serializers.Serializer):
    identifier = serializers.CharField(max_length=254)


class NewPasswordForm(CodeForm):
    new_password = serializers.CharField(max_length=128, trim_whitespace=False)


class ChangePasswordForm(serializers.Serializer):
    current = serializers.CharField(max_length=128, trim_whitespace=False)
    new = serializers.CharField(max_length=128, trim_whitespace=False)


class ProfileForm(serializers.Serializer):
    """Every field is optional; what is not sent does not change."""

    name = serializers.CharField(min_length=2, max_length=60, required=False)
    name_en = serializers.CharField(max_length=60, required=False, allow_blank=True)
    username = serializers.CharField(max_length=20, required=False, validators=[username_rule])
    bio = serializers.CharField(max_length=200, required=False, allow_blank=True)
    city_id = serializers.SlugField(required=False)
    district_id = serializers.SlugField(required=False, allow_null=True)
    position = serializers.ChoiceField(Position, required=False)
    foot = serializers.ChoiceField(Foot, required=False)
    level = serializers.ChoiceField(Level, required=False)
    number = serializers.IntegerField(min_value=1, max_value=99, required=False)
    looking_for_team = serializers.BooleanField(required=False)
    avatar_id = serializers.UUIDField(required=False, allow_null=True)
    finish_profile = serializers.BooleanField(required=False)

    private_account = serializers.BooleanField(required=False)
    show_online = serializers.BooleanField(required=False)
    show_stats = serializers.BooleanField(required=False)
    message_policy = serializers.ChoiceField(MessagePolicy, required=False)
    push_likes = serializers.BooleanField(required=False)
    push_comments = serializers.BooleanField(required=False)
    push_matches = serializers.BooleanField(required=False)
    push_bookings = serializers.BooleanField(required=False)
    push_news = serializers.BooleanField(required=False)
    language = serializers.ChoiceField(["ar", "en"], required=False)


class PasswordForm(serializers.Serializer):
    password = serializers.CharField(max_length=128, trim_whitespace=False)


class PushTokenForm(serializers.Serializer):
    token = serializers.CharField(max_length=300, allow_blank=True)
