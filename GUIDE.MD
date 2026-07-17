Plano de Estudo — SAP C_CPE (Backend Developer, SAP Cloud Application Programming Model)
Sobre a certificação
Formato: novo formato SAP ("System Based Assessment") — 1 atividade prática, não múltipla escolha
Cut score: 100% — não é "acertar X% de questões", é entregar o cenário funcionando corretamente. Não existe "quase certo".
IA é permitida na prova (open-book, incluindo Copilot/ChatGPT/Joule) — mas o exame testa se você sabe validar o que a IA sugere, não só copiar
Stack: CAP com Node.js/JavaScript ou Java, CDS (Core Data Services), Fiori Elements, SAP BTP (Cloud Foundry e/ou Kyma runtime)
Ambiente já configurado
Node.js: v24.15.0 (LTS atual)
@sap/cds-dk (global): 10.0.4
Desenvolvimento local em VS Code (não obrigatório usar Business Application Studio, mas a prova provavelmente roda no BAS — vale se familiarizar com ele também)
⚠️ Nota: o projeto de prática deve ficar em pasta separada do repositório de trabalho real (sap-skills da Coinov) — não misturar estudo de certificação com código/dados da empresa.

Roteiro por fases
Fase 1 — Fundamentos do CAP e modelagem CDS
Estrutura de projeto CAP (db/, srv/, app/), convenções de pastas
Modelagem CDS: entidades, associations vs. compositions, annotations (@readonly, @mandatory, @cds.persistence.exists), managed/unmanaged
Checkpoint: domain model com 3+ entidades relacionadas (1:n e n:n), cds watch rodando sem erro, Fiori preview automático funcionando
Fase 1.5 — Servindo interfaces de usuário no CAP (Fiori Elements)
Annotations de UI: @UI.lineItem, @UI.selectionField, @UI.facet, @UI.identification
List Report e Object Page gerados automaticamente a partir das annotations, sem código de UI manual
value help (@Common.ValueList), labels (@title, @Common.Label), campos calculados na UI
Checkpoint: Object Page navegável a partir de um List Report, com pelo menos 1 value help e 1 facet configurados
Fase 2 — Lógica de negócio custom (Node.js e/ou Java)
Event handlers: before, on, after em srv/*.js (ou .java)
Custom actions/functions, validações, campos derivados
Checkpoint: validação custom + 1 action que dispara lógica de negócio (ex: aprovar/rejeitar registro)
Fase 3 — Segurança e autorização
XSUAA, scopes, role collections
Annotations @requires, @restrict por operação/campo
Checkpoint: restringir CRUD por role e testar com mock users (.cdsrc.json mock auth)
Fase 4 — Consumo de serviços externos
Destination service, cds connect to, remote services (OData/REST)
Checkpoint: consumir um serviço OData externo (ex: SAP API Business Hub sandbox) dentro do projeto
Fase 5 — SAP Business Application Studio + runtime BTP
Deploy em Cloud Foundry (mais provável na prova; revisar Kyma também)
mta.yaml, cf push, HTML5 Application Repository
Checkpoint: deploy do projeto completo (Fases 1-4) no trial BTP
Fase 6 — Git, CI/CD e observabilidade
Git flow dentro do BAS, SAP Continuous Integration and Delivery service
Application Logging service, troubleshooting básico
Checkpoint: pipeline simples de build/deploy + revisão de logs de uma execução
Fase 6.5 — Integrando-se ao SAP Build Work Zone, Standard Edition
Conceito: launchpad/portal onde o app implantado é exposto como tile pro usuário de negócio final
Criar site no Work Zone, adicionar o app HTML5 (via HTML5 Application Repository) como tile, configurar grupos e roles de acesso ao site
Checkpoint: app da Fase 5 acessível como tile dentro de um site do Work Zone trial
Nota pessoal — CAP vs. RAP (paralelo com ABAP/SINOVA)
RAP (ABAP RESTful Application Programming Model) cumpre o mesmo papel que o CAP, só que no stack ABAP (S/4HANA on-premise/private cloud ou BTP ABAP Environment "Steampunk")
Equivalências: CDS View Entity ~ db/schema.cds | Service Definition/Binding ~ srv/service.cds | Behavior Definition/Implementation (validations/determinations/actions) ~ srv/handlers (before/on/after) | PFCG roles ~ @restrict/@requires
Quem consome via HTTP/OData não percebe diferença entre um endpoint CAP ou RAP — a escolha é: RAP quando a lógica já vive dentro do S/4 (extensão de processo existente), CAP quando é app nova e desacoplada ("side-by-side") no BTP puro
Serviços externos (ex: um microsserviço Python/FastAPI rodando em container no Kyma) devem sempre chamar a API exposta (CAP ou RAP), nunca o HANA diretamente — isso preserva as regras de autorização/validação da camada de serviço
CPI (Cloud Integration) não é uma ponte genérica de RPC entre microsserviços próprios — é pra integração com sistemas heterogêneos/legados (IDoc, SOAP, EDI/B2B, mapeamento de formato). Comunicação entre serviços do mesmo landscape usa chamada direta à API ou Event Mesh (assíncrono)
Fase 7 — Simulados e revisão scenario-based
Refazer os checkpoints das Fases 1-4 sem tutorial, só com IA como apoio de validação
2-3 cenários "quebrados" de propósito (association mal modelada, role mal restrita) pra corrigir contra o tempo
Como usar este arquivo com o Claude Code
Ao abrir uma sessão do Claude Code dentro da pasta do projeto de prática CAP, cole este arquivo (ou aponte pra ele) e diga em qual fase está. O assistente pode:

Revisar seu .cds/.js/.java e apontar erro de modelagem/lógica
Montar cenários de prática e simulados
Debugar erro real (colar stack trace/mensagem)
Limitação: sem acesso ao BTP/BAS reais — precisa rodar os comandos e trazer o resultado, a menos que a sessão esteja rodando na própria máquina com acesso ao projeto local.