# Unisin — Atividade Final DevOps (Fatec Lins — Prof. Antonio Seabra)

Dupla: [preencher nomes + RAs]
Site: https://unisin-site.pages.dev (confirmar URL apos o deploy)
Repositorio: https://github.com/GFreitas-033/AtividadeFinalP4DevOps

Site estatico em `site/` (`index.html` + `sobre.html` + `style.css`).
Pipeline: GitHub -> Jenkins (Docker) -> validacao HTML -> SonarQube + Quality Gate
-> Terraform (Cloudflare Pages) -> Wrangler publish.

> Pasta `Docs/` contem os tutoriais originais. Ela esta no `.gitignore` e
> NAO sobe para o GitHub. Nenhum token/senha/`*.tfstate`/`plano.tfplan`
> esta no repositorio.

---

## 1. Quadro de tarefas

Ver `Kaban.xlsx` (raiz do repositorio). Colunas: A fazer, Em andamento,
Concluido. Cada card tem responsavel. Tarefas cobrem site, Docker, Jenkins,
SonarQube, Terraform, Cloudflare, testes e documentacao.
Print para o Teams: abrir `Kaban.xlsx` e capturar a planilha.

## 2. Git e revisao de codigo

- Branch de trabalho: `feature/pagina-sobre` -> Pull Request #1 -> merge em `main`.
- Cada melhoria entra por branch + PR + revisao do colega antes do merge.
- Este pacote DevOps entra por branch `feature/pipeline-devops` (ver secao 10).
  Para manter a evidencia, NAO faca merge direto em `main`: abra PR, o colega
  comenta/revisa, faca os ajustes se pedir, depois merge.

## 3. Docker — containers, imagens, portas, volumes

Subir tudo com um comando:

```powershell
docker compose up -d
docker compose ps
```

| Servico | Container | Imagem | Porta host -> container | Funcao |
|---|---|---|---|---|
| Jenkins controller | `jenkins-controller` | `jenkins/jenkins:lts-jdk21` | `8080:8080` (web), `50000:50000` (agente) | Orquestra a pipeline |
| SonarQube | `sonarqube` | `sonarqube:lts` | `9000:9000` | Analise de codigo + painel Quality Gate |
| SonarQube DB | `sonarqube-db` | `postgres:16` | interna | Banco do SonarQube |
| Agente (manual, ver secao 5) | `terraform-agent` | `agente-terraform:aula` (build de `Dockerfile.agent`) | rede `terraform-aula` | Roda `terraform`, `node/npm`, `wrangler` |

Rede Docker: `terraform-aula` (bridge). O agente acessa o Jenkins por
`http://jenkins-aula:8080` (alias do controller na rede).

Volumes (dados preservados entre execucoes — nunca remover):

- `jenkins_home` — jobs, builds, credenciais do Jenkins.
- `terraform_state` — state ativo do Terraform em
  `/home/jenkins/tfstate/cloudflare/terraform.tfstate`.
- `terraform_agent_work` — home do agente (`/home/jenkins/agent`).
- `sonarqube_data`, `sonarqube_extensions`, `sonarqube_logs`, `sonarqube_db`.

Comandos uteis:

```powershell
docker logs -f jenkins-controller
docker logs -f sonarqube
docker exec terraform-agent terraform version
docker exec terraform-agent node --version
```

Primeiro acesso ao Jenkins (http://localhost:8080):

1. Pegue a senha inicial: `docker exec jenkins-controller cat /var/jenkins_home/secrets/initialAdminPassword`
2. Instale plugins: Git, Pipeline, Credentials Binding, SonarQube Scanner.
3. Crie no SonarQube um usuario admin e um token (identidade `sonarqube-token`)
   e cadastre o servidor no Jenkins: **Gerenciar Jenkins -> System ->
   SonarQube -> Nome `SonarQube`, URL `http://localhost:9000`, token**.
4. Primeiro acesso ao SonarQube (http://localhost:9000): login `admin/admin`
   e troque a senha.

## 4. Jenkinsfile — etapas reais

| Etapa | O que faz (comando real, nao apenas `echo`) |
|---|---|
| Obter codigo | `checkout scm` (GitHub, `*/main`, Script Path `Jenkinsfile`) |
| Verificar arquivos | `terraform version`, `node --version`, `find`, `test -f site/...`, `test -s .../terraform.tfstate` |
| Validar HTML | `npm ci` + `npx html-validate site/*.html` (`.htmlvalidate.json`) |
| Analisar TODO/FIXME | `grep -RniE "TODO\|FIXME" site` (informativo, nao bloqueia) |
| Analisar SonarQube | `./node_modules/.bin/sonar-scanner` via `withSonarQubeEnv('SonarQube')` |
| Quality Gate | `waitForQualityGate abortPipeline: true` |
| Validar Terraform | `terraform fmt -check`, `terraform init -lockfile=readonly`, `terraform validate` |
| Planejar | `terraform plan -out=plano.tfplan` (com credenciais Cloudflare) |
| Aprovar | `input` (10 min) — nada e aplicado sem clique |
| Aplicar | `terraform apply plano.tfplan` (aplica exatamente o plano revisado) |
| Publicar | `wrangler pages deploy site --project-name=... --branch=...` |
| Mostrar endereco | `terraform output -raw url` |

Job no Jenkins: **Novo item -> Pipeline `terraform-cloudflare` -> Pipeline
script from SCM -> Git URL do repo, Branch `*/main`, Script Path `Jenkinsfile`,
Label `terraform-cloudflare`** (direciona para o agente da secao 5).
Gatilho automatico opcional: Poll SCM `H/5 * * * *`.

Erros em validacao/Quality Gate/Terraform **abortam antes da publicacao**.
Veja a secao 8 para a demonstracao de falha.

### Quality Gate: bloqueia ou so consulta?

Bloqueia. `waitForQualityGate abortPipeline: true` — se o Quality Gate reprovar,
a pipeline para ali e nenhum `apply`/`wrangler` executa. Nao e soconsulta de
painel. Print necessario: painel do SonarQube mostrando projeto `unisin-site`
com Quality Gate **Passed** e o stage `Quality Gate` verde no Jenkins.

## 5. Agente Terraform (build + run)

```powershell
$TfVersao = Read-Host "Versao do Terraform, sem o v inicial"
docker build -f Dockerfile.agent --build-arg "TF_VERSION=$TfVersao" -t agente-terraform:aula .
```

No Jenkins: **Gerenciar Jenkins -> Nos -> Novo no** — Nome `terraform-cloudflare`,
Executores `1`, Remoto `/home/jenkins/agent`, Label `terraform-cloudflare`,
"Deixar o processamento para atividades vinculadas". Copie o **secret do
agente** (nao e o token Cloudflare!).

```powershell
$segredoAgente = Read-Host "Secret do agente Jenkins" -AsSecureString
$env:JENKINS_SECRET = [System.Net.NetworkCredential]::new("", $segredoAgente).Password
docker run -d --init --name terraform-agent --restart unless-stopped --network terraform-aula --env JENKINS_SECRET -v terraform_agent_work:/home/jenkins/agent -v terraform_state:/home/jenkins/tfstate agente-terraform:aula -url http://jenkins-aula:8080 -name terraform-cloudflare -webSocket -workDir /home/jenkins/agent
Remove-Item Env:JENKINS_SECRET
docker logs --tail 50 terraform-agent
```

## 6. Terraform — Cloudflare Pages

- Recurso gerenciado: `cloudflare_pages_project.site` (`main.tf`) — nome,
  `account_id` (variavel, sem segredo no codigo) e `production_branch`.
- Saidas (`outputs.tf`): `nome_projeto`, `branch_producao`, `url`.
- Backend (`backend.tf`): `backend "local"` com caminho
  `/home/jenkins/tfstate/cloudflare/terraform.tfstate` — o state ativo vive
  no volume Docker `terraform_state` dentro do agente. Nao versionar
  `*.tfstate`. Backup: `docker cp terraform-agent:/home/jenkins/tfstate/cloudflare/terraform.tfstate "$env:USERPROFILE\terraform-cloudflare-backup-$(Get-Date -Format yyyyMMdd-HHmmss).tfstate"` (fora do repo, pipeline parada).
- Se o projeto Pages ja existir, **transfira o state uma unica vez** antes do
  primeiro `apply` pelo Jenkins (nunca depois de um `apply`):

```powershell
docker exec terraform-agent mkdir -p /home/jenkins/tfstate/cloudflare
docker cp .\terraform.tfstate terraform-agent:/home/jenkins/tfstate/cloudflare/terraform.tfstate
docker exec -u root terraform-agent chown -R jenkins:jenkins /home/jenkins/tfstate
docker exec terraform-agent test -s /home/jenkins/tfstate/cloudflare/terraform.tfstate
```

### `plan` vs `apply`

- `terraform plan` — so **planeja**: compara configuracao `.tf` com o state e
  com a realidade na Cloudflare; salva o plano em `plano.tfplan`, mostra no
  console e **nada muda na infraestrutura**.
- `terraform apply plano.tfplan` — **executa**: aplica exatamente o plano
  salvo e aprovado por uma pessoa. Na pipeline, `plan` vem antes da etapa
  `input`, entao o humano revisa o plano antes de qualquer mudanca.

### Por que mudar so o HTML nao muda o plano?

O Terraform gerencia **apenas o projeto Pages** (nome, conta, branch), nao o
conteudo dentro de `site/`. Editar `site/index.html` nao altera nenhum `.tf`,
logo o plano sera `No changes`. O conteudo vai ao ar na etapa **Publicar**
(`wrangler pages deploy site`), depois da aprovacao. E por isso a aprovacao e
exigida mesmo quando o plano mostra `No changes`.

### Credenciais (nunca no Git)

No Jenkins (**Gerenciar Jenkins -> Credenciais -> System -> Global**), criar
`Secret text`:

- ID `cloudflare-api-token` — token Cloudflare com
  `Account / Cloudflare Pages / Edit` na conta do projeto.
- ID `cloudflare-account-id` — Account ID da Cloudflare.
- ID `sonarqube-token` — token de usuario do SonarQube.

Tokens que faltam para eu executar por voce: Cloudflare API token, Cloudflare
Account ID, SonarQube token, secret do agente Jenkins e versao exata do
Terraform + nome exato do projeto Pages ja existente. Coloque cada valor no
lugar indicado acima (Jenkins credenciais / variavel `TF_VAR_account_id` /
SonarQube) — nunca dentro do `Jenkinsfile`, `.tf` ou commit.

## 7. SonarQube

- Config: `sonar-project.properties` (`projectKey=unisin-site`, `sources=site`).
- Scanner: `sonarqube-scanner` via `npm ci` (etapa `Analisar SonarQube`).
- Jenkins: `withSonarQubeEnv('SonarQube')` + `waitForQualityGate`.
- Prints: dashboard do projeto no SonarQube com Quality Gate Passed,
  lista de issues (se houver) e comparacao antes/depois da correcao da
  secao 8.

## 8. Falha e correcao (rodar apos uma execucao verde)

1. Rode a pipeline completa uma vez com sucesso (Build Now -> aprovar).
2. **Injete o erro** (qualquer um destes quebra o `html-validate`):
   - em `site/index.html`, troque `<a href="sobre.html" class="button">` por
     `<img src="ops.png">` (sem `alt`) — erro `wcag/h37`;
   - ou duplique um `id`, ou feche uma tag a menos (erro `close-order`).
   Exemplo minimo (so o erro, mantenha o resto):

   ```diff
   - <a href="sobre.html" class="button">Conheça o Unisin</a>
   + <img src="ops.png" id="demo" alt="demo"><img src="ops2.png" id="demo">
   ```

   (segunda imagem sem `alt` + `id` duplicado -> 2 erros detectados.)
3. Commit + push do erro, rode a pipeline. Esperado: a etapa
   **Validar HTML** falha e **Publicar site nao executa**.
   Print: Console Output com `error ... wcag/h37` / `no-dup-id` e stages
   Planjar/Aplicar/Publicar sem rodar.
4. Corrija (volte o HTML ou adicione `alt` e `id` unico), novo commit, rode
   de novo. Pipeline verde, site publicado. Abra o site e navegue
   `index.html` -> `sobre.html` e de volta (o fim da pipeline sozinho nao
   prova a navegacao).

Validacao local do validador (sem Jenkins):

```powershell
npm ci
npx html-validate site/*.html   # 0 = ok, != 0 = falha e mostra a linha
```

## 9. Checklist de evidencias para o Teams

- [ ] Nomes dos integrantes (editar cabecalho deste README).
- [ ] Links: repositorio GitHub + site publicado (`terraform output -raw url`).
- [ ] Print do quadro (`Kaban.xlsx`).
- [ ] Print do PR revisado (PR #1 + PR da pipeline) com comentario do colega.
- [ ] Prints Jenkins: pipeline verde, pipeline com falha (etapa Validar HTML),
      stage de aprovacao.
- [ ] Print SonarQube: projeto + Quality Gate.
- [ ] Print do `terraform plan` (console) e `terraform output url`.
- [ ] Relatorio de 1 pagina: problema provocado, identificacao no log,
      correcao (commit), aprendizado. (Rascunho abaixo para adaptar.)

### Rascunho do relatorio (adaptar com os commits reais)

> Problema: inserimos `<img src=ops2.png id=demo>` sem `alt` e com `id`
> duplicado em `site/index.html`. Identificacao: etapa `Validar HTML`
> falhou com `wcag/h37` + `no-dup-id`, pipeline abortou antes de `Planejar`
> e `Publicar site` nao rodou (log + stages). Correcao: commit `fix: ...`
> removendo o `id` duplicado e adicionando `alt`, revalidacao local
> `npx html-validate` com saida 0, nova pipeline verde e navegacao testada.
> Aprendizado: validacao automatizada bloqueia erro de HTML antes da
> publicacao; erro que antes iria ao ar foi barrado na pipeline.

## 10. Subir para o GitHub (sem `Docs/`)

```powershell
git checkout -b feature/pipeline-devops
terraform fmt
git status
git add .gitignore Jenkinsfile *.tf .terraform.lock.hcl package.json package-lock.json sonar-project.properties .htmlvalidate.json docker-compose.yml Dockerfile.agent README.md site tests Kaban.xlsx
git commit -m "feat: pipeline Jenkins com validacao HTML, Sonar, Terraform e Wrangler"
git push -u origin feature/pipeline-devops
```

Depois: abrir PR no GitHub, colega revisa/comenta, merge em `main`.
Nao adicione `Docs/`, `node_modules/`, `*.tfstate`, `plano.tfplan`.

### Respostas rapidas para a apresentacao

- **Fluxo continuo:** commit -> PR -> merge -> pipeline (checkout, validar,
  analisar, plan, aprovar, apply, publicar) sem passo manual de deploy.
- **Feedback frequente:** cada push/PR gera validacao HTML + Sonar + plano
  Terraform em minutos, antes de publicar.
- **Aprendizado com os erros:** erro proposital de HTML aborta na etapa
  `Validar HTML` com linha/mensagem exatas, antes de qualquer aplicacao ou
  deploy; a correcao vira novo commit e nova execucao verde.
