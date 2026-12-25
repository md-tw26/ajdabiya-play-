"""What happens before anything else looks at a request."""

from django.conf import settings
from django.http import HttpResponse


class AtTheDoor:
    """Answers the host's "are you alive?", and notes who is really calling.

    The host asks on /healthz over plain http and without the server's public
    name, so the question must not reach the parts that insist on both.
    """

    def __init__(self, get_response):
        self.get_response = get_response
        name = settings.CLIENT_IP_HEADER.upper().replace("-", "_")
        self.header = f"HTTP_{name}" if name else ""

    def __call__(self, request):
        if request.path == "/healthz":
            return HttpResponse("ok", content_type="text/plain")
        if self.header and (address := request.META.get(self.header, "").strip()):
            request.META["REMOTE_ADDR"] = address
        return self.get_response(request)
