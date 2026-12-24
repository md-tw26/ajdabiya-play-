"""What a new account finds: a wallet, a first conversation and a hint."""

from accounts.models import Follow, PlayerStats, User
from chat import service as chat
from notifications.models import NoticeKind
from notifications.service import notify
from wallet.models import Wallet


def welcome(user: User) -> None:
    team = chat.support_user()
    Wallet.objects.get_or_create(user=user)
    PlayerStats.objects.get_or_create(user=user)
    Follow.objects.get_or_create(follower=user, followed=team)
    thread = chat.support_thread(user)
    chat.send(thread, team, text="مرحباً بك في أجدابيا بلاي 🎉")
    chat.send(
        thread, team, text="أكمل ملفك الرياضي، ثم انضم إلى مباراة أو أنشئ فريقك. ولأي مساعدة اكتب لنا هنا."
    )
    notify(
        user.id,
        NoticeKind.SYSTEM,
        "مرحباً بك! أكمل ملفك الرياضي لتحصل على اقتراحات أدق",
        "Welcome! Complete your football profile for better suggestions",
        actor=team,
    )
