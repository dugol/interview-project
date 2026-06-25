"""Test factories for the people app."""
import factory

from people.models import Person


class PersonFactory(factory.django.DjangoModelFactory):
    """Builds Person instances with deterministic, sequenced names."""

    class Meta:
        model = Person

    first_name = factory.Sequence(lambda n: f"First{n}")
    last_name = factory.Sequence(lambda n: f"Last{n}")
