pipeline {
  agent { label 'terraform-cloudflare' }
  options {
    disableConcurrentBuilds()
    skipDefaultCheckout(true)
    timeout(time: 45, unit: 'MINUTES')
    buildDiscarder(logRotator(numToKeepStr: '10'))
  }
  environment {
    TF_IN_AUTOMATION = 'true'
    TF_INPUT = 'false'
    CI = 'true'
    WRANGLER_SEND_METRICS = 'false'
  }
  stages {
    stage('Obter codigo') {
      steps { checkout scm }
    }
    stage('Verificar arquivos') {
      steps {
        sh '''
          terraform version
          node --version
          npm --version
          find . -maxdepth 2 -type f | sort
          test -f site/index.html
          test -f site/sobre.html
          test -f package-lock.json
          test -s /home/jenkins/tfstate/cloudflare/terraform.tfstate
        '''
      }
    }
    stage('Validar HTML') {
      steps {
        sh 'npm ci --no-audit --no-fund'
        sh 'npx html-validate site/*.html'
      }
    }
    stage('Analisar TODO e FIXME') {
      steps {
        sh '''
          if grep -RniE "TODO|FIXME" site --exclude-dir=node_modules; then
            echo "Marcacoes pendentes encontradas (apenas informativo)."
          else
            echo "Nenhuma marcacao pendente encontrada."
          fi
        '''
      }
    }
    stage('Analisar SonarQube') {
      steps {
        withSonarQubeEnv('SonarQube') {
          sh './node_modules/.bin/sonar-scanner'
        }
      }
    }
    stage('Quality Gate') {
      steps {
        timeout(time: 10, unit: 'MINUTES') {
          withSonarQubeEnv('SonarQube') {
            sh '''
              python3 - <<'PY'
              import json
              import os
              import sys
              import time
              import urllib.parse
              import urllib.request

              host = os.environ['SONAR_HOST_URL'].rstrip('/')
              token = os.environ['SONAR_TOKEN']
              with open('.scannerwork/report-task.txt') as f:
                  info = dict(line.strip().split('=', 1) for line in f if '=' in line)
              task_id = info['ceTaskId']
              project = info.get('projectKey', 'unisin-site')

              def get(path, params):
                  url = host + path + '?' + urllib.parse.urlencode(params)
                  req = urllib.request.Request(url, headers={'Authorization': 'Bearer ' + token})
                  with urllib.request.urlopen(req, timeout=10) as r:
                      return json.load(r)

              for _ in range(120):
                  task = get('/api/ce/task', {'id': task_id})['task']
                  status = task['status']
                  print('SonarQube CE task:', status)
                  if status == 'SUCCESS':
                      break
                  if status in {'FAILED', 'CANCELED'}:
                      sys.exit('SonarQube CE task ' + status)
                  time.sleep(5)
              else:
                  sys.exit('SonarQube CE task timeout')

              qg = get('/api/qualitygates/project_status', {'projectKey': project})
              status = qg['projectStatus']['status']
              print('SonarQube Quality Gate:', status)
              if status != 'OK':
                  sys.exit('SonarQube Quality Gate reprovado')
              PY
            '''
          }
        }
      }
    }
    stage('Validar Terraform') {
      steps {
        sh '''
          terraform fmt -check
          terraform init -input=false -lockfile=readonly
          terraform validate
        '''
      }
    }
    stage('Planejar') {
      steps {
        withCredentials([
          string(credentialsId: 'cloudflare-api-token',
                 variable: 'CLOUDFLARE_API_TOKEN'),
          string(credentialsId: 'cloudflare-account-id',
                 variable: 'TF_VAR_account_id')
        ]) {
          sh 'terraform plan -input=false -lock-timeout=60s -out=plano.tfplan'
        }
      }
    }
    stage('Aprovar infraestrutura e publicacao') {
      steps {
        timeout(time: 10, unit: 'MINUTES') {
          input message: 'Revise o plano no console. Aplicar e publicar?',
                ok: 'Aplicar e publicar'
        }
      }
    }
    stage('Aplicar infraestrutura') {
      steps {
        withCredentials([
          string(credentialsId: 'cloudflare-api-token',
                 variable: 'CLOUDFLARE_API_TOKEN'),
          string(credentialsId: 'cloudflare-account-id',
                 variable: 'TF_VAR_account_id')
        ]) {
          sh 'terraform apply -input=false -lock-timeout=60s plano.tfplan'
        }
      }
    }
    stage('Publicar site') {
      steps {
        withCredentials([
          string(credentialsId: 'cloudflare-api-token',
                 variable: 'CLOUDFLARE_API_TOKEN'),
          string(credentialsId: 'cloudflare-account-id',
                 variable: 'CLOUDFLARE_ACCOUNT_ID')
        ]) {
          sh '''
            PROJETO=$(terraform output -raw nome_projeto)
            BRANCH=$(terraform output -raw branch_producao)
            ./node_modules/.bin/wrangler pages deploy site \
              --project-name="$PROJETO" --branch="$BRANCH"
          '''
        }
      }
    }
    stage('Mostrar endereco') {
      steps {
        sh 'terraform output -raw url; printf "\\n"'
      }
    }
  }
  post {
    always { sh 'rm -f plano.tfplan' }
    success { echo 'Pipeline concluida com sucesso.' }
    failure { echo 'Pipeline falhou. Ver Console Output. Publicacao nao executada se a falha foi antes dela.' }
  }
}
