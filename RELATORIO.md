# Registro do erro proposital e correção

## Problema provocado

Após o primeiro deploy verde, inserimos em `site/index.html` duas imagens no lugar do link para “Sobre nós”:

```html
<img src="ops.png" id="demo" alt="demo"><img src="ops2.png" id="demo">
```

A segunda imagem ficou sem `alt` e com `id="demo"` duplicado. Commit `4de5d61`.

## Identificação

O Jenkins compilou o commit#13 e falhou na etapa **Validar HTML**. O console mostrou:

```text
32:58  error  <img> is missing required "alt" attribute  wcag/h37
32:81  error  Duplicate ID "demo"                        no-dup-id
```

Como a falha ocorreu antes de Planejar/Aplicar/Publicar, a etapa **Publicar site** foi pulada. Isso prova que o erro foi barrado antes de qualquer mudança no Cloudflare.

## Correção

Removemos as imagens e restauramos o link original para `sobre.html`. Commit `aa17ee5`.

Validação local com `npx html-validate site/*.html` voltou a passar sem erros. Novo build #14 no Jenkins terminou `SUCCESS`; nenhuma mudança no Terraform e novo deploy no Cloudflare. Depois, a documentação foi ajustada no commit `27420d3` e o build #15 confirmou o estado final verde.

## Aprendizado

A validação automatizada encontrou cada problema com linha e regra exatas. Antes da correção, a pipeline falhou cedo e não fez apply nem deploy. Depois da correção, o fluxo checkout → HTML → Sonar → Terraform → Wrangler concluído, com Quality Gate `OK` e site publicado em `https://unisin-site.pages.dev`.
