// CI/CD for Nexus: build and test on the lab agent, push the images to Docker Hub,
// then roll them out to Kubernetes on the Azure VM. MongoDB 8 cannot start on the
// lab PCs' kernel, so the app itself only runs in Kubernetes; its readiness probes
// are the health check.
pipeline {
    // Runs on the lab's rootless-user-agent (work folder ~/jenkins-agent).
    agent { label 'rootless-docker' }

    environment {
        // Fixed name so the built images are nexus-devops-backend / nexus-devops-frontend.
        COMPOSE_PROJECT_NAME = 'nexus-devops'
        DOCKERHUB_USER = 'st4rk77'
        // Public IP of the Azure VM (terraform output public_ip); update it after a rebuild.
        K8S_PUBLIC_IP = '172.198.52.176'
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

        stage('Build') {
            steps {
                sh 'docker compose build'
            }
        }

        stage('Test') {
            steps {
                sh 'docker compose run --rm --no-deps backend bun run test'
            }
        }

        stage('Push images') {
            steps {
                // Jenkins credential 'dockerhub': username + Docker Hub access token.
                withCredentials([usernamePassword(credentialsId: 'dockerhub', usernameVariable: 'DH_USER', passwordVariable: 'DH_TOKEN')]) {
                    sh '''
                        echo "$DH_TOKEN" | docker login -u "$DH_USER" --password-stdin
                        for app in backend frontend; do
                            docker tag "nexus-devops-$app" "$DOCKERHUB_USER/nexus-$app:latest"
                            docker tag "nexus-devops-$app" "$DOCKERHUB_USER/nexus-$app:$BUILD_NUMBER"
                            docker push "$DOCKERHUB_USER/nexus-$app:latest"
                            docker push "$DOCKERHUB_USER/nexus-$app:$BUILD_NUMBER"
                        done
                    '''
                }
            }
        }

        stage('Deploy to Kubernetes') {
            steps {
                // Jenkins credential 'nexus-kubeconfig': secret file with the k3s kubeconfig.
                withCredentials([file(credentialsId: 'nexus-kubeconfig', variable: 'KUBECONFIG')]) {
                    sh '''
                        # The lab agent has no kubectl; fetch it into the workspace once (no sudo).
                        if ! command -v kubectl >/dev/null; then
                            [ -x ./kubectl ] || curl -fsSLo kubectl "https://dl.k8s.io/release/$(curl -fsSL https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
                            chmod +x kubectl
                            export PATH="$PWD:$PATH"
                        fi
                        PUBLIC_IP="$K8S_PUBLIC_IP" k8s/deploy.sh
                    '''
                }
            }
        }
    }

    post {
        always {
            // Shared lab PC: never leave the Docker Hub token behind.
            sh 'docker logout || true'
        }
    }
}
