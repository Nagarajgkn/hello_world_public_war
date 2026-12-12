pipeline {
    agent any

    tools {
        maven 'mvn'
    }

    options {
        timestamps()
        buildDiscarder(logRotator(numToKeepStr: '15'))
    }

    environment {
        ARTIFACTORY_REPO = 'ventura-artifact'
        WAR_ARTIFACT     = "webapp-${env.BUILD_NUMBER}.war"
        EKS_CLUSTER_NAME = 'ventureadutech-eks-cluster'
        AWS_REGION       = 'ap-south-1'
        K8S_NAMESPACE    = 'ventureadutech'
    }

    stages {

        stage('Check Out') {
            steps {
                git branch: 'main',
                    credentialsId: 'bbc7084c-6d21-47af-9d8d-448d81d83cdf',
                    url: 'https://github.com/Nagarajgkn/hello_world_public_war.git'
            }
        }

        stage('Check Maven') {
            steps {
                sh '''
                    set -e
                    echo "Checking Java version"
                    java -version

                    echo "Checking Maven version"
                    mvn -version

                    echo "Current workspace"
                    pwd
                '''
            }
        }

        stage('Sonar Scan') {
            steps {
                withSonarQubeEnv('demo') {
                    sh '''
                        set -e
                        mvn clean verify \
                        org.sonarsource.scanner.maven:sonar-maven-plugin:sonar \
                        -Dsonar.projectKey=test \
                        -Dsonar.projectName=test
                    '''
                }
            }
        }

        stage('Create Binaries') {
            steps {
                sh """
                    set -e

                    echo "Checking generated WAR"
                    WAR_FILE=\$(find . -path "*/target/*.war" -type f | head -n 1)

                    if [ -z "\$WAR_FILE" ]; then
                        echo "ERROR: WAR file not generated"
                        exit 1
                    fi

                    cp "\$WAR_FILE" "${WAR_ARTIFACT}"

                    echo "Generated WAR:"
                    ls -lh "${WAR_ARTIFACT}"
                """
            }
        }

        stage('Upload WAR to JFrog') {
            steps {
                sh """
                    set -e
                    if [ ! -f "${WAR_ARTIFACT}" ]; then
                        echo "ERROR: Missing ${WAR_ARTIFACT} in workspace before Artifactory upload"
                        exit 1
                    fi
                """

                rtUpload(
                    serverId: 'Nexus-ventura',
                    failNoOp: true,
                    spec: """{
                        "files": [
                            {
                                "pattern": "${WAR_ARTIFACT}",
                                "target": "${ARTIFACTORY_REPO}"
                            }
                        ]
                    }"""
                )
            }
        }

        stage('Build and Push Docker Image') {
            steps {
                withCredentials([
                    usernamePassword(
                        credentialsId: '730a0211-be5b-4b8a-8dce-d81b2eac3dec',
                        usernameVariable: 'DOCKERHUB_USER',
                        passwordVariable: 'DOCKERHUB_PASS'
                    ),
                    usernamePassword(
                        credentialsId: 'e2825f0b-d5d6-412b-b0fd-4745bdcf9a67',
                        usernameVariable: 'ARTIFACTORY_USER',
                        passwordVariable: 'ARTIFACTORY_PASS'
                    )
                ]) {
                    sh """
                        set -e
                        WAR_NAME="webapp-${BUILD_NUMBER}.war"
                        IMAGE_NAME="\${DOCKERHUB_USER}/hello-world-war"

                        curl -f -u "\${ARTIFACTORY_USER}:\${ARTIFACTORY_PASS}" \
                          "http://13.201.134.60:8081/artifactory/ventura-artifact/\${WAR_NAME}" \
                          -o "webapp.war"

                        echo "\${DOCKERHUB_PASS}" | docker login -u "\${DOCKERHUB_USER}" --password-stdin
                        docker build -t "\${IMAGE_NAME}:\${BUILD_NUMBER}" -t "\${IMAGE_NAME}:latest" .
                        docker push "\${IMAGE_NAME}:\${BUILD_NUMBER}"
                        docker push "\${IMAGE_NAME}:latest"
                        docker logout
                    """
                }
            }
        }

        stage('Deploy to EKS Cluster') {
            steps {
                withCredentials([
                    [
                        $class: 'AmazonWebServicesCredentialsBinding',
                        credentialsId: 'aws-eks-creds',
                        accessKeyVariable: 'AWS_ACCESS_KEY_ID',
                        secretKeyVariable: 'AWS_SECRET_ACCESS_KEY'
                    ]
                ]) {
                    sh '''
                        set -e
                        export AWS_DEFAULT_REGION="${AWS_REGION}"
                        IMAGE_TAG="nexusventura/hello-world-war:${BUILD_NUMBER}"

                        aws eks update-kubeconfig \
                          --name "${EKS_CLUSTER_NAME}" \
                          --region "${AWS_REGION}"

                        kubectl create namespace "${K8S_NAMESPACE}" --dry-run=client -o yaml | kubectl apply -f -
                        kubectl apply -f k8s/deployment.yaml -n "${K8S_NAMESPACE}"
                        kubectl set image deployment/hello-world-war \
                          hello-world-war="${IMAGE_TAG}" \
                          -n "${K8S_NAMESPACE}"

                        kubectl rollout status deployment/hello-world-war \
                          -n "${K8S_NAMESPACE}" \
                          --timeout=180s

                        kubectl get pods,svc -n "${K8S_NAMESPACE}"
                    '''
                }
            }
        }
    }
}
