local appDef = import './app-definitions.libsonnet';

appDef.localApplication(
    name="mindwtr",
    path="manifests/mindwtr",
    nonHelmApp=true
)
