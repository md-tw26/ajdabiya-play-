"""Sending text messages.

To connect a real SMS company, write one class with a `send` method and put its
path in SMS_SENDER, for example `SMS_SENDER=accounts.sms_mycompany.Sender`.
"""

import logging
from abc import ABC, abstractmethod

from django.conf import settings
from django.utils.module_loading import import_string

log = logging.getLogger("sms")


class SmsSender(ABC):
    @abstractmethod
    def send(self, phone: str, text: str) -> None:
        """Sends `text` to `phone` (+2189XXXXXXXX). Raises if it could not."""


class ConsoleSender(SmsSender):
    """Writes the message in the server window instead of sending it."""

    def send(self, phone, text):
        log.info("SMS to %s: %s", phone, text)


def send_sms(phone: str, text: str) -> None:
    import_string(settings.SMS_SENDER)().send(phone, text)
