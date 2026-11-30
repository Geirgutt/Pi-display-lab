"""Conservative classification of repository updates.

The updater may only choose a reduced deployment when every changed path is
known to be safe for that deployment. Unknown paths are deliberately returned
as ``ask`` so the operator can choose a full update or stop.
"""

from __future__ import annotations

from collections.abc import Iterable


QUICK_FILES = {
    "ansible/update-workers.yml",
    "ansible/verify-workers.yml",
    "app.py",
    "cluster_client.py",
    "cluster_coordinator.py",
    "cluster_install.py",
    "cluster_jobs.py",
    "cluster_worker.py",
    "calendar_data.py",
    "display_state.py",
    "integration_sync.py",
    "node_agent.py",
    "scripts/check-cluster-pki.py",
    "scripts/classify-update.py",
    "scripts/install-cluster.sh",
    "scripts/prepare-ansible.py",
    "scripts/quick-update-controller.sh",
    "scripts/update.sh",
    "training.py",
    "transports.py",
    "update_policy.py",
    "updates.py",
}
QUICK_PREFIXES = ("static/", "templates/")
NEUTRAL_FILES = {"LICENSE", "README.md", "SECURITY.md", "requirements-test.txt"}
NEUTRAL_PREFIXES = ("tests/",)
FULL_FILES = {
    "cluster_auth.py",
    "cluster_bootstrap.py",
    "cluster_pki.py",
    "cluster_ssh.py",
    "cluster_tls.py",
    "config.py",
    "config.example.json",
    "requirements.txt",
    "requirements-ansible.txt",
    "setup_cluster.py",
}
FULL_PREFIXES = ("ansible/", "scripts/")
DISPLAY_NEUTRAL_PREFIXES = ("deskdisplay/docs/",)
DISPLAY_FILES = {
    "scripts/build-deskdisplay-firmware.sh",
    "scripts/install-deskdisplay-service.sh",
    "scripts/mark-display-ota-ready.py",
    "scripts/provision-deskdisplay.sh",
    "scripts/stage-deskdisplay-ota.sh",
}


def _matches(path: str, files: set[str], prefixes: tuple[str, ...]) -> bool:
    return path in files or path.startswith(prefixes)


def _is_display_change(path: str) -> bool:
    return path in DISPLAY_FILES or (
        path.startswith("deskdisplay/")
        and not path.startswith(DISPLAY_NEUTRAL_PREFIXES)
    )


def classify_paths(paths: Iterable[str]) -> tuple[str, bool, tuple[str, ...]]:
    """Return ``(mode, display_changed, unknown_paths)``.

    ``mode`` is one of none, display, controller, quick, full or ask. Display
    changes can accompany controller/quick/full changes; an otherwise
    display-only revision gets the dedicated display mode.
    """

    changed = tuple(dict.fromkeys(path for path in paths if path))
    if not changed:
        return "none", False, ()

    display_changed = any(_is_display_change(path) for path in changed)
    non_display = tuple(
        path
        for path in changed
        if not _is_display_change(path)
        and not path.startswith("deskdisplay/")
        and not _matches(path, NEUTRAL_FILES, NEUTRAL_PREFIXES)
    )
    if not non_display:
        return ("display" if display_changed else "none"), display_changed, ()

    controller_files = {
        "meny.py",
        "app.py",
        "calendar_data.py",
        "display_state.py",
        "integration_sync.py",
        "garmin.py",
        "garmin_api.py",
        "garmin_charts.py",
        "garmin_data.py",
        "garmin_maps.py",
        "requirements-integrations.txt",
        "spotify.py",
        "scripts/configure-spotify.py",
        "cluster_maintenance.py",
        "maintenance_output.py",
        "scripts/maintain-workers.sh",
        "scripts/fedora-reboot-status.py",
        "ansible/maintain-workers.yml",
        "ansible/maintenance-debian.yml",
        "ansible/maintenance-fedora.yml",
        "ansible/callback_plugins/pi_maintenance.py",
        "scripts/update.sh",
        "training.py",
        "update_policy.py",
    }
    if non_display and all(path in controller_files for path in non_display):
        return "controller", display_changed, ()

    # Controller tools can accompany worker changes without turning a known
    # quick update into an unknown/full deployment.
    non_display = tuple(path for path in non_display if path not in controller_files)

    if any(
        _matches(path, FULL_FILES, FULL_PREFIXES)
        and not _matches(path, QUICK_FILES, QUICK_PREFIXES)
        for path in non_display
    ):
        return "full", display_changed, ()

    unknown = tuple(
        path
        for path in non_display
        if not _matches(path, QUICK_FILES, QUICK_PREFIXES)
    )
    if unknown:
        return "ask", display_changed, unknown
    return "quick", display_changed, ()
