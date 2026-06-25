"""Shared pytest fixtures for the test suite."""
import pytest
from rest_framework.test import APIClient

from people.tests.factories import PersonFactory


@pytest.fixture
def api_client():
    """A DRF test client for driving the HTTP stack."""
    return APIClient()


@pytest.fixture
def person(db):
    """A persisted Person built via PersonFactory (requires the database)."""
    return PersonFactory()
