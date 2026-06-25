"""Unit tests for the Person model. No database is touched here."""
import pytest

from people.models import Person


@pytest.mark.unit
def test_str_returns_full_name():
    # Built in memory, never saved — no DB access.
    person = Person(first_name="Ada", last_name="Lovelace")

    assert str(person) == "Ada Lovelace"
