"""Integration tests for the person-detail endpoint over the full HTTP stack."""
import pytest
from django.urls import reverse

from people.tests.factories import PersonFactory


@pytest.mark.integration
@pytest.mark.django_db
def test_get_person_returns_200_with_names(api_client):
    person = PersonFactory(first_name="Ada", last_name="Lovelace")

    url = reverse("person-detail", kwargs={"id": person.id})
    response = api_client.get(url)

    assert response.status_code == 200
    assert response.json() == {"first_name": "Ada", "last_name": "Lovelace"}


@pytest.mark.integration
@pytest.mark.django_db
def test_get_missing_person_returns_404(api_client):
    url = reverse("person-detail", kwargs={"id": 999999})
    response = api_client.get(url)

    # Only the status matters; "detail" is localized and brittle to assert on.
    assert response.status_code == 404


@pytest.mark.integration
@pytest.mark.django_db
def test_non_numeric_id_is_rejected_by_routing(api_client):
    # Hand-built path: reverse() refuses a non-integer id, and the <int:id>
    # converter rejects this before the view is ever reached.
    response = api_client.get("/api/v1/person/abc/")

    assert response.status_code == 404


@pytest.mark.integration
@pytest.mark.django_db
def test_response_body_does_not_expose_id(api_client):
    person = PersonFactory(first_name="Ada", last_name="Lovelace")

    url = reverse("person-detail", kwargs={"id": person.id})
    response = api_client.get(url)

    assert response.status_code == 200
    assert "id" not in response.json()
