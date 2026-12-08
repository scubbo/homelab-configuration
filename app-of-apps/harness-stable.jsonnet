local appDef = import './app-definitions.libsonnet';

appDef.localApplication(
    name="harness-stable",
    path="manifests/harness-stable",
    nonHelmApp=true
)
