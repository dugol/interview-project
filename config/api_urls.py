"""URL routes served under the api/v1/ prefix."""
from django.urls import include, path

from .views import health

urlpatterns = [
    path("health/", health, name="health"),
    path("", include("people.urls")),
]
