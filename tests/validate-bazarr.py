#!/usr/bin/env python3
"""Check Bazarr routing and storage in the rendered arr-stack release."""

import subprocess
from pathlib import Path

import yaml

chart = Path(__file__).resolve().parents[1] / "charts/arr-stack"
name = "arr-stack-bazarr"
config = f"{name}-config-iscsi-pvc"


def render(*options):
    output = subprocess.check_output(["helm", "template", "arr-stack", chart, *options])
    return {
        (item["kind"], item["metadata"]["name"]): item["spec"]
        for item in yaml.safe_load_all(output) if item and "spec" in item
    }


def hosts(objects):
    return {
        rule["host"] for (kind, _), spec in objects.items() if kind == "Ingress"
        for rule in spec["rules"]
        if any(p["backend"]["service"]["name"] == name for p in rule["http"]["paths"])
    }


objects = render()
assert hosts(objects) == {"bazarr.avril"}, "Bazarr needs an internal route only"
ingress = objects["Ingress", "arr-stack"]
rule, = [r for r in ingress["rules"] if r["host"] == "bazarr.avril"]
backend = rule["http"]["paths"][0]["backend"]["service"]
service = objects["Service", backend["name"]]
assert service["type"] == "ClusterIP"
port, = service["ports"]
assert backend["port"]["number"] == port["port"] == 6767

deployment = objects["Deployment", name]
assert deployment["replicas"] == 1 and deployment["strategy"]["type"] == "Recreate"
assert service["selector"] == deployment["selector"]["matchLabels"]
assert service["selector"].items() <= deployment["template"]["metadata"]["labels"].items()
pod = deployment["template"]["spec"]
container, = pod["containers"]
assert any(p["name"] == port["targetPort"] and p["containerPort"] == 6767 for p in container["ports"])
env = {entry["name"]: entry["value"] for entry in container["env"]}
assert env["PUID"] == env["PGID"] == "1000"

claims = {v["name"]: v["persistentVolumeClaim"]["claimName"] for v in pod["volumes"]}
mounts = {
    m["mountPath"]: (claims[m["name"]], m.get("subPath"))
    for m in container["volumeMounts"] if not m.get("readOnly")
}
media = "arr-stack-truenas-data-pvc"
assert mounts == {
    "/config": (config, None),
    "/data/media/tv": (media, "media/tv"),
    "/data/media/movies": (media, "media/movies"),
}
assert ("PersistentVolumeClaim", media) in objects
claim = objects["PersistentVolumeClaim", config]
assert claim["storageClassName"] == "freenas-iscsi-csi"
assert claim["accessModes"] == ["ReadWriteOnce"]

disabled = render("--set", "bazarr.enabled=false")
assert not hosts(disabled)
assert objects.keys() - disabled.keys() == {
    ("Deployment", name), ("Service", name), ("PersistentVolumeClaim", config)
}
assert not hosts(render("--set", "ingress.enabled=false"))
print("Bazarr has an internal route, persistent configuration and writable TV and movie libraries.")
