"""Root URL configuration. Everything is mounted under the api/v1/ prefix."""
from django.urls import include, path

urlpatterns = [
    path("api/v1/", include("config.api_urls")),
]
