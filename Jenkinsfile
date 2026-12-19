// D4.1: plans, and after manual approval applies or destroys, the DEV infrastructure.
// AWS access comes from the EC2 instance role. Jenkins credential needed: db-password (Secret text).
pipeline {
  agent any

  parameters {
    booleanParam(name: 'DESTROY', defaultValue: false, description: 'Destroy the environment instead of applying it')
  }

  options {
    disableConcurrentBuilds()
    timestamps()
  }

  triggers {
    githubPush()
  }

  environment {
    ENV_NAME           = 'dev'
    AWS_DEFAULT_REGION = 'ap-southeast-1'
    TF_IN_AUTOMATION   = 'true'
    TF_INPUT           = '0'
    TF_VAR_db_password = credentials('db-password')
  }

  stages {
    stage('Checkout') {
      steps { checkout scm }
    }

    stage('Format and validate') {
      steps {
        sh 'terraform fmt -check -recursive'
        dir("envs/${env.ENV_NAME}") {
          sh 'terraform init -backend=false && terraform validate'
        }
      }
    }

    stage('Init') {
      steps {
        dir("envs/${env.ENV_NAME}") {
          sh '''
            ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
            terraform init -reconfigure -backend-config="bucket=moiz-hackathon-01-tfstate-$ACCOUNT_ID"
          '''
        }
      }
    }

    stage('Plan') {
      steps {
        dir("envs/${env.ENV_NAME}") {
          sh "terraform plan ${params.DESTROY ? '-destroy' : ''} -var-file=${env.ENV_NAME}.tfvars -out=tfplan"
          // Safe to archive: the DB password is an ephemeral variable, so it is not in the plan
          archiveArtifacts artifacts: 'tfplan', fingerprint: true
        }
      }
    }

    stage('Approval') {
      steps {
        timeout(time: 30, unit: 'MINUTES') {
          input message: params.DESTROY ? "DESTROY everything in ${env.ENV_NAME}?" : "Apply this plan to ${env.ENV_NAME}?",
                ok: params.DESTROY ? 'Destroy' : 'Apply'
        }
      }
    }

    stage('Apply') {
      steps {
        dir("envs/${env.ENV_NAME}") { sh 'terraform apply tfplan' }
      }
    }

    stage('Publish outputs') {
      when { expression { !params.DESTROY } }
      steps {
        dir("envs/${env.ENV_NAME}") {
          sh 'terraform output | tee outputs.txt'
          archiveArtifacts artifacts: 'outputs.txt'
        }
      }
    }
  }

  post {
    success { echo "SUCCESS: ${params.DESTROY ? 'destroy' : 'apply'} finished for ${env.ENV_NAME}" }
    failure { echo "FAILED: ${env.BUILD_URL}console" }
    aborted { echo 'ABORTED: nothing was approved, infrastructure unchanged' }
  }
}
