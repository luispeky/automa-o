# Configuração da WhatsApp Cloud API (Ominitech)

Este projeto usa a **WhatsApp Cloud API oficial da Meta** — não a Evolution/Baileys.
O gateway é hospedado pela Meta (`https://graph.facebook.com`); o n8n apenas **recebe**
os webhooks de mensagem e **envia** as respostas via Graph API.

## Pré-requisitos na Meta

1. Conta no **Meta for Developers**: https://developers.facebook.com
2. Um **App** do tipo *Business* com o produto **WhatsApp** adicionado.
3. Um **WhatsApp Business Account (WABA)** e um **número de telefone** registrado
   (pode começar com o número de teste gratuito que a Meta fornece).
4. Conta no **Meta Business Manager** (business.facebook.com) para verificação do negócio
   quando for para produção.

## Variáveis (no `.env`)

| Variável | Onde obter |
|---|---|
| `WHATSAPP_TOKEN` | App → WhatsApp → *API Setup* (token temporário de 24h) ou um **System User token permanente** (recomendado p/ produção) |
| `WHATSAPP_PHONE_NUMBER_ID` | App → WhatsApp → *API Setup* → campo **Phone number ID** (NÃO é o telefone) |
| `WHATSAPP_VERIFY_TOKEN` | **Você inventa** uma string secreta; a mesma vai no painel da Meta ao cadastrar o webhook |

> O `WHATSAPP_PHONE_NUMBER_ID` também chega em cada webhook
> (`entry[].changes[].value.metadata.phone_number_id`); o workflow usa o do payload e
> cai para a variável de ambiente como fallback.

## URL pública (obrigatória)

A Meta chama o seu webhook pela internet, então o n8n precisa de uma **URL pública HTTPS**.

- **Produção:** domínio próprio + proxy reverso (Nginx/Caddy/Traefik) com TLS na frente do n8n.
- **Desenvolvimento:** um túnel, por exemplo:
  ```powershell
  # Cloudflare Tunnel
  cloudflared tunnel --url http://localhost:5678
  # ou ngrok
  ngrok http 5678
  ```
  Use a URL HTTPS gerada. Defina também `WEBHOOK_URL` no n8n para essa URL pública.

O endpoint do webhook do workflow é o caminho `/webhook/ominitech-webhook`, ou seja:

```
https://SEU_DOMINIO_PUBLICO/webhook/ominitech-webhook
```

## Cadastrar o webhook no painel da Meta

App → **WhatsApp → Configuration → Webhook → Edit**:

| Campo | Valor |
|---|---|
| **Callback URL** | `https://SEU_DOMINIO_PUBLICO/webhook/ominitech-webhook` |
| **Verify token** | o mesmo valor de `WHATSAPP_VERIFY_TOKEN` |

Ao salvar, a Meta faz um **GET** com `hub.mode`, `hub.verify_token` e `hub.challenge`.
O workflow tem um fluxo dedicado (**Webhook Verify → Token Válido? → Responder Challenge**)
que valida o token e devolve o `hub.challenge` — é isso que faz a Meta aceitar o endpoint.

Depois, em **Webhook fields**, assine o campo **`messages`**.

## Endpoints da Graph API usados

Base: `https://graph.facebook.com/v21.0`

| Ação | Método | Rota |
|---|---|---|
| Enviar mensagem | POST | `/{PHONE_NUMBER_ID}/messages` |

Header: `Authorization: Bearer <WHATSAPP_TOKEN>` + `Content-Type: application/json`.

### Corpo do envio de texto (formato usado pelo n8n)

```http
POST /v21.0/<PHONE_NUMBER_ID>/messages
Authorization: Bearer <WHATSAPP_TOKEN>
Content-Type: application/json

{
  "messaging_product": "whatsapp",
  "recipient_type": "individual",
  "to": "5591999999999",
  "type": "text",
  "text": { "preview_url": false, "body": "Mensagem aqui" }
}
```

> O `to` é o telefone que veio em `messages[].from` — responda exatamente a esse valor
> (não reformate o "9º dígito"; a Meta roteia corretamente).

## Janela de 24 horas (importante)

A Cloud API só permite **texto livre** dentro da **janela de 24h** após a última mensagem
do cliente. Como o Ominitech é **reativo** (o cliente sempre escreve primeiro e a resposta é
imediata), o fluxo de menus funciona sem *templates*. Se um dia você quiser **iniciar**
conversa (fora da janela), aí sim precisará de **message templates** aprovados pela Meta.

## Observações

- **Token temporário** do API Setup expira em 24h — para algo estável, gere um
  **System User token** permanente em Business Settings → Users → System Users.
- **Limites de mensagens** (tiers) e **cobrança por conversa** seguem a política da Meta.
- Para trocar o número da central, basta atualizar `WHATSAPP_PHONE_NUMBER_ID` e o token.
