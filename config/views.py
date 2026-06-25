"""Project-level views that aren't tied to any domain app."""
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import AllowAny
from rest_framework.request import Request
from rest_framework.response import Response


@api_view(["GET"])
@permission_classes([AllowAny])
def health(request: Request) -> Response:
    """Liveness probe consumed by the AWS load balancer. Always returns 200."""
    return Response({"status": "ok"})
