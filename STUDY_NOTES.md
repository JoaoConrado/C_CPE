# Notas de Referência — SAP C_CPE (sessão de estudo)

> Rascunho gerado a partir da prática real (Fases 1-5 implementadas e testadas de ponta a ponta).
> Objetivo: servir de cola rápida pra prova (formato open-book, valida aplicação/objetos).

---

## Estrutura de um projeto CAP

```
projeto/
├── db/schema.cds          # entidades (equivalente a models.py)
├── srv/service.cds         # exposição + escopo/segurança (@restrict, @requires)
├── srv/service.js           # wiring — registra os handlers no serviço
├── srv/handlers/*.js        # lógica de negócio (before/on/after)
├── package.json              # cds.requires: db, auth, serviços externos
├── xs-security.json          # catálogo de scopes/roles (gerado, não escrito manual)
└── mta.yaml                  # deploy (Cloud Foundry)
```

Comandos de setup:
```bash
cds init .
cds add nodejs      # gera package.json com script cds-serve + sqlite dev
cds add xsuaa       # gera xs-security.json + config produção
cds add hana        # driver HANA pra produção (sqlite continua no dev)
cds add mta         # gera mta.yaml
cds watch           # roda local
```

---

## Fase 1 — Modelagem CDS

```cds
namespace meu.namespace;
using { managed, cuid } from '@sap/cds/common';

entity Pai : cuid, managed {
  nome  : String(100) @mandatory;
  filhos : Composition of many Filho on filhos.pai = $self;  // 1:n forte (dono do ciclo de vida)
  relacionados : Association to many Outro on relacionados.pai = $self; // 1:n fraca
}
```
- **Composition**: dono do ciclo de vida (deletar o pai deleta os filhos)
- **Association**: referência, sem posse
- **n:n**: entidade associativa no meio (tabela de junção), ex: `Approvals` entre `ExpenseReports` e `Employees`
- `@mandatory` — CUIDADO: valida na camada de protocolo OData, **antes** de qualquer handler `before` (mesmo com `.prepend()`). Não usar em campo que o servidor vai auto-preencher.

---

## Fase 2 — Lógica custom (handlers)

| Handler | Quando roda | Uso |
|---|---|---|
| `before` | Antes da operação | Validação (`req.reject()`), enriquecimento de input |
| `on` | Substitui a operação padrão | Obrigatório em custom actions (não têm handler padrão); cache (pode pular a operação real) |
| `after` | Depois de persistido | Enriquecer resposta, side-effects (fila, log, evento) — NÃO serve pra validar/abortar |

```js
srv.before(['CREATE','UPDATE'], 'Entidade', (req) => { if (cond) req.reject(400, 'msg'); });

srv.on('minhaAction', 'Entidade', async (req) => {
  // única forma de implementar uma action custom — não existe default
});

srv.after(['CREATE'], 'Entidade', async (result, req) => {
  // side-effect, ex: recalcular campo agregado no pai
});
```

Custom action no `.cds`:
```cds
entity X as projection on db.X actions {
  action minhaAction(param: String) returns X;
};
```
⚠️ Nunca nomear action `reject` — colide com `req.reject()` do framework (usar `decline` ou similar).

Ordem forçada (rodar antes de generic handlers como `@mandatory`):
```js
srv.prepend(() => {
  srv.before('CREATE', 'Entidade', handler);
});
```

---

## Fase 3 — Segurança (XSUAA + @restrict)

```cds
@requires: 'authenticated-user'
service MeuServico {
  @restrict: [
    { grant: 'CREATE', to: 'Role1' },
    { grant: ['READ','UPDATE'], to: 'Role1', where: 'campo.email = $user.email' },
    { grant: ['READ','UPDATE','DELETE'], to: 'Role2' }   // NUNCA usar '*' se quiser excluir uma action específica de outra role
  ]
  entity X as projection on db.X;
}
```

**Regras que doeram na prática (guardar):**
1. `$user` sozinho = username. Atributo customizado exige `$user.<attr>` (ex: `$user.email`)
2. `@restrict` é avaliado em **OR** — dar `grant: '*'` pra uma role libera TODAS as actions, mesmo as restritas especificamente a outra role. Só listas explícitas bloqueiam de verdade.
3. Instância-based `where` não funciona em `CREATE` (linha ainda não existe pra avaliar join) — só em READ/UPDATE/DELETE. Pra CREATE, resolver a autoria num `before` (com `prepend`) e nunca confiar no valor enviado pelo cliente.

Mock users (`package.json`, só dev local):
```json
"cds": { "requires": { "auth": { "kind": "mocked", "users": {
  "alice": { "roles": ["Role1"], "attr": { "email": "alice@x.com" } }
}}}}
```
Atributos customizados (email, etc.) **precisam** ficar dentro de `"attr": {...}` — se ficar solto na raiz do user, `$user.email` não resolve.

Regenerar scopes/roles a partir das annotations:
```bash
cds compile srv --to xsuaa > xs-security.json
```

---

## Fase 4 — Consumo de serviço externo

```json
// package.json
"cds": { "requires": { "MeuServicoExterno": {
  "kind": "rest", "credentials": { "url": "https://api.exemplo.com" }, "timeout": 3000
}}}
```
```js
const srv = await cds.connect.to('MeuServicoExterno');
const data = await srv.get('/rota');
```

**Camadas de resiliência — onde cada coisa mora:**
| Conceito | Onde |
|---|---|
| Timeout | config (`cds.requires`) |
| Retry exponencial | wrapper isolado (ex: `srv/lib/resilient-call.js`), nunca duplicado em cada handler |
| Fallback | dentro do wrapper, decisão de negócio ("se falhar, assumo o quê?") |
| Cache | `on` (só ele pode pular a operação real) |
| Idempotência | checagem de estado antes de agir, dentro do `on` |
| Fila/evento | `after` (reage a algo que já aconteceu) — `srv.emit('Evento', payload)` |

---

## Fase 5 — Deploy (Cloud Foundry)

Ferramentas necessárias (nem sempre pré-instaladas):
```bash
winget install CloudFoundry.CLI.v8
winget install ezwinports.make          # dependência oculta do mbt
npm install -g --allow-scripts=mbt mbt  # instalar GLOBAL, não local (self-lock no npm ci)
cf install-plugin -r CF-Community multiapps -f
```

Fluxo de deploy:
```bash
cf login -a <API_ENDPOINT_da_subaccount>   # pega o endpoint certo no Cockpit, varia por região
cf target -o <ORG> -s <SPACE>
cds build --production                       # valida compilação HANA
mbt build                                     # gera .mtar em mta_archives/
cf deploy mta_archives/<nome>.mtar
```

Checagens pós-deploy:
```bash
cf apps                              # status dos módulos (db-deployer fica "stopped" = normal, é task)
cf tasks <nome>-db-deployer          # confirma se o schema subiu (state: SUCCEEDED)
cf service-key <nome>-auth <key>     # pega client_id/secret pra gerar token de teste
```

Testar endpoint real (token via password grant, JWT):
```powershell
$resp = Invoke-RestMethod -Uri "<token_url>/oauth/token" -Method Post -Body @{
  grant_type="password"; username="..."; password="..."; client_id="..."; client_secret="..."
}
Invoke-RestMethod -Uri "<url_do_app>/odata/v4/servico/Entidade" -Headers @{ Authorization = "Bearer $($resp.access_token)" }
```
⚠️ Nunca colar token/senha em texto puro num chat/log — tratar como credencial.

Banco em produção: `@cap-js/hana` (dependency) vs `@cap-js/sqlite` (devDependency apenas) — o CAP escolhe sozinho pelo profile (`npm ci --production` não instala devDeps, então sqlite some e hana assume).

Role Collections são geradas automaticamente no `mta.yaml` a partir do `xs-security.json` — mas **atribuir usuário real a uma role collection é manual**, no Cockpit (Security → Users → Assign Role Collection).

---

## Fase 1.5 — Fiori Elements (UI)

Tudo isso vive no `service.cds`, em cima da entidade projetada — não precisa de código de UI manual:

```cds
@UI.headerInfo: { typeName: 'X', typeNamePlural: 'Xs', title: { value: 'campo' } }
@UI.selectionFields: [ campoA, campoB ]     // filtros do List Report
@UI.lineItem: [ { value: campo, label: 'Rótulo', criticality: campoCriticality } ]
@UI.facets: [
  { $Type: 'UI.ReferenceFacet', ID: 'Geral', Label: 'Dados Gerais', Target: '@UI.FieldGroup#Geral' },
  { $Type: 'UI.ReferenceFacet', ID: 'Itens', Label: 'Itens', Target: 'itemsAssociation/@UI.LineItem' }
]
@UI.fieldGroup#Geral: { Data: [ { Value: campo, Label: 'Rótulo' } ] }
entity X as projection on db.X { *, case when a then 1 else 0 end as campoCriticality : Integer };
```

**Value help sem entidade extra:** se o campo for baseado num `type ... enum { A; B; C; }` no `schema.cds`, o CAP anota `@assert.range` sozinho e o Fiori já mostra dropdown fixo — não precisa criar entidade tipo "categorias" à parte (isso não é nem sintaxe CDS válida como projection-on-array literal).

⚠️ **CASE em CDS**: usar a forma "searched case" (`case when cond then x ... end`), não a forma "simple case" (`case campo when valor then x end`) — a segunda não compila.

**Validar sem abrir navegador**, direto no terminal:
```bash
curl -u user: "http://localhost:4004/odata/v4/servico/\$metadata" | grep -o 'Term="UI\.[^"]*"'   # confirma que as annotations compilaram
curl -o /dev/null -w "%{http_code}" -u user: "http://localhost:4004/\$fiori-preview/Servico/Entidade"  # 200 = preview funcional
```

**App Fiori Elements standalone** (pra empacotar/deployar fora do preview automático), estrutura mínima:
```
app/<nome>/
├── webapp/manifest.json   # sap.app.dataSources apontando pro OData; sap.ui5.routing com ListReport/ObjectPage
├── webapp/Component.js     # extends sap/fe/core/AppComponent, metadata: { manifest: "json" }
├── webapp/index.html       # só pra teste local no navegador
├── ui5.yaml                  # framework SAPUI5 + libs (sap.fe.templates, sap.ui.comp, etc.)
└── package.json               # devDependencies: @ui5/cli, @sap/ux-ui5-tooling
```
Pra isso empacotar no deploy, o `mta.yaml` precisa de um módulo `type: html5` próprio (builder custom rodando `ui5 build`) **além** do `com.sap.application.content` — o `cds build` sozinho **não builda UI5**, só `db`/`srv`. Sem `@sap/ux-ui5-tooling` + `@ui5/cli` instalados como devDependency, nem o `ui5 build` roda.

---

## Fase 6 — CI/CD, Logging, Work Zone

```bash
cds add github-actions         # gera .github/workflows/{test,cf,release}.yaml
cds add application-logging     # bind do Application Logging Service no mta.yaml
cds add workzone-standard       # traz junto destination + html5-repo; gera módulos de app-deployer
```

**GitHub Actions pra deploy de verdade** precisa de secrets configurados no repo (Settings → Secrets and variables → Actions): `CF_API`, `CF_ORG`, `CF_SPACE`, `CF_USERNAME`, `CF_PASSWORD` (ou vars pros não-sensíveis). Sem isso o workflow existe mas falha ao rodar.

**Work Zone** não é só anotação — o `app-deployer` (`com.sap.application.content`) precisa referenciar o artefato já empacotado de cada app HTML5:
```yaml
build-parameters:
  build-result: resources
  requires:
    - artifacts: [ nome-do-app.zip ]
      name: <nome-do-modulo-html5>
      target-path: resources/
```
Depois do deploy, criar o site em si (tile, grupo, role) ainda é manual no Cockpit — BTP Cockpit → Work Zone → Sites → Create Site → adicionar o app do HTML5 Repository como tile.

---

## Ainda pendente de praticar (gaps conhecidos)

- **Redeploy final no BTP** com UI + logging + Work Zone — sessão foi interrompida por expiração do `cf login`; falta rodar `cf login` de novo e `cf deploy mta_archives/c_cpe_1.0.0.mtar`
- **Criar o site do Work Zone no Cockpit** (tile, grupo, role) — depende do redeploy acima
- **Configurar secrets do GitHub Actions** e validar uma execução real do pipeline
- **Testar o app Fiori Elements num navegador de verdade** (só validamos via curl/HTTP status, nunca abrimos visualmente)
- **BAS de verdade** — nunca testado; treinar o fluxo "aba do claude.ai ao lado + copiar/colar manual", já que a extensão do Claude Code provavelmente não roda lá dentro
- **Simulado cronometrado** — refazer os checkpoints sem ajuda automatizada, só validação
