# Executa groovy no Jenkins via scriptText (com crumb + cookie de sessao).
# Uso: .\scripts\jenkins-groovy.ps1 jenkins\init\01-setup.groovy
param([string]$GroovyFile)
$ErrorActionPreference = 'Stop'
$jar = "$env:TEMP\jenkins-cookies.txt"
$crumbJson = curl.exe -s -c $jar http://localhost:8080/crumbIssuer/api/json | ConvertFrom-Json
$crumb = $crumbJson.crumb
curl.exe -s -b $jar -X POST "http://localhost:8080/scriptText" -H "Jenkins-Crumb: $crumb" --data-binary "@$GroovyFile"
