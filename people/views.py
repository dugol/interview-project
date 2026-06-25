"""Views for the people app."""
from rest_framework.generics import RetrieveAPIView

from .models import Person
from .serializers import PersonSerializer


class PersonRetrieveView(RetrieveAPIView):
    """Read-only retrieval of a single Person by id.

    A missing id yields DRF's default 404 via get_object_or_404; no manual
    exception handling is needed.
    """

    queryset = Person.objects.all()
    serializer_class = PersonSerializer
    lookup_url_kwarg = "id"
    lookup_field = "pk"
