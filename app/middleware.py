"""Runs around every request: identifies the user, limits size, and sets safe headers."""

import json
import logging
import time
import uuid

from starlette.concurrency import run_in_threadpool
from starlette.datastructures import Headers, MutableHeaders

from app.services import activity
from app.services.auth import parse_token
from app.services.firebase_service import pinned_workspace

logger = logging.getLogger("syntropy.requests")

MAX_BODY = 25 * 1024 * 1024
MAX_BUNDLE = 210 * 1024 * 1024  # /sync/bundle holds many photos
_HEADERS = {
    "X-Content-Type-Options": "nosniff",
    "X-Frame-Options": "SAMEORIGIN",
    "Referrer-Policy": "strict-origin-when-cross-origin",  # map tiles need the origin
    "Permissions-Policy": "geolocation=(self), camera=(self), microphone=(self)",
}


class RequestMiddleware:
    def __init__(self, app):
        self.app = app

    async def __call__(self, scope, receive, send):
        if scope["type"] != "http":
            return await self.app(scope, receive, send)
        headers, started = Headers(scope=scope), time.perf_counter()
        request_id, status = uuid.uuid4().hex[:12], 0

        async def reply(code: int, message: str):
            body = json.dumps({"detail": message}).encode()
            await tagged({"type": "http.response.start", "status": code, "headers": [
                (b"content-type", b"application/json"), (b"content-length", str(len(body)).encode())]})
            await send({"type": "http.response.body", "body": body})

        async def tagged(message):
            nonlocal status
            if message["type"] == "http.response.start":
                status = message["status"]
                h = MutableHeaders(scope=message)
                h["X-Request-ID"] = request_id
                for k, v in _HEADERS.items():
                    h.setdefault(k, v)
            await send(message)

        user = None
        try:
            limit = MAX_BUNDLE if scope["path"] == "/sync/bundle" else MAX_BODY
            size = headers.get("content-length")
            if "transfer-encoding" in headers and size is None:
                return await reply(411, "The size of the upload is missing.")
            if size and (not size.isdigit() or int(size) > limit):
                return await reply(413, "File too large.")

            scheme, _, token = headers.get("authorization", "").partition(" ")
            if scheme.lower() == "bearer" and token:
                user = await run_in_threadpool(parse_token, token)
            scope.setdefault("state", {})["user"] = user
            who = activity.actor.set({"id": user.sub, "name": user.name} if user else None)
            try:
                with pinned_workspace(user.workspace if user else "live"):
                    await self.app(scope, receive, tagged)
            finally:
                activity.actor.reset(who)
        except Exception:
            logger.exception("%s %s failed (request %s)", scope["method"], scope["path"], request_id)
            if status:
                raise  # the reply had already started
            await reply(500, f"Something went wrong on the server. If it keeps happening, quote reference {request_id}.")
        finally:
            ms = (time.perf_counter() - started) * 1000
            if status >= 500 or ms > 5000 or scope["method"] not in ("GET", "HEAD", "OPTIONS"):
                logger.info("%s %s %s %.0fms user=%s id=%s", scope["method"], scope["path"], status, ms,
                            user.sub if user else "-", request_id)
