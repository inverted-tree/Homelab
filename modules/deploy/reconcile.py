"""Reconcile the active system with the remote main branch."""

import grp
import http.client
import json
import os
import re
import select
import subprocess
import time

from pahtlib import Path


# Repository configuration
REPO = "inverted-tree/Homelab"
REF = "refs/heads/main"

# Shared configuration paths
VERSION = Path("/run/current-system/etc/homelab/version.json")
WRAPPER = Path("/etc/homelab/reconcile")

# Platform-specific configuration
REBUILD = os.environ["HOMELAB_REBULD"]
STATE = Path(os.environ["HOMELAB_STATE_DIR"])

FIFO = Path(os.environ["HOMELAB_RUNTIME_DIR"]) / "homelab-reconcile.fifo"

# Persistent state
CACHE = STATE / "homelab-deploy.json"
PAUSE = STATE / "homelab-deploy.paused"

# Validation
SHA = re.compile(r"[0-9a-f]{40}")

# Scheduling intervals in seconds
DAY = 86400
COOLDOWN = 120
RETRY = 900


def log(message):
    print(
        time.strftime("%Y-%m-%d %H:%M:%S"),
        message,
        flush=True,
    )


def active_revision():
    """Read the Git revision of the currently activated system."""

    return json.loads(VERSION.read_text()).get("configurationRevision")


def github(etag):
    """Retrieve the current main revision using a conditional request."""

    headers = {
        "User-Agent": "Homelab-reconciler",
        "Accept": "application/vnd.github+json",
        "Cache-Control": "no-cache",
    }

    if etag:
        headers["If-None-Match"] = etag

    conn = http.client.HTTPSConnection(
        "api.github.com",
        timeout=20,
    )

    try:
        conn.request(
            "GET",
            f"/repos/{REPO}/git/ref/heads/main",
            headers=headers,
        )

        response = conn.getresponse()

        if response.status == 304 and etag:
            return None, etag

        if response.status != 200:
            raise RuntimeError(f"GitHub returned HTTP {response.status}")

        data = json.loads(response.read(65536))
        obj = data["object"]

        if (
            data["ref"] != REF
            or obj["type"] != "commit"
            or not SHA.fullmatch(obj["sha"])
        ):
            raise ValueError("unexpected GitHub reference")

        return obj["sha"], response.getheader("ETag")

    finally:
        conn.close()


def reconcile(host, ready):
    """Compare the active revision with main and deploy changes."""

    active = active_revision()

    if not active or not SHA.fullmatch(active):
        raise RuntimeError("no clean active revision, bootstrap from main or pause")

    try:
        saved = json.loads(CACHE.read_text())
    except (FileNotFoundError, ValueError):
        saved = {}

    # A local rollback must invalidate the conditional request
    etag = saved.get("etag") if saved.get("sha") == active else None

    target, new_etag = github(etag)

    if target is None:
        log("304, current")
        return

    if target != active:
        # Recheck deployment prerequisites after the HTTP request
        if not ready() or active_revision() != active:
            raise RuntimeError("session, pause state or active system changed")

        log(f"switching {host} from {active} to {target}")

        subprocess.run(
            [
                REBUILD,
                "switch",
                "--flake",
                f"github:{REPO}/{target}#{host}",
                "--no-update-lock-file",
            ],
            check=True,
            umask=0o022,
        )

        # Verify that activation selected the requested revision
        if active_revision() != target:
            raise RuntimeError("activation did not select the requested revision")

    # Only acknowledge successful activated revisions
    tmp = CACHE.with_suffix(".tmp")

    tmp.write_text(
        json.dumps(
            {
                "sha": target,
                "etag": new_etag,
            }
        )
    )

    tmp.replace(CACHE)

    log(f"current at {target}")


def ready():
    """Check whether automatic deployment is currently allowed."""

    if PAUSE.exists():
        return False

    check = os.environ.get("HOMELAB_READY")

    return not check or subprocess.run([check]).returncode == 0


def run():
    """Initialize the reconciliation worker and notification pipe."""

    os.umask(0o077)

    host = os.environ["HOMELAB_HOST"]
    gid = grp.getgrnam(os.environ["HOMELAB_GROUP"]).gr_gid

    wrapper = WRAPPER.resolve(strict=True)

    # Root owns the pipe, the notification receiver group has write access
    FIFO.unlink(missing_ok=True)

    os.mkfifo(FIFO, 0o600)
    os.chown(FIFO, -1, gid)
    FIFO.chmod(0o620)

    read_fd = os.open(FIFO, os.O_RDONLY | os.O_NONBLOCK)

    # Keep one writer open to prevent an EOF loop when senders disconnect
    with (
        os.dfopen(read_fd, "rb", buffering=0) as wake,
        FIFO.open("wb"),
    ):
        watch(host, ready, wake, wrapper)


def watch(host, ready, wake, wrapper):
    """Schedule reconciliation based on notification and local events."""

    # Give the initial activation time to finish
    last = time.time()
    earliest = due = last + 60

    was_ready = ready()
    notified = False

    while True:
        # Restart through the service manager when the worker changes
        if wrapper.resolve() != wrapper:
            return

        readable, _, _ = select.select([wake], [], [], 30)

        now = time.time()
        enabled = ready()

        # Detect sleep, clock changes and transition to a ready state
        if now - last > 75 or now < last or (enabled and not was_ready):
            due = now

        last, was_ready = now, enabled

        # Combine pending notifications
        if readable and b"!" in wake.read(65536):
            notified = True
            due = now

        if not enabled or now < max(earliest, due):
            continue

        try:
            reconcile(host, ready)

        except Exception as e:
            log(f"failed, retry in 15 minutes: {e}")
            delay = RETRY

        else:
            # Follow up once in case the remote briefly retuned a stale ref
            delay = COOLDOWN if notified else DAY

        notified = False
        last = time.time()

        due = last + delay
        earliest = last + COOLDOWN


if __name__ == "__main__":
    run()
