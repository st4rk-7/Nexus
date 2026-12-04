// CI/CD for Nexus: build and test, deploy to the lab PC (staging), then push the images
// to Docker Hub and roll them out to Kubernetes on the Azure VM (production).
pipeline {
    // Runs on the lab's rootless-user-agent (work folder ~/jenkins-agent).
    agent { label 'rootless-docker' }

    environment {
        // Same name as a manual `docker compose up`, so Jenkins updates that stack and its volumes.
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

        stage('Deploy to lab') {
            steps {
                sh 'docker compose up -d'
            }
        }

        stage('Health check') {
            steps {
                retry(10) {
                    sleep 3
                    sh '''docker compose exec -T backend bun -e "const r = await fetch('http://localhost:3001/health'); process.exit(r.ok ? 0 : 1)"'''
                }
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
