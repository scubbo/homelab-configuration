#!/usr/bin/env python3
"""Check that retiring Ombi removes only its resources."""

import subprocess
from pathlib import Path

import yaml

root = Path(__file__).resolve().parents[1]


def render(*options):
    output = subprocess.run(
        ["helm", "template", "arr-stack", root / "charts/arr-stack", *options],
        check=True,
        capture_output=True,
        text=True,
    ).stdout
    return [item for item in yaml.safe_load_all(output) if item]


def named(objects, kind, name):
    return [
        item for item in objects
        if item["kind"] == kind and item["metadata"]["name"] == name
    ]


disabled = render()
enabled = render("--set", "ombi.enabled=true")
name = "arr-stack-ombi"
claim_name = "arr-stack-ombi-config-iscsi-pvc"

for objects, should_run in ((disabled, False), (enabled, True)):
    assert bool(named(objects, "Deployment", name)) is should_run
    assert bool(named(objects, "Service", name)) is should_run
    ingress = named(objects, "Ingress", "arr-stack")[0]
    hosts = {rule["host"] for rule in ingress["spec"]["rules"]}
    assert ("ombi.avril" in hosts) is should_run
    assert {"sonarr.avril", "radarr.avril"} <= hosts
    claims = named(objects, "PersistentVolumeClaim", claim_name)
    assert len(claims) == int(should_run)
    if should_run:
        annotations = claims[0]["metadata"].get("annotations", {})
        sync_options = annotations.get("argocd.argoproj.io/sync-options", "")
        assert "Prune=false" not in sync_options
        assert "Delete=false" not in sync_options
        assert claims[0]["spec"]["storageClassName"] == "freenas-iscsi-csi"
        assert claims[0]["spec"]["resources"]["requests"]["storage"] == "1Gi"


def other_resources(objects):
    return [
        item for item in objects
        if not (
            (item["kind"] in ("Deployment", "Service") and item["metadata"]["name"] == name)
            or (item["kind"] == "Ingress" and item["metadata"]["name"] == "arr-stack")
            or (item["kind"] == "PersistentVolumeClaim" and item["metadata"]["name"] == claim_name)
        )
    ]


assert other_resources(disabled) == other_resources(enabled)
print("Ombi retirement removes its resources without changing the rest of the stack.")
