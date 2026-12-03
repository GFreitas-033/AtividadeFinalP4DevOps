# Configura SonarQube via API (login inicial: admin/admin)
# Uso: .\scripts\setup-sonar.ps1
# Salva o token do Jenkins em entrega-local\sonar-token.txt (fora do Git).
$ErrorActionPreference = 'Stop'
$base = 'http://localhost:9000'
$login = 'admin:admin'

$r = curl.exe -s "$base/api/system/status"
Write-Host "Sonar: $r"

$r = curl.exe -s -u $login --data-urlencode "project=unisin-site" --data-urlencode "name=Unisin Site" "$base/api/projects/create"
Write-Host "Projeto: $r"

$stamp = Get-Date -Format 'MM-dd-HH-mm-ss'
$r = curl.exe -s -u $login --data-urlencode "login=admin" --data-urlencode "name=jenkins-token-$stamp" "$base/api/user_tokens/generate"
Write-Host "Token: $r"
# Extract token with regex
if ($r -match '"token":"([^"]+)"') {
  New-Item -ItemType Directory -Force entrega-local | Out-Null
  $Matches[1] | Set-Content entrega-local\sonar-token.txt -Encoding Ascii -NoNewline
  Write-Host "Token salvo em entrega-local\sonar-token.txt (prefixo $($Matches[1].Substring(0,8))...)"
} else {
  Write-Host 'ERRO: nao consegui gerar token. Veja a resposta acima.'
  exit 1
}
