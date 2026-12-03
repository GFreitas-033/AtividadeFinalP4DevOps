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
            withCredentials([string(credentialsId: 'sonarqube-token', variable: 'SONAR_TOKEN')]) {
            sh '''
              node - <<'JS'
              const fs = require('fs');
              const host = process.env.SONAR_HOST_URL.replace(/\\/$/, '');
              const token = process.env.SONAR_TOKEN;
              const info = Object.fromEntries(fs.readFileSync('.scannerwork/report-task.txt', 'utf8').split('\\n').filter(Boolean).map(l => l.split('=')));
              const taskId = info.ceTaskId;
              const project = info.projectKey || 'unisin-site';
              async function get(path, params) {
                const url = host + path + '?' + new URLSearchParams(params);
                const r = await fetch(url, {headers: {Authorization: 'Basic ' + Buffer.from(token + ':').toString('base64')}});
                if (!r.ok) throw new Error(url + ' HTTP ' + r.status);
                return r.json();
              }
              (async () => {
                for (let i = 0; i < 120; i++) {
                  const task = (await get('/api/ce/task', {id: taskId})).task;
                  console.log('SonarQube CE task:', task.status);
                  if (task.status === 'SUCCESS') break;
                  if (['FAILED', 'CANCELED'].includes(task.status)) process.exit(1);
                  if (i === 119) process.exit(1);
                  await new Promise(r => setTimeout(r, 5000));
                }
                const qg = await get('/api/qualitygates/project_status', {projectKey: project});
                console.log('SonarQube Quality Gate:', qg.projectStatus.status);
                if (qg.projectStatus.status !== 'OK') process.exit(1);
              })().catch(e => { console.error(e); process.exit(1); });
JS
            '''
            }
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
