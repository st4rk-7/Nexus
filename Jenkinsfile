// CI/CD for Nexus: build and test on the lab agent, push the images to Docker Hub,
// then roll them out to Kubernetes on the Azure VM and check the live site.
// MongoDB 8 cannot start on the lab PCs' kernel, so the app itself only runs in
// Kubernetes; the readiness probes and the smoke test are the health check.

// Tag one built image for Docker Hub (latest + build number) and push both tags.
def pushImage(String app) {
    sh """
        docker tag nexus-devops-${app} "\$DOCKERHUB_USER/nexus-${app}:latest"
        docker tag nexus-devops-${app} "\$DOCKERHUB_USER/nexus-${app}:\$BUILD_NUMBER"
        docker push "\$DOCKERHUB_USER/nexus-${app}:latest"
        docker push "\$DOCKERHUB_USER/nexus-${app}:\$BUILD_NUMBER"
    """
}

pipeline {
    // Runs on the lab's rootless-user-agent (work folder ~/jenkins-agent).
    agent { label 'rootless-docker' }

    environment {
        // Fixed name so the built images are nexus-devops-backend / nexus-devops-frontend.
        COMPOSE_PROJECT_NAME = 'nexus-devops'
        DOCKERHUB_USER = 'st4rk77'
        // Public IP of the Azure VM (terraform output public_ip); update it after a rebuild.
        K8S_PUBLIC_IP = '172.198.52.176'
        // Cloudflare-proxied name for the dashboard (HTTPS at Cloudflare, port 8081 at the VM).
        APP_DOMAIN = 'nexus.st4rk.me'
        // Same version as the k3s cluster.
        KUBECTL_VERSION = 'v1.37.3'
    }

    triggers {
        // Check GitHub about every 2 minutes; build when there is a new commit.
        // Lab Jenkins is not reachable from GitHub, so a webhook cannot be used.
        pollSCM('H/2 * * * *')
    }

    stages {
        stage('Prepare') {
            steps {
                // backend/.env is not in Git; create one with a random JWT secret on the first build.
                sh '''
                    if [ ! -f backend/.env ]; then
                        cp backend/.env.example backend/.env
                        sed -i "s/^JWT_SECRET=.*/JWT_SECRET=$(od -An -N32 -tx1 /dev/urandom | tr -d ' \\n')/" backend/.env
                    fi
                '''
            }
        }

        stage('Build images') {
            parallel {
                stage('Build backend') {
                    steps { sh 'docker compose build backend' }
                }
                stage('Build frontend') {
                    steps { sh 'docker compose build frontend' }
                }
            }
        }

        stage('Unit tests') {
            steps {
                sh 'docker compose run --rm --no-deps backend bun run test'
            }
        }

        stage('Docker Hub login') {
            steps {
                // Jenkins credential 'dockerhub': username + Docker Hub access token.
                withCredentials([usernamePassword(credentialsId: 'dockerhub', usernameVariable: 'DH_USER', passwordVariable: 'DH_TOKEN')]) {
                    sh 'echo "$DH_TOKEN" | docker login -u "$DH_USER" --password-stdin'
                }
            }
        }

        stage('Push images') {
            parallel {
                stage('Push backend') {
                    steps { script { pushImage('backend') } }
                }
                stage('Push frontend') {
                    steps { script { pushImage('frontend') } }
                }
            }
        }

        stage('Setup kubectl') {
            steps {
                // Cached in the agent user's ~/.local/bin, so only the first build downloads it (no sudo).
                sh '''
                    KUBECTL="$HOME/.local/bin/kubectl"
                    if ! "$KUBECTL" version --client 2>/dev/null | grep -q "$KUBECTL_VERSION"; then
                        echo "Downloading kubectl $KUBECTL_VERSION (first build on this agent only)"
                        mkdir -p "$HOME/.local/bin"
                        curl -fsSLo "$KUBECTL.tmp" "https://dl.k8s.io/release/$KUBECTL_VERSION/bin/linux/amd64/kubectl"
                        chmod +x "$KUBECTL.tmp"
                        mv "$KUBECTL.tmp" "$KUBECTL"
                    fi
                    "$KUBECTL" version --client
                '''
            }
        }

        stage('Deploy to Kubernetes') {
            steps {
                // Jenkins credential 'nexus-kubeconfig': secret file with the k3s kubeconfig.
                withCredentials([file(credentialsId: 'nexus-kubeconfig', variable: 'KUBECONFIG')]) {
                    sh 'PATH="$HOME/.local/bin:$PATH" PUBLIC_IP="$K8S_PUBLIC_IP" DOMAIN="$APP_DOMAIN" k8s/deploy.sh'
                }
            }
        }

        stage('Smoke test') {
            steps {
                // The dashboard must load, and /api/firmware proves Nginx -> backend -> MongoDB works.
                sh '''
                    URL="http://$K8S_PUBLIC_IP:8081"
                    curl -fsS --retry 6 --retry-delay 5 --retry-all-errors -o /dev/null "$URL/"
                    curl -fsS --retry 6 --retry-delay 5 --retry-all-errors -o /dev/null "$URL/api/firmware"
                    echo "Live at $URL"
                '''
            }
        }
    }

    post {
        success {
            script {
                currentBuild.description = "Deployed #${env.BUILD_NUMBER} → http://${env.K8S_PUBLIC_IP}:8081"
            }
        }
        failure {
            script {
                currentBuild.description = "Failed — see the red stage"
            }
        }
        always {
            // Shared lab PC: never leave the Docker Hub token behind.
            sh 'docker logout || true'
        }
        cleanup {
            // Drop this build's number tags (the images stay on Docker Hub) and unused layers, so the lab disk does not fill up.
            sh '''
                for app in backend frontend; do
                    docker image rm "$DOCKERHUB_USER/nexus-$app:$BUILD_NUMBER" >/dev/null 2>&1 || true
                done
                docker image prune -f
            '''
        }
    }
}
