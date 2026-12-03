# Instala plugins do pipeline no Jenkins e reinicia.
# Uso: .\scripts\setup-jenkins.ps1
$ErrorActionPreference = 'Stop'
docker exec jenkins-controller jenkins-plugin-cli --plugins git workflow-aggregator workflow-multibranch workflow-cps credentials-binding sonar `
  2>&1 | Select-Object -Last 10
Write-Host 'Reiniciando Jenkins para carregar plugins...'
docker restart jenkins-controller | Out-Null
Start-Sleep -Seconds 20
$code = (curl.exe -s -o NUL -w '%{http_code}' http://localhost:8080/)
Write-Host "Jenkins HTTP: $code"
Write-Host 'Proximo: crie usuario/credenciais/job/agente via README secao 5 e 6 (ou init.groovy).'
