# 02 — Execução: conectar o WhatsApp (Cloud API oficial da Meta)

Pré-requisitos: ambiente no ar (`docker compose up -d`) e workflow **ativo** no n8n
(ver [03-importar-workflow.md](03-importar-workflow.md)).

Aqui não há QR Code. Vamos criar o app na **Meta**, pegar as credenciais e cadastrar o
**webhook** apontando para o seu n8n. Detalhes complementares em
[../whatsapp/README-config.md](../whatsapp/README-config.md).

## Passo 1 — Criar o app e o número na Meta

1. Acesse https://developers.facebook.com → **My Apps → Create App** → tipo **Business**.
2. No app, adicione o produto **WhatsApp**.
3. Em **WhatsApp → API Setup** você verá:
   - um **número de teste** gratuito (ou registre o seu número de produção);
   - o **Phone number ID**;
   - um **token temporário** (24h).

## Passo 2 — Preencher o `.env`

No `.env`, defina:

```dotenv
WHATSAPP_TOKEN=<token da Meta>
WHATSAPP_PHONE_NUMBER_ID=<Phone number ID>
WHATSAPP_VERIFY_TOKEN=<uma string secreta que você inventa>
```

Aplique:

```powershell
docker compose up -d
```

> O token do *API Setup* expira em 24h. Para produção, gere um **System User token**
> permanente (Business Settings → Users → System Users). Ver
> [../whatsapp/README-config.md](../whatsapp/README-config.md).

## Passo 3 — Expor o n8n por uma URL pública HTTPS

A Meta chama o webhook pela internet. Em **desenvolvimento**, um túnel resolve:

```powershell
# Opção A — Cloudflare Tunnel
cloudflared tunnel --url http://localhost:5678

# Opção B — ngrok
ngrok http 5678
```

Anote a URL HTTPS gerada (ex.: `https://abc123.trycloudflare.com`). Em **produção**,
use um domínio próprio com proxy reverso (Nginx/Caddy/Traefik) e TLS.

> Defina também `WEBHOOK_URL` no serviço n8n (no `docker-compose.yml`) igual à sua URL
> pública, para o n8n montar os links de webhook corretamente.

## Passo 4 — Cadastrar o webhook na Meta

No app: **WhatsApp → Configuration → Webhook → Edit**:

| Campo | Valor |
|---|---|
| **Callback URL** | `https://SUA_URL_PUBLICA/webhook/ominitech-webhook` |
| **Verify token** | exatamente o `WHATSAPP_VERIFY_TOKEN` do `.env` |

Ao clicar em **Verify and save**, a Meta faz um **GET** com `hub.challenge`. O workflow
(nós **Webhook Verify → Token Válido? → Responder Challenge**) valida o token e devolve o
desafio. Se o token bater, a Meta aceita o endpoint. ✅

Depois, em **Webhook fields**, clique em **Manage** e **assine** o campo **`messages`**.

## Passo 5 — Pronto para atender

Com o webhook verificado, o campo `messages` assinado e o workflow **ativo**, qualquer
mensagem enviada ao número da central dispara o fluxo. Faça um teste
(ver [04-testes.md](04-testes.md)).

## Solução de problemas

| Sintoma | Causa provável | Ação |
|---|---|---|
| Meta não verifica o webhook | URL não pública / token diferente | confira HTTPS acessível e `WHATSAPP_VERIFY_TOKEN` igual nos dois lados |
| Verifica mas não chega mensagem | campo `messages` não assinado | assine `messages` em *Webhook fields* |
| n8n não recebe nada | workflow inativo | ative o toggle **Active** |
| Erro 401 ao responder | token expirado/errado | renove o `WHATSAPP_TOKEN` (use System User token permanente) |
| Erro 400 "recipient" | número fora da janela de 24h ou não permitido | no modo de teste, adicione o destinatário na lista de números de teste |

➡️ Próximo: [04-testes.md](04-testes.md)
