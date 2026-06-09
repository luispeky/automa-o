# 03 — Importar o workflow no n8n

## Passo 1 — Primeiro acesso ao n8n

1. Abra http://localhost:5678
2. Crie o usuário **owner** (e-mail + senha).

## Passo 2 — Criar as credenciais

O workflow usa 2 credenciais. Crie-as **antes** de importar (ou re-selecione depois).

### a) PostgreSQL (estado + protocolo)

Em **Credentials → New → Postgres**:

| Campo | Valor |
|---|---|
| Host | `postgres` |
| Database | `ominitech` |
| User | `ominitech` (o do `.env`) |
| Password | a senha do `.env` |
| Port | `5432` |
| SSL | `disable` |

Salve com o nome **`Postgres Ominitech`**.

### b) Google Sheets (Service Account)

1. No [Google Cloud Console](https://console.cloud.google.com/):
   - Crie/escolha um projeto → ative a **Google Sheets API**.
   - **IAM & Admin → Service Accounts → Create** → gere uma **chave JSON**.
2. Crie a planilha no Google Sheets:
   - Renomeie a 1ª aba para **`Atendimentos`**.
   - Na **linha 1**, crie exatamente estes cabeçalhos (uma coluna cada):
     `Protocolo | DataHora | Telefone | Nome | Trilha | Categoria | Dados | Status`
   - **Compartilhe** a planilha com o e-mail da Service Account (permissão *Editor*).
   - Copie o **ID da planilha** (na URL, entre `/d/` e `/edit`) e coloque em
     `GOOGLE_SHEET_ID` no `.env`; depois rode `docker compose up -d` para aplicar.
3. No n8n, **Credentials → New → Google Service Account API** e cole o conteúdo do JSON.
   Salve como **`Google Service Account Ominitech`**.

## Passo 3 — Importar o fluxo

1. No n8n: menu **(⋯) → Import from File**.
2. Selecione `n8n/workflows/ominitech-atendimento.json`.
3. O fluxo **Ominitech - Atendimento WhatsApp** aparece no canvas.

## Passo 4 — Vincular credenciais

Os nós abaixo podem aparecer com a credencial "a selecionar". Abra cada um e
escolha a credencial correta:

| Nó | Credencial |
|---|---|
| Buscar Estado | Postgres Ominitech |
| Gerar Protocolo | Postgres Ominitech |
| Salvar Estado | Postgres Ominitech |
| Registrar Google Sheets | Google Service Account Ominitech |

No nó **Registrar Google Sheets**, confirme em *Document* a planilha (via
`{{ $env.GOOGLE_SHEET_ID }}`) e em *Sheet* selecione a aba **Atendimentos**.

## Passo 5 — Ativar

Clique no toggle **Active** (canto superior direito). Isso publica o webhook no caminho:

```
/webhook/ominitech-webhook
```

Esse é o endpoint que você cadastra na Meta como **Callback URL**, usando a sua URL
pública HTTPS (ver [02-execucao.md](02-execucao.md)):

```
https://SUA_URL_PUBLICA/webhook/ominitech-webhook
```

O mesmo caminho atende a **GET** (verificação `hub.challenge` da Meta) e a **POST**
(mensagens recebidas) — o workflow tem nós separados para cada um.

> ⚠️ O workflow **precisa estar ativo** — só o webhook de produção
> (`/webhook/...`) recebe da Meta. O modo de teste usa `/webhook-test/...`.

## Como o fluxo funciona (resumo)

```
Webhook → Normalizar → Buscar Estado → Máquina de Estados → Finalizar?
                                                              ├─ sim → Gerar Protocolo → Aplicar Protocolo
                                                              │         → Registrar Google Sheets → Restaurar ┐
                                                              └─ não ───────────────────────────────────────┤
                                                                                                Consolidar ──┘
                                                                              → Salvar Estado → Enviar WhatsApp
```

- **Normalizar**: extrai telefone + texto do payload da Cloud API; ignora callbacks de
  status (entregue/lido) e eventos sem mensagem.
- **Buscar Estado**: garante uma linha em `conversation_state` (cria se novo).
- **Máquina de Estados**: decide a resposta, o próximo estado e se finaliza.
- **Gerar Protocolo**: `SELECT next_protocol()` → `OM-AAAAMMDD-XXXX`.
- **Registrar Google Sheets**: grava a linha do atendimento.
- **Salvar Estado / Enviar WhatsApp**: persiste o estado e responde ao cliente.

## Regerar o JSON (se editar a lógica)

A lógica vive em `build-workflow.ps1`. Para regenerar o importável:

```powershell
powershell -ExecutionPolicy Bypass -File n8n/workflows/build-workflow.ps1
```

➡️ Próximo: [02-execucao.md](02-execucao.md)
