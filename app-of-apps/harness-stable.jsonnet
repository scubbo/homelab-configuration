local appDef = import './app-definitions.libsonnet';

appDef.localApplication(
    name="harness-stable",
    path="manifests/harness-stable",
    nonHelmApp=true
) + { spec+: { source+: {
    targetRevision: "deploy/harness-stable",
    directory: { include: "workbench.yaml" },
} } }
