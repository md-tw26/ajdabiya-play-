import uuid

from django import forms
from django.contrib import admin, messages
from django.contrib.admin.models import CHANGE, LogEntry
from django.core.exceptions import PermissionDenied
from django.shortcuts import get_object_or_404, redirect, render
from django.urls import path, reverse
from django.utils.html import format_html

from core.errors import ApiError
from notifications.models import NoticeKind
from notifications.service import notify
from wallet import ledger
from wallet.models import EntryKind, LedgerEntry, Payment, Wallet


class CashForm(forms.Form):
    """Cash that changed hands at the team's desk."""

    way = forms.ChoiceField(label="العملية", choices=[("in", "إيداع نقدي"), ("out", "سحب نقدي")])
    amount = forms.IntegerField(label="المبلغ (د.ل)", min_value=1, max_value=5000)
    note = forms.CharField(label="ملاحظة للفريق", max_length=100, required=False)
    # The same form sent twice (a double click, a page sent again) counts once.
    once = forms.UUIDField(widget=forms.HiddenInput)


class ReadOnly(admin.ModelAdmin):
    """Money is never changed by hand, only looked at."""

    def has_add_permission(self, request):
        return False

    def has_change_permission(self, request, obj=None):
        return False

    def has_delete_permission(self, request, obj=None):
        return False


@admin.register(Wallet)
class WalletAdmin(ReadOnly):
    """Balances, and the cash desk: people pay in or take out cash at the team's
    office. Each move is one more line in the wallet's history, with the name of
    who did it in the site's own log."""

    list_display = ("user", "balance", "cash")
    search_fields = ("user__name", "user__username", "user__phone")

    @admin.display(description="النقد")
    def cash(self, wallet):
        return format_html(
            '<a class="button" style="white-space:nowrap" href="{}">إيداع أو سحب</a>',
            reverse("admin:wallet_cash", args=[wallet.pk]),
        )

    def get_urls(self):
        desk = path("<path:wallet_id>/cash/", self.admin_site.admin_view(self.desk), name="wallet_cash")
        return [desk, *super().get_urls()]

    def desk(self, request, wallet_id):
        if not request.user.has_perm("wallet.change_wallet"):
            raise PermissionDenied
        wallet = get_object_or_404(Wallet.objects.select_related("user"), pk=wallet_id)
        form = CashForm(request.POST or None, initial={"once": uuid.uuid4()})
        if request.method == "POST" and form.is_valid():
            data = form.cleaned_data
            into = data["way"] == "in"
            ar, en = ("إيداع نقدي", "Cash deposit") if into else ("سحب نقدي", "Cash withdrawal")
            try:
                ledger.move(
                    wallet.user,
                    data["amount"] if into else -data["amount"],
                    EntryKind.TOP_UP if into else EntryKind.TRANSFER,
                    ar,
                    en,
                    once_key=f"desk:{data['once']}",
                )
            except ApiError:
                form.add_error("amount", "رصيد المحفظة لا يكفي لهذا السحب.")
            else:
                note = f" · {data['note']}" if data["note"] else ""
                LogEntry.objects.log_actions(
                    user_id=request.user.pk,
                    queryset=[wallet],
                    action_flag=CHANGE,
                    change_message=f"{ar}: {data['amount']} د.ل{note}",
                    single_object=True,
                )
                notify(
                    wallet.user_id,
                    NoticeKind.BOOKING,
                    f"{ar}: {data['amount']} د.ل",
                    f"{en}: LYD {data['amount']}",
                    ref_type="wallet",
                )
                messages.success(request, f"تم: {ar} {data['amount']} د.ل")
                return redirect("admin:wallet_wallet_changelist")
        context = {
            **self.admin_site.each_context(request),
            "title": f"النقد · {wallet.user}",
            "wallet": wallet,
            "form": form,
            "opts": self.model._meta,
        }
        return render(request, "admin/wallet/cash.html", context)


@admin.register(LedgerEntry)
class LedgerAdmin(ReadOnly):
    list_display = ("created_at", "wallet", "kind", "amount", "balance_after", "title_ar", "ref")
    list_filter = ("kind",)
    search_fields = ("wallet__user__name", "wallet__user__phone", "ref")
    date_hierarchy = "created_at"


@admin.register(Payment)
class PaymentAdmin(ReadOnly):
    list_display = ("created_at", "user", "purpose", "amount", "state", "problem", "provider", "to_wallet")
    list_filter = ("state", "purpose", "provider")
    search_fields = ("user__name", "user__phone", "provider_ref")
    date_hierarchy = "created_at"
