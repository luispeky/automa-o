# 04 — Testar o fluxo completo

Pré-requisitos:
- Containers no ar e n8n acessível por **URL pública HTTPS**.
- Webhook **verificado** na Meta e campo **`messages`** assinado.
- Workflow **ativo** no n8n.
- Credenciais Postgres e Google Sheets vinculadas.

## Teste 1 — Saudação / Menu inicial

Envie **qualquer** mensagem (ex.: `oi`) para o número da central.

**Esperado (resposta automática):**
```
Olá! 👋
Seja bem-vindo(a) à BoraCare, a central de atendimento da BoraPará.

Digite o número da opção desejada:

1 - Passageiro
2 - Motorista Parceiro
...
```

## Teste 2 — Trilha Passageiro com coleta

Sequência de mensagens e respostas esperadas:

| Você envia | BoraCare responde |
|---|---|
| `1` | submenu **Passageiro** (1 a 7) |
| `1` | "Informe a *data e horário* da corrida:" |
| `Ontem 20h` | "Qual o *local de origem e destino*?" |
| `Centro → Marco` | "Descreva o *problema* ocorrido:" |
| `Motorista cancelou na hora` | ✅ **Atendimento registrado** + **Protocolo BP-AAAAMMDD-0001** |

Ao final, confira:
- A mensagem traz um protocolo no formato `BP-AAAAMMDD-XXXX`.
- Uma **nova linha** apareceu na planilha do Google Sheets (aba `Atendimentos`).

## Teste 3 — Falar com atendente (handoff direto)

| Você envia | Esperado |
|---|---|
| `0` | volta ao menu inicial |
| `1` | submenu Passageiro |
| `7` | finaliza direto: "Vamos te encaminhar para um atendente" + protocolo |

## Teste 4 — Trilha Motorista

`0` → `2` → escolha `3` (Financeiro e repasses) → responda as 2 perguntas →
protocolo gerado e registrado.

## Teste 5 — Comandos e validações

| Cenário | Esperado |
|---|---|
| Enviar `0` em qualquer ponto | volta ao menu inicial |
| Enviar `9` num submenu | "⚠️ Opção inválida" + reexibe o menu |
| Enviar mensagem após finalizar | recomeça no menu inicial |

## Verificação técnica (opcional)

**Estado no banco:**
```powershell
docker exec -it boracare-postgres psql -U boracare -d boracare `
  -c "SELECT phone, etapa, trilha, categoria, passo, protocolo FROM conversation_state;"
```

**Execuções no n8n:** abra o workflow → aba **Executions** para ver cada disparo,
inspecionar entradas/saídas de cada nó e depurar erros.

**Logs ao vivo:**
```powershell
docker compose logs -f n8n
```

## Problemas comuns

| Sintoma | Causa | Solução |
|---|---|---|
| Não responde nada | workflow inativo / webhook não chega | ativar workflow; conferir webhook verificado e campo `messages` assinado na Meta |
| Erro 401 ao enviar | token expirado | renovar `WHATSAPP_TOKEN` (System User token permanente) |
| Erro no nó Postgres | credencial aponta p/ banco errado | Database deve ser `boracare`, host `postgres` |
| Erro no Google Sheets | cabeçalhos divergentes / sem permissão | linha 1 deve ter as 8 colunas; planilha compartilhada com a Service Account |
| Protocolo não gera | função ausente | `SELECT next_protocol();` no banco `boracare` |
| Mensagem sem quebras de linha | normal no app — o `\n` vira nova linha no WhatsApp | — |

## Checklist de aceite

- [ ] Saudação aparece ao primeiro contato
- [ ] Submenus de Passageiro e Motorista corretos
- [ ] Coleta sequencial funciona (1 pergunta por vez)
- [ ] Protocolo `BP-AAAAMMDD-XXXX` sequencial
- [ ] Linha registrada no Google Sheets
- [ ] `0` reinicia o atendimento
- [ ] Opção inválida reexibe o menu
