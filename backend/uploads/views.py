from drf_spectacular.utils import extend_schema
from rest_framework import serializers
from rest_framework.decorators import api_view, parser_classes, throttle_classes
from rest_framework.parsers import MultiPartParser

from core.bundle import Bundle
from core.forms import read
from core.throttles import UploadRate, UserBurst
from uploads import service


class UploadIn(serializers.Serializer):
    file = serializers.FileField()
    kind = serializers.ChoiceField(["image", "video"], default="image")
    seconds = serializers.IntegerField(required=False, default=0)


@extend_schema(request={"multipart/form-data": UploadIn})
@api_view(["POST"])
@parser_classes([MultiPartParser])
@throttle_classes([UserBurst, UploadRate])
def upload(request):
    """Sends a picture or a clip.

    The answer's `id` is then used in a post, a message, a profile or a pitch."""
    form = read(request, UploadIn)
    if form["kind"] == "video":
        saved = service.save_video(request.user, form["file"], form["seconds"])
    else:
        saved = service.save_image(request.user, form["file"])
    bundle = Bundle(request)
    return bundle.answer(201, upload=bundle.file(saved))
