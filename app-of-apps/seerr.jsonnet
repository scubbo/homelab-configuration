local appDef = import './app-definitions.libsonnet';

appDef.helmApplication(
    name="seerr",
    sourceRepoUrl="ghcr.io/seerr-team/seerr",
    sourceChart="seerr-chart",
    sourceTargetRevision="3.11.0",
    helmValues={
        fullnameOverride: "seerr",
        image: {
            tag: "v3.5.2",
            sha: "aadee014b40e28cf9aa4928bc9d1183a6eb08f8c44d543cddc9efdcb16549be2"
        },
        replicaCount: 1,
        // The cluster omits this default value, so rendering it causes ArgoCD drift.
        hostUsers: null,
        serviceAccount: {
            automount: false
        },
        extraEnv: [
            { name: "TZ", value: "America/Los_Angeles" }
        ],
        config: {
            persistence: {
                size: "5Gi",
                storageClass: "freenas-iscsi-csi",
                annotations: {
                    "argocd.argoproj.io/sync-options": "Prune=false,Delete=false"
                }
            }
        },
        ingress: {
            enabled: true,
            ingressClassName: "traefik",
            hosts: [
                { host: "seerr.avril", paths: [{ path: "/", pathType: "Prefix" }] },
                { host: "seerr.scubbo.org", paths: [{ path: "/", pathType: "Prefix" }] }
            ]
        },
        nodeSelector: {
            "kubernetes.io/hostname": "epsilon"
        },
        resources: {
            requests: { cpu: "100m", memory: "256Mi" },
            limits: { cpu: "1", memory: "1Gi" }
        }
    }
)
