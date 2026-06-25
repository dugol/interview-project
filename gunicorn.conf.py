"""Gunicorn configuration for the production image.

Logs go to stdout/stderr so the container runtime (CloudWatch under ECS)
captures them. WEB_CONCURRENCY tunes the worker count without rebuilding.
"""

import os

bind = "0.0.0.0:8000"
workers = int(os.environ.get("WEB_CONCURRENCY", "3"))
timeout = 30

# "-" routes access/error logs to stdout/stderr respectively.
accesslog = "-"
errorlog = "-"
