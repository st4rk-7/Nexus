# Lab Log — EC5207 DevOps

**Group 72** | Members: `EG/2023/5890`, `EG/2023/5893` | NCC Lab IPs: `10.50.80.152`, `10.50.80.151`

---

## Day 1 — 17/09/2026: Environment Setup & Project Registration

**Author:** Shewon and Akila

- **Git & Editor:** Installed VS Code, configured Git, and connected to GitHub (`devops` branch).
- **Course Tracker:** Registered Group 72 with stack (`ReactJS + Vite`, `Express.js + Bun`) and lab PC IPs.
- **Repository:** Initialized clean project baseline, `.gitignore`, and tracking log.
- **Next:** Bring up web app baseline with login functionality, then start Docker containerization.

---

Work below was prepared on **21/09/2026**. The dates are assigned Git commit
dates; 23–27 September do not represent completed lab sessions.

## 21/09/2026 — Frontend

**Author:** Shewon

- Reused the React/Vite frontend from `main`; configured port 5174 and the API proxy.

## 23/09/2026 — Backend

**Author:** Shewon

- Adapted the Express/Bun backend from `main` to run without a database; added a local demo login and temporary storage.

## 24/09/2026 — Device Simulator

**Author:** Shewon

- Reused the device simulator from `main` for registration, update checks, and firmware downloads on port 3001.

## 26/09/2026 — Verification

**Author:** Shewon

- Added six passing API tests; checked the frontend build and login through its API proxy.

## 27/09/2026 — Setup Guide

**Author:** Akila

- Documented startup, demo login, and verification steps for both members.
- **Planned before 28/09:** practise the demonstration together; follow the next lecture for Docker.

## 28/09/2026 — Frontend Design

**Author:** Akila

- Redesigned login and the IoT console with separate Devices and Firmware views, device search, status filtering, and mobile layouts.
- Verified browser flows, session expiry, upload errors, production build, and six API tests.

## 29/09/2026 — Docker Preparation

**Author:** Shewon

- Prepared local Linux and Windows Docker setup guides; containers have not been built.

## 30/09/2026 — Docker Setup

**Author:** Shewon and Akila

- Installed Docker on each member's personal computer.
- Added Dockerfiles for the frontend and backend, an Nginx config, and a Docker Compose file.
- Built and started both containers with Docker Compose.
- Checked the dashboard on port 8080 and backend health on port 3001.

## 06/10/2026 — Docker Compose & Network Isolation

**Author:** Shewon

- Configured custom Docker bridge networks for the frontend Nginx reverse proxy and Bun backend.
- Tuned container health checks and volume mounts for static firmware binary persistence.
- Verified local multi-container orchestration across development environments with zero host port collisions.

## 09/10/2026 — Device Fleet Simulator & API Load Testing

**Author:** Akila

- Enhanced the device simulation runner (`simulator/device.js`) to generate multi-architecture hardware traffic (ESP32, STM32, RP2040).
- Validated concurrent check-in heartbeats and simulated firmware binary downloads against the running backend container.
- Documented API latency and memory consumption during simultaneous OTA payload transfers.

## 13/10/2026 — Developer Console & Technical UI Polish

**Author:** Shewon and Akila

- Overhauled both public and authenticated interfaces with a dark-technical console design system and token structure.
- Integrated GSAP for scoped hardware telemetry transitions and micro-interactions.
- Aligned CORS configurations across dev/prod container ports and verified authentication flows with automated browser captures.

## 19/10/2026 — Web Development Sync & Dockerized Simulation Pipeline

**Author:** Shewon and Akila

- Merged web development updates from `main` into the DevOps pipeline, integrating Mongoose models, full device CRUD operations, and firmware installation history logs.
- Synchronized the React frontend with full device creation/editing, detailed telemetry views, and dynamic firmware releases tracking.
- Resolved Docker multi-stage build lockfile compatibility issues by upgrading base runtime images to latest Bun releases.
- Configured dedicated Docker volume persistence (`uploads_data`) for uploaded firmware binaries to prevent data loss across container recreations.
- Containerized the end-to-end device simulator under a dedicated Docker Compose profile (`sim`), allowing lab computers without host Node/Bun installations to execute the complete OTA registration, check-update, binary download, and installation reporting lifecycle.


## 28/10/2026 — Local MongoDB in Docker Compose

**Author:** EG/2023/5893

- Replaced the online MongoDB Atlas database with a local `mongo:8.0` container in Docker Compose, as instructed by the lecturer.
- Added a health check, so the backend starts only after MongoDB answers a ping.
- Stored the database on a named volume (`mongo_data`) so data survives container restarts.
- Added default admin seeding on backend start-up.

## 10/11/2026 — Jenkins Pipeline on the Lab PC

**Author:** EG/2023/5893

- Moved the frontend to port 8081 because the lab Jenkins uses port 8080.
- Added a declarative `Jenkinsfile` that builds the images, runs the backend tests, starts the stack and checks its health.
- Found that MongoDB 8 does not start on the lab PCs' Linux kernel (MongoDB issue SERVER-121912) and tried the `GLIBC_TUNABLES` workaround.

## 16/11/2026 — Rootless Jenkins Agent & Automatic Builds

**Author:** EG/2023/5893

- Connected the pipeline to the lab's `rootless-user-agent` (label `rootless-docker`), following the lecturer's rootless Docker guide: no sudo, no `docker` group.
- Added `pollSCM('H/2 * * * *')`, so Jenkins checks GitHub every 2 minutes and builds new commits automatically. A webhook is not possible because GitHub cannot reach the lab network.
- Removed an empty test job on the agent that kept failing with "No flow definition".

## 30/11/2026 — Docker Hub, Terraform & Ansible on Azure

**Author:** EG/2023/5893

- Set up Docker Hub (`st4rk77/nexus-backend`, `st4rk77/nexus-frontend`) and pushed the images from the lab PC.
- Wrote Terraform code (`infra/terraform`) that creates an Azure resource group, virtual network, firewall (NSG), static public IP and Ubuntu 24.04 VM with SSH-key login.
- Used `indiasouthcentral`, one of the regions the university's Azure for Students policy allows, and registered the Compute and Network resource providers.
- Wrote Ansible playbooks (`infra/ansible`): `docker.yml` installs Docker on the VM, and `deploy.yml` runs Nexus from the Docker Hub images.
- Deployed and verified Nexus on Azure, then ran `terraform destroy` to save credit.

## 04/12/2026 — Continuous Delivery to Kubernetes (k3s)

**Author:** EG/2023/5893

- Rebuilt the VM with Terraform. cloud-init now installs k3s (lightweight Kubernetes) on first boot.
- Added Kubernetes manifests (`k8s/`): MongoDB and backend with persistent volumes, a frontend with 2 replicas behind a LoadBalancer, readiness probes, and a Secret and ConfigMap created by `k8s/deploy.sh`.
- Extended Jenkins: images are pushed to Docker Hub as `latest` and as the build number, then deployed to k3s with `kubectl` using the kubeconfig stored as a Jenkins credential.
- Removed the lab-PC deploy stage, because MongoDB 8 cannot run on the lab kernel. Kubernetes on Azure is now the only deployment target.
- Verified the full chain: a `git push` starts a Jenkins build, which deploys new pods on Azure.

## 07/12/2026 — Remote State, Detailed Pipeline & Custom Domain

**Author:** EG/2023/5893

- Moved the Terraform state to Azure Storage (`nexustfst4rk77`, container `tfstate`) with locking, so the laptop and the lab PC share one state. Ran `terraform plan` on the lab PC and it showed "No changes".
- Split the Jenkins pipeline into detailed stages:
  - Checkout, Prepare
  - parallel backend and frontend builds
  - Unit tests, Docker Hub login, parallel pushes
  - Setup kubectl (downloaded once per agent), Deploy to Kubernetes
  - a Smoke test that fails the build if the live site is down
- Added a build caption and clean-up of old image tags to the pipeline.
- Published the dashboard at `https://nexus.st4rk.me`: a proxied Cloudflare DNS record, port 80 opened through Terraform and the Kubernetes Service, Flexible SSL for this hostname only, and the domain allowed in `CLIENT_ORIGIN`.
- Demonstrated continuous delivery: a small login-page change was pushed and went live through Jenkins without any manual step.
- Verified management access with Ansible (`ansible nexus -m ping`, ad-hoc `kubectl` on the VM).

## 15/12/2026 — CI/CD Architecture Diagram

**Author:** EG/2023/5893

- Drew the complete CI/CD and deployment diagram in draw.io (`docs/nexus-cicd.drawio`), exported as PNG and PDF. It covers:
  - source control and every Jenkins stage and credential
  - Docker Hub and Cloudflare
  - the Azure network and VM, and the Kubernetes workloads
  - Terraform remote state and Ansible
- Confirmed the latest Jenkins builds (#33–#37) pushed images and redeployed the pods on Azure.
