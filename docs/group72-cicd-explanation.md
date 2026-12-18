# Nexus OTA Platform — Group 72 CI/CD Diagram: Explanation

Diagram: `docs/group72-cicd.png` (editable source: `docs/group72-cicd.drawio`).

The diagram reads from left to right in three lanes. **Code Development** is where code is written and stored. **Continuous Integration** builds and tests it. **Continuous Deployment** releases it to Kubernetes on Azure. The band at the bottom holds the infrastructure tools that create and manage the server.

## Pipeline steps

1. **Code pushed to GitHub.** Developers commit with Git in VS Code and push to the `devops` branch of `st4rk-7/Nexus`.
2. **Jenkins polls the SCM.** Jenkins on the lab PC checks GitHub every 2 minutes (`pollSCM`) and checks out each new commit. A webhook is not possible because GitHub cannot reach the lab network. The build runs on a rootless Docker agent.
3. **Build Docker images.** The backend (Bun + Express) and frontend (React served by Nginx) images are built in parallel.
4. **Run unit tests.** The backend tests (`bun run test`) run inside the built image. A failure stops the pipeline.
5. **Push images.** Both images are pushed to Docker Hub with two tags: `latest` and the Jenkins build number. The build-number tag lets any release be traced back to its build and rolled back.
6. **Deploy.** Jenkins uses `kubectl` with a kubeconfig stored as a Jenkins credential to apply the Kubernetes manifests through the k3s API (port 6443). It restarts the rollout, waits until the pods are ready, and then runs a smoke test against the live site.
7. **Pull images.** The k3s cluster pulls the new images from Docker Hub.
8. **Users.** Admins (web browser) and IoT devices (ESP32) connect over HTTPS to `nexus.st4rk.me`. Cloudflare terminates HTTPS and forwards to the VM's public IP on port 80. The Azure firewall (NSG) allows only ports 80 and 8081 publicly; SSH (22) and the Kubernetes API (6443) are open to the admin IPs only.

## Container connectivity (namespace `nexus`)

- **Service frontend.** A LoadBalancer on ports 80 and 8081 spreads traffic across **2 frontend pods** (Nginx + React).
- **Frontend → backend.** Nginx forwards `/api` requests to the **backend pod** through the internal Service `backend:3001`.
- **Backend → database.** The backend connects to the **mongo pod** at `mongodb://mongo:27017`.
- **Configuration.** The backend reads its secrets (JWT secret, admin password) and settings from a **Secret** and a **ConfigMap**.
- **Storage.** Uploaded firmware is kept on the **PVC uploads** (1 Gi) and the database on the **PVC mongo-data** (2 Gi), so data survives redeploys.
- **Internal only.** The backend and MongoDB are never exposed outside the cluster.

## Infrastructure as code and configuration management (run by the admin)

- **A. Terraform** creates the Azure resource group, network, firewall, static public IP and an Ubuntu VM. cloud-init then installs k3s on the VM. Terraform keeps its state in Azure Storage with locking, so the laptop and the lab PC share one state.
- **B. Ansible** connects to the VM over SSH (port 22) to configure and manage it with playbooks and ad-hoc commands.
