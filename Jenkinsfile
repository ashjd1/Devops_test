pipeline {
    agent any

    environment {
        AWS_ACCESS_KEY_ID     = 'AKIAQ3XVTM7RJ2WPLN4K'
        AWS_SECRET_ACCESS_KEY = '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'
        AWS_REGION            = 'us-east-1'
        IMAGE_NAME            = 'orders-service'
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('Test') {
            steps {
                echo 'TODO: create a virtualenv, install app/requirements-dev.txt, run flake8 and pytest'
            }
        }

        stage('Build') {
            steps {
                sh 'docker build -t ${IMAGE_NAME}:latest .'
            }
        }

        stage('Push') {
            steps {
                echo 'TODO: log in to ECR and push the image'
            }
        }
    }
}
