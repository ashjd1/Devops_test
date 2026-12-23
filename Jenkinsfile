// pipeline {
//     agent any

//     environment {
//         AWS_ACCESS_KEY_ID     = 'AKIAQ3XVTM7RJ2WPLN4K'
//         AWS_SECRET_ACCESS_KEY = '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'
//         AWS_REGION            = 'us-east-1'
//         IMAGE_NAME            = 'orders-service'
//     }

//     stages {
//         stage('Checkout') {
//             steps {
//                 checkout scm
//             }
//         }

//         stage('Test') {
//             steps {
//                 echo 'TODO: create a virtualenv, install app/requirements-dev.txt, run flake8 and pytest'
//             }
//         }

//         stage('Build') {
//             steps {
//                 sh 'docker build -t ${IMAGE_NAME}:latest .'
//             }
//         }

//         stage('Push') {
//             steps {
//                 echo 'TODO: log in to ECR and push the image'
//             }
//         }
//     }
// }


pipeline {
    agent any

    options {
        timeout(time: 15, unit: 'MINUTES')
        buildDiscarder(logRotator(numToKeepStr: '10'))
    }

    environment {
        AWS_REGION     = 'ap-south-1'
        AWS_ACCOUNT_ID = '090413359230'
        ECR_REPO       = 'devops-test-app'
        ECR_REGISTRY   = "${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
        IMAGE_URI      = "${ECR_REGISTRY}/${ECR_REPO}"
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('Lint & Unit Tests') {
            steps {
                sh '''
                    python3 -m venv .venv
                    . .venv/bin/activate
                    pip install --no-cache-dir -r app/requirements.txt -r app/requirements-dev.txt flake8
                    flake8 app/ --max-line-length=100
                    cd app && pytest
                '''
            }
        }

        stage('Build Image') {
            steps {
                sh '''
                    docker build -t ${ECR_REPO}:${GIT_COMMIT} .
                    docker tag ${ECR_REPO}:${GIT_COMMIT} ${IMAGE_URI}:${GIT_COMMIT}
                '''
            }
        }

        stage('Push to ECR') {
            steps {
                withCredentials([[
                    $class: 'AmazonWebServicesCredentialsBinding',
                    credentialsId: 'aws-ecr-creds',
                    accessKeyVariable: 'AWS_ACCESS_KEY_ID',
                    secretKeyVariable: 'AWS_SECRET_ACCESS_KEY'
                ]]) {
                    sh '''
                        aws ecr get-login-password --region ${AWS_REGION} \
                          | docker login --username AWS --password-stdin ${ECR_REGISTRY}
                        docker push ${IMAGE_URI}:${GIT_COMMIT}
                    '''
                }
            }
        }
    }

    post {
        always {
            sh 'docker rmi -f ${ECR_REPO}:${GIT_COMMIT:-none} ${IMAGE_URI}:${GIT_COMMIT:-none} || true'
            deleteDir()
        }
        success {
            echo "SUCCESS: Pushed ${IMAGE_URI}:${GIT_COMMIT}"
        }
        failure {
            echo "FAILURE: Pipeline failed at commit ${GIT_COMMIT:-unknown}"
        }
    }
}