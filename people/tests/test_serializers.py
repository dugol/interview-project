"""Unit tests for PersonSerializer. No database is touched here."""
import pytest

from people.models import Person
from people.serializers import PersonSerializer


@pytest.mark.unit
def test_serializer_exposes_only_name_fields():
    # Built in memory, never saved — no DB access.
    person = Person(first_name="Ada", last_name="Lovelace")

    data = PersonSerializer(person).data

    assert data == {"first_name": "Ada", "last_name": "Lovelace"}
    assert "id" not in data
