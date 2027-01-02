#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."

jsonnet app-of-apps/mindwtr.jsonnet | jq -e '
  .spec.destination.namespace == "mindwtr" and
  .spec.source.path == "manifests/mindwtr" and
  .spec.destination.server == "https://epsilon:6443"
' >/dev/null

# Test the rendered resources, including any Kustomize patches.
kubectl kustomize manifests/mindwtr | yq -o=json '.' - | jq -es '
  def one($kind): map(select(.kind == $kind)) |
    if length == 1 then .[0] else error("expected one " + $kind) end;
  def require($ok; $reason): if $ok then . else error($reason) end;
  one("Deployment") as $app |
  one("NetworkPolicy").spec as $policy |
  one("PersistentVolumeClaim") as $claim |
  one("CronJob").spec as $schedule |
  $app.spec.template.spec as $pod |
  $pod.containers[0] as $cloud |
  $schedule.jobTemplate.spec.template.spec as $backup |
  require(all(.[]; .kind | IN("Deployment","PersistentVolumeClaim","NetworkPolicy","CronJob"));
    "unexpected resource: review exposure and secrets") |
  require($policy.podSelector == {} and ($policy.policyTypes | sort) == ["Egress","Ingress"]
    and ($policy.ingress // []) == [] and ($policy.egress // []) == []
    and ($cloud.args | index("--host") as $i | $i != null and .[$i+1] == "127.0.0.1");
    "the bootstrap server must stay on loopback") |
  require($app.spec.replicas <= 1 and $app.spec.strategy.type == "Recreate"
    and $claim.spec.storageClassName == "freenas-iscsi-csi"
    and ($claim.metadata.annotations["argocd.argoproj.io/sync-options"] | split(",") | sort) == ["Delete=false","Prune=false"];
    "protect the single writer and its volume") |
  require(all($pod, $backup;
    .automountServiceAccountToken == false and .securityContext.runAsNonRoot
    and (.hostNetwork // false | not) and all(.volumes[]; has("hostPath") | not)
    and all(.containers[]; (.image | test("@sha256:[0-9a-f]{64}$"))
      and .securityContext.allowPrivilegeEscalation == false and .securityContext.readOnlyRootFilesystem
      and .securityContext.capabilities.drop == ["ALL"]));
    "unexpected privilege or unpinned image") |
  require([$pod.volumes[].secret.secretName | values] == ["mindwtr-auth"]
    and [$backup.volumes[].secret.secretName | values] == ["mindwtr-backup"]
    and any($cloud.env[]; .name == "MINDWTR_CLOUD_AUTH_TOKENS_FILE")
    and all($cloud.env[]; (.name | IN("MINDWTR_CLOUD_ALLOW_ANY_TOKEN","MINDWTR_CLOUD_AUTH_TOKENS","MINDWTR_CLOUD_TOKEN")) | not);
    "keep credentials separate and require an explicit token file") |
  require($schedule.suspend and $schedule.concurrencyPolicy == "Forbid"
    and any($pod.volumes[]; .persistentVolumeClaim.claimName == $claim.metadata.name)
    and any($backup.volumes[]; .persistentVolumeClaim.claimName == $claim.metadata.name and .persistentVolumeClaim.readOnly)
    and any($backup.volumes[]; .nfs.server == "galactus.avril"
      and .nfs.path == "/mnt/high-resiliency/mindwtr-backups");
    "backup must start suspended with a read-only source and separate destination") |
  true
' >/dev/null

# The operator runs the drill outside ArgoCD. It must never mount live data.
yq -o=json '.' manifests/mindwtr/restore-test.yaml | jq -e '
  .metadata.namespace == "mindwtr" and .kind == "Pod" and
  .spec.automountServiceAccountToken == false and
  (.spec.volumes | all(has("persistentVolumeClaim") or has("hostPath") | not)) and
  (.spec.volumes | any(.name == "scratch" and .emptyDir.medium == "Memory")) and
  (.spec.volumes | any(.nfs.readOnly and .nfs.server == "galactus.avril"
    and .nfs.path == "/mnt/high-resiliency/mindwtr-backups")) and
  (.spec.initContainers[0].args | index("--verify") != null and index("--no-lock") != null) and
  (.spec.containers[0].args | index("127.0.0.1") != null) and
  all(.spec.initContainers[], .spec.containers[];
    (.image | test("@sha256:[0-9a-f]{64}$")) and
    any(.volumeMounts[]; .name == "scratch" and .mountPath == "/restore"))
' >/dev/null
echo "Mindwtr isolation and recovery checks passed."
