# Ominitech

Atendimento inicial automatizado no WhatsApp por **menus numéricos**, com
encaminhamento para atendimento humano. Sem IA nesta versão — foco em
**estabilidade e implementação rápida**.

## Stack

| Componente | Função |
|---|---|
| **WhatsApp Cloud API (Meta)** | Gateway **oficial** do WhatsApp (enviar/receber mensagens) — hospedado pela Meta |
| **n8n** | Orquestração do fluxo (máquina de estados) |
| **PostgreSQL** | Estado da conversa + protocolos (banco único, 2 bancos: n8n + ominitech) |
| **Google Sheets** | Registro final dos atendimentos |

> **API oficial:** este projeto usa a WhatsApp Cloud API da Meta (não a Evolution/Baileys).
> Não há QR Code nem container de WhatsApp local. Em troca, **a Meta precisa alcançar o
> seu n8n por uma URL pública HTTPS** (domínio + proxy em produção, ou um túnel como
> Cloudflare Tunnel/ngrok em desenvolvimento). Ver [docs/02-execucao.md](docs/02-execucao.md).

## Estrutura do projeto

```
ominitech/
├── docker-compose.yml          # toda a infraestrutura
├── .env / .env.example         # variáveis e segredos
├── README.md
├── docs/
│   ├── 01-instalacao.md        # subir o ambiente
│   ├── 02-execucao.md          # conectar WhatsApp (Cloud API / Meta)
│   ├── 03-importar-workflow.md # importar o fluxo no n8n
│   └── 04-testes.md            # testar o fluxo completo
├── postgres/
│   └── init/01-init-databases.sql
├── whatsapp/
│   └── README-config.md        # configurar app Meta + webhook
└── n8n/
    └── workflows/
        ├── ominitech-atendimento.json          # << IMPORTE ESTE no n8n
        ├── ominitech-atendimento.template.json # fonte (com placeholders)
        └── build-workflow.ps1                 # regenera o JSON final
```

## Início rápido (TL;DR)

```powershell
# 1. Variáveis
Copy-Item .env.example .env   # e edite as senhas/chaves

# 2. Subir tudo
docker compose up -d

# 3. Acessos
#   n8n  -> http://localhost:5678
```

Depois siga, na ordem:
1. [docs/01-instalacao.md](docs/01-instalacao.md)
2. [docs/03-importar-workflow.md](docs/03-importar-workflow.md)
3. [docs/02-execucao.md](docs/02-execucao.md) (configurar a WhatsApp Cloud API)
4. [docs/04-testes.md](docs/04-testes.md)

## Fluxo de atendimento

```
Cliente envia mensagem
      │
      ▼
MENU INICIAL → 1 Passageiro / 2 Motorista
      │
      ▼
SUBMENU (7 opções por trilha)
      │
      ▼
COLETA de dados (perguntas da opção)
      │
      ▼
Protocolo OM-AAAAMMDD-XXXX  +  Google Sheets  +  handoff humano
```

> Comandos globais: digite **0** (ou *menu*) a qualquer momento para voltar ao início.

## Protocolo

Formato **`OM-AAAAMMDD-XXXX`**, com `XXXX` sequencial diário gerado pela função
PostgreSQL `next_protocol()` (reinicia a cada dia, fuso `America/Belem`).
