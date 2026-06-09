# 01 — Instalação do ambiente

## Pré-requisitos

- **Docker Desktop** (Windows/Mac) ou **Docker Engine + Compose** (Linux)
  - Verifique: `docker --version` e `docker compose version`
- Portas livres no host: **5678** (n8n), **5432** (Postgres)
- Uma conta no **Meta for Developers** com um app **WhatsApp** (Cloud API) — ver
  [02-execucao.md](02-execucao.md)
- Uma forma de expor o n8n por **URL pública HTTPS** (domínio + proxy, ou um túnel
  como Cloudflare Tunnel/ngrok) — a Meta precisa alcançar o webhook

## Passo 1 — Configurar variáveis

Na pasta `ominitech/`:

```powershell
Copy-Item .env.example .env
```

Edite o `.env` e troque, no mínimo:

| Variável | O que é |
|---|---|
| `POSTGRES_PASSWORD` | senha do banco |
| `WHATSAPP_TOKEN` | token de acesso da WhatsApp Cloud API (Meta) — ver [02-execucao.md](02-execucao.md) |
| `WHATSAPP_PHONE_NUMBER_ID` | ID do número de telefone na Meta (não é o telefone) |
| `WHATSAPP_VERIFY_TOKEN` | string secreta que você inventa para validar o webhook |
| `N8N_ENCRYPTION_KEY` | chave de criptografia das credenciais do n8n |
| `GOOGLE_SHEET_ID` | preencheremos depois (ver passo de Google Sheets) |

> Os valores de `WHATSAPP_*` saem do painel da Meta. Você pode subir os containers
> agora e preencher essas variáveis ao chegar em [02-execucao.md](02-execucao.md)
> (lembre de rodar `docker compose up -d` de novo para aplicar).

> `GENERIC_TIMEZONE` já vem como `America/Belem` (fuso do Pará).

## Passo 2 — Subir os containers

```powershell
docker compose up -d
```

Na **primeira** subida:
- O Postgres executa `postgres/init/01-init-databases.sql`, criando os bancos
  `n8n` e `ominitech` + as tabelas/função do Ominitech.
- O n8n cria suas tabelas automaticamente.

Acompanhe os logs:

```powershell
docker compose ps
docker compose logs -f n8n
```

## Passo 3 — Validar

| Serviço | URL | Esperado |
|---|---|---|
| n8n | http://localhost:5678 | tela de criação do usuário (1º acesso) |

Para checar o banco Ominitech:

```powershell
docker exec -it ominitech-postgres psql -U ominitech -d ominitech -c "\dt"
docker exec -it ominitech-postgres psql -U ominitech -d ominitech -c "SELECT next_protocol();"
```

A última linha deve retornar algo como `OM-20260604-0001`.

## Comandos úteis

```powershell
docker compose stop          # parar
docker compose start         # iniciar de novo
docker compose restart n8n   # reiniciar um serviço
docker compose down          # remover containers (mantém os volumes/dados)
docker compose down -v       # remover TUDO, inclusive dados (reset total)
```

> ⚠️ As tabelas dos bancos só são criadas na **primeira** vez (volume vazio).
> Se mudar o `01-init-databases.sql`, rode `docker compose down -v` para reaplicar.

➡️ Próximo: [03-importar-workflow.md](03-importar-workflow.md)
