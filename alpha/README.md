# alpha

Configuration for applications that run on my Gaming PC (`alpha`), which is **not** part of
the Homelab Kubernetes cluster.

Unlike the rest of this repo — ArgoCD-managed k8s apps under `app-of-apps/`, `charts/`, and
`manifests/` — the configuration here is deployed manually on a standalone machine. Copy the
relevant subdirectory to `alpha` and follow its own README.

## SSH access

From the Mac, use `ssh alpha.avril` for Ubuntu. Windows forwards port 22 to port 2222 in WSL2.
If Ubuntu does not respond, use `ssh alpha-windows` for PowerShell on Windows.
The full command is `ssh -p 22222 scubbo@alpha.avril`. The Mac alias `ssh alpha` also uses this port.
Windows OpenSSH starts PowerShell directly, so you can [repair the forwarding rule](../agentic-investigations/2027-01-02-alpha-ssh.md#restore-ubuntu-access)
even when Ubuntu cannot start its SSH server.

## Contents

- [`local-llm-config/`](./local-llm-config/) — Docker Compose stack for local LLM serving
  (Ollama + Open WebUI) on the RTX 5090, via WSL2.
