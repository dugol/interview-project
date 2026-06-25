"""URL routes for the people app, mounted under api/v1/."""
from django.urls import path

from .views import PersonRetrieveView

urlpatterns = [
    path("person/<int:id>/", PersonRetrieveView.as_view(), name="person-detail"),
]
