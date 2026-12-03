const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const root = path.join(__dirname, '..');

function existe(rel) { return fs.existsSync(path.join(root, rel)); }

test('estrutura do projeto existe', () => {
  const esperados = [
    'site/index.html',
    'site/sobre.html',
    'site/style.css',
    'Jenkinsfile',
    'main.tf',
    'variables.tf',
    'backend.tf',
    'outputs.tf',
    'docker-compose.yml',
    'Dockerfile.agent',
    'package.json',
    'package-lock.json',
    'sonar-project.properties',
    '.htmlvalidate.json',
    '.gitignore',
    'README.md',
  ];
  for (const f of esperados) assert.ok(existe(f), `faltando: ${f}`);
});

test('Jenkinsfile tem etapas reais exigidas', () => {
  const j = fs.readFileSync(path.join(root, 'Jenkinsfile'), 'utf8');
  for (const trecho of ['checkout scm', 'html-validate', 'sonar', 'terraform plan', 'terraform apply', 'wrangler pages deploy', 'input']) {
    assert.ok(j.toLowerCase().includes(trecho.toLowerCase()), `Jenkinsfile sem: ${trecho}`);
  }
});

test('terraform gerencia cloudflare_pages_project sem segredo', () => {
  const main = fs.readFileSync(path.join(root, 'main.tf'), 'utf8');
  assert.ok(main.includes('cloudflare_pages_project'), 'main.tf sem recurso Pages');
  assert.ok(!main.includes('token'), 'main.tf com token?');
  const backend = fs.readFileSync(path.join(root, 'backend.tf'), 'utf8');
  assert.ok(backend.includes('/home/jenkins/tfstate'), 'backend.tf sem path do volume');
});

test('compose sobe jenkins + sonarqube', () => {
  const c = fs.readFileSync(path.join(root, 'docker-compose.yml'), 'utf8');
  for (const s of ['jenkins', 'sonarqube', 'sonarqube-db']) assert.ok(c.includes(s), `compose sem ${s}`);
});

test('Docs não rastreado', () => {
  const gi = fs.readFileSync(path.join(root, '.gitignore'), 'utf8');
  assert.ok(gi.includes('Docs/'), '.gitignore sem Docs/');
});
