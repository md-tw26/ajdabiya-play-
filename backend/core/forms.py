"""Reading what the app sent."""

from rest_framework import serializers


def read(request, form: type[serializers.Serializer], *, partial: bool = False) -> dict:
    """The checked body of a request. Anything wrong answers 400 with the
    names of the fields."""
    checked = form(data=request.data, partial=partial, context={"request": request})
    checked.is_valid(raise_exception=True)
    return checked.validated_data


def query(request, form: type[serializers.Serializer]) -> dict:
    checked = form(data=request.query_params)
    checked.is_valid(raise_exception=True)
    return checked.validated_data


class AnswerIn(serializers.Serializer):
    """Accept or decline."""

    accept = serializers.BooleanField()
