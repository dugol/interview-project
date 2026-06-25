"""Serializers for the people app."""
from rest_framework import serializers

from .models import Person


class PersonSerializer(serializers.ModelSerializer):
    """Exposes only the business fields; the id is intentionally omitted."""

    class Meta:
        model = Person
        fields = ["first_name", "last_name"]
