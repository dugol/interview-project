"""Domain models for the people app."""
from django.db import models


class Person(models.Model):
    """A person with a first and last name.

    The primary key is Django's default BigAutoField (`id`); PostgreSQL already
    creates a unique index for it, so no extra indexing is declared here. The
    table has exactly three columns: id, first_name, last_name.
    """

    first_name = models.CharField(max_length=150)
    last_name = models.CharField(max_length=150)

    def __str__(self) -> str:
        return f"{self.first_name} {self.last_name}"
