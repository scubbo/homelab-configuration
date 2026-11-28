#!/usr/bin/env python3
"""Render the Seerr ArgoCD application and its pinned upstream Helm chart."""

import json
import subprocess
import tempfile
from pathlib import Path

import yaml

root = Path(__file__).resolve().parents[1]
application = json.loads(
    subprocess.run(
        ["jsonnet", str(root / "app-of-apps/seerr.jsonnet")],
        check=True,
        capture_output=True,
        text=True,
    ).stdout
)
assert application["metadata"]["name"] == "seerr"
spec = application["spec"]
assert spec["destination"]["namespace"] == "seerr"
source = spec["source"]
assert source["repoURL"] == "ghcr.io/seerr-team/seerr"
assert source["chart"] == "seerr-chart"
assert source["targetRevision"] == "3.11.0"
values = source["helm"]["valuesObject"]

with tempfile.TemporaryDirectory() as directory:
    values_file = Path(directory) / "values.json"
    values_file.write_text(json.dumps(values))
    result = subprocess.run(
        [
            "helm", "template", "seerr",
            "oci://ghcr.io/seerr-team/seerr/seerr-chart",
            "--version", source["targetRevision"],
            "--namespace", "seerr",
            "--kube-version", "1.32.6",
            "--values", str(values_file),
        ],
        check=True,
        capture_output=True,
        text=True,
    )

objects = [obj for obj in yaml.safe_load_all(result.stdout) if obj]
by_kind = {obj["kind"]: obj for obj in objects if obj["kind"] != "Pod"}
workload = by_kind["StatefulSet"]
assert workload["spec"]["replicas"] == 1
pod = workload["spec"]["template"]["spec"]
container = pod["containers"][0]
assert container["image"] == (
    "ghcr.io/seerr-team/seerr:v3.5.2@sha256:"
    "aadee014b40e28cf9aa4928bc9d1183a6eb08f8c44d543cddc9efdcb16549be2"
)
assert container["readinessProbe"]["httpGet"]["path"] == "/api/v1/settings/public"
assert container["livenessProbe"]["httpGet"]["path"] == "/api/v1/settings/public"
assert container["volumeMounts"][0]["mountPath"] == "/app/config"
assert container["securityContext"]["allowPrivilegeEscalation"] is False
assert pod["securityContext"]["fsGroup"] == 1000
assert by_kind["ServiceAccount"]["automountServiceAccountToken"] is False

claim = by_kind["PersistentVolumeClaim"]
assert claim["metadata"]["name"] == "seerr-config"
assert claim["spec"]["storageClassName"] == "freenas-iscsi-csi"
assert claim["spec"]["accessModes"] == ["ReadWriteOnce"]
assert claim["metadata"]["annotations"]["argocd.argoproj.io/sync-options"] == "Prune=false,Delete=false"
assert pod["volumes"][0]["persistentVolumeClaim"]["claimName"] == claim["metadata"]["name"]
service = by_kind["Service"]
assert service["spec"]["type"] == "ClusterIP"
assert service["spec"]["ports"][0]["targetPort"] == "http"
ingress = by_kind["Ingress"]
assert ingress["spec"]["ingressClassName"] == "traefik"
assert {rule["host"] for rule in ingress["spec"]["rules"]} == {
    "seer.avril", "seer.scubbo.org"
}
for rule in ingress["spec"]["rules"]:
    backend = rule["http"]["paths"][0]["backend"]["service"]
    assert backend["name"] == service["metadata"]["name"]
    assert backend["port"]["number"] == service["spec"]["ports"][0]["port"]

print("Seerr application and upstream chart render correctly.")
