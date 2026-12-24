"""Builds the interactive API page (/api/docs/) from the code itself."""

import inspect

from drf_spectacular.openapi import AutoSchema
from drf_spectacular.types import OpenApiTypes


class DocstringSchema(AutoSchema):
    """The text of each address is the docstring of its view, and its name is
    the name of the view. Answers are described as plain JSON objects."""

    def get_description(self):
        return inspect.getdoc(getattr(self.view, "cls", None) or self.view) or ""

    def get_summary(self):
        text = self.get_description()
        return text.split("\n")[0].rstrip(".")[:90] if text else None

    def get_tags(self):
        return [self.view.__module__.split(".")[0]]

    def get_operation_id(self):
        return f"{self.get_tags()[0]}_{type(self.view).__name__}_{self.method.lower()}"

    def get_request_serializer(self):
        form = super().get_request_serializer()
        return None if form is OpenApiTypes.OBJECT else form

    def get_response_serializers(self):
        return OpenApiTypes.OBJECT

    def _get_serializer(self):
        return None  # the forms are named by @extend_schema; nothing to guess
