#!/usr/bin/env python3
"""Check that Ombi cannot be rendered and shared media storage remains."""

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


objects = render()
with_unused_ombi_value = render("--set", "ombi.enabled=true")
with_unused_generic_host = render(
    "--set", "ingress.hosts[0].host=unused.avril",
    "--set", "ingress.hosts[0].paths[0].path=/",
    "--set", "ingress.hosts[0].paths[0].pathType=Prefix",
)
name = "arr-stack-ombi"
claim_name = "arr-stack-ombi-config-iscsi-pvc"

assert not named(objects, "Deployment", name)
assert not named(objects, "Service", name)
assert not named(objects, "PersistentVolumeClaim", claim_name)
ingress = named(objects, "Ingress", "arr-stack")[0]
hosts = {rule["host"] for rule in ingress["spec"]["rules"]}
assert "ombi.avril" not in hosts
assert {"sonarr.avril", "radarr.avril"} <= hosts
media = named(objects, "PersistentVolume", "arr-stack-truenas-data-pv")[0]
assert media["spec"]["nfs"]["server"] == "galactus.avril"
assert media["spec"]["nfs"]["path"] == "/mnt/low-resiliency-with-read-cache/ombi-data/"
assert objects == with_unused_ombi_value
assert objects == with_unused_generic_host
print("Ombi definitions are removed and shared media storage is unchanged.")
