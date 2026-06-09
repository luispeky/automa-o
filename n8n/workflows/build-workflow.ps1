# ============================================================
# BoraCare - gera o workflow final do n8n a partir do template
# Insere com escape correto os trechos de código JS (Normalizar
# e Máquina de Estados) no arquivo importável.
#
# Uso:  powershell -ExecutionPolicy Bypass -File build-workflow.ps1
# Saída: boracare-atendimento.json
# ============================================================
$ErrorActionPreference = 'Stop'
$root     = Split-Path -Parent $MyInvocation.MyCommand.Path
$template = Join-Path $root 'boracare-atendimento.template.json'
$output   = Join-Path $root 'boracare-atendimento.json'

# ------------------------------------------------------------
# Código do nó "Normalizar" (extrai telefone + texto do payload)
# Formato: WhatsApp Cloud API oficial (Meta Graph API).
# Payload: entry[].changes[].value.{messages, contacts, metadata}
# ------------------------------------------------------------
$normalizar = @'
const body = $json.body || $json;
// Só processa eventos de conta WhatsApp Business
if (body.object && body.object !== 'whatsapp_business_account') { return []; }
const entry = (body.entry && body.entry[0]) || {};
const change = (entry.changes && entry.changes[0]) || {};
const value = change.value || {};
// Ignora callbacks de status (sent/delivered/read) e payloads sem mensagem
const messages = value.messages || [];
if (!messages.length) { return []; }
const m = messages[0];
// "from" já vem em formato internacional (ex.: 5591999999999). Respondemos a ele.
const phone = m.from || '';
if (!phone) { return []; }
// Extrai o texto conforme o tipo de mensagem suportado
let text = '';
if (m.type === 'text') {
  text = (m.text && m.text.body) || '';
} else if (m.type === 'interactive') {
  const it = m.interactive || {};
  text = (it.button_reply && (it.button_reply.title || it.button_reply.id))
      || (it.list_reply && (it.list_reply.title || it.list_reply.id))
      || '';
} else if (m.type === 'button') {
  text = (m.button && m.button.text) || '';
}
text = (text || '').toString().trim();
if (!text) { return []; }
const contact = (value.contacts && value.contacts[0]) || {};
const pushName = (contact.profile && contact.profile.name) || '';
// ID do número remetente da central (usado na URL de envio); fallback p/ env
const phoneNumberId = (value.metadata && value.metadata.phone_number_id)
  || $env.WHATSAPP_PHONE_NUMBER_ID || '';
return [{ json: { phone, text, pushName, phoneNumberId, event: 'messages' } }];
'@

# ------------------------------------------------------------
# Código do nó "Máquina de Estados" (núcleo do atendimento)
# ------------------------------------------------------------
$maquina = @'
const norm = $('Normalizar').first().json;
const row = $json;
const t = (norm.text || '').trim();
const lower = t.toLowerCase();
const phone = row.phone || norm.phone;
const nome = row.nome || norm.pushName || '';
const phoneNumberId = norm.phoneNumberId;

let etapa = row.etapa || 'MENU_INICIAL';
let trilha = row.trilha || null;
let opcao = row.opcao || null;
let passo = row.passo || 0;
let categoria = row.categoria || null;
let dados = {};
try { dados = row.dados ? JSON.parse(row.dados) : {}; } catch (e) { dados = {}; }
if (!Array.isArray(dados.respostas)) { dados.respostas = []; }

// === Timeout de inatividade: apos N minutos sem mensagem, reinicia o atendimento ===
const TIMEOUT_MIN = 30;
if (row.atualizado_em && etapa !== 'MENU_INICIAL') {
  const _ultMs = new Date(row.atualizado_em).getTime();
  if (!isNaN(_ultMs) && ($now.toMillis() - _ultMs) >= TIMEOUT_MIN * 60000) {
    etapa = 'MENU_INICIAL'; trilha = null; opcao = null; passo = 0; categoria = null; dados = { respostas: [] };
  }
}

const GREETING = 'Olá! 👋\nSeja bem-vindo(a) à *BoraCare*, a central de atendimento da *BoraPará*.\n\nDigite o número da opção desejada:\n\n*1* - Passageiro\n*2* - Motorista Parceiro\n\n_(digite *0* a qualquer momento para voltar ao início)_';
const MENU_PASS = '*BoraCare • Passageiro*\n\nComo podemos te ajudar? Digite o número:\n\n*1* - Problemas com corrida\n*2* - Cobrança ou pagamento\n*3* - Objeto esquecido\n*4* - Cadastro e aplicativo\n*5* - Segurança\n*6* - Sugestão ou elogio\n*7* - Falar com um atendente\n\n_(digite *0* para voltar)_';
const MENU_MOTO = '*BoraCare • Motorista Parceiro*\n\nComo podemos te ajudar? Digite o número:\n\n*1* - Cadastro e documentação\n*2* - Corridas e passageiros\n*3* - Financeiro e repasses\n*4* - Conta bloqueada\n*5* - Aplicativo e suporte técnico\n*6* - Segurança\n*7* - Falar com um atendente\n\n_(digite *0* para voltar)_';

const MAP = {
  PASSAGEIRO: {
    1: { categoria: 'Problemas com corrida', perguntas: ['Informe a *data e horário* da corrida:', 'Qual o *local de origem e destino*?', 'Descreva o *problema* ocorrido:'] },
    2: { categoria: 'Cobrança ou pagamento', perguntas: ['Qual o *valor* envolvido?', 'Qual a *forma de pagamento* (cartão, Pix, dinheiro)?', 'Descreva o *problema* na cobrança:'] },
    3: { categoria: 'Objeto esquecido', perguntas: ['Informe a *data e horário* da corrida:', 'Descreva o *objeto* esquecido:'] },
    4: { categoria: 'Cadastro e aplicativo', perguntas: ['Qual o *tipo de problema* (cadastro, login, app travando...)?', 'Descreva o que está acontecendo:'] },
    5: { categoria: 'Segurança', perguntas: ['Descreva com detalhes o *ocorrido de segurança*:'] },
    6: { categoria: 'Sugestão ou elogio', perguntas: ['Escreva sua *sugestão ou elogio*:'] },
    7: { categoria: 'Falar com um atendente', perguntas: [] }
  },
  MOTORISTA: {
    1: { categoria: 'Cadastro e documentação', perguntas: ['Qual *documento ou etapa* do cadastro?', 'Descreva a situação:'] },
    2: { categoria: 'Corridas e passageiros', perguntas: ['Informe a *data e horário* da corrida:', 'Descreva o ocorrido:'] },
    3: { categoria: 'Financeiro e repasses', perguntas: ['Qual o *período e/ou valor* do repasse?', 'Descreva o problema financeiro:'] },
    4: { categoria: 'Conta bloqueada', perguntas: ['Informe o *e-mail ou telefone* da conta:', 'Quando você notou o bloqueio?'] },
    5: { categoria: 'Aplicativo e suporte técnico', perguntas: ['Qual o *problema técnico*?', 'Descreva o que acontece:'] },
    6: { categoria: 'Segurança', perguntas: ['Descreva o *ocorrido de segurança*:'] },
    7: { categoria: 'Falar com um atendente', perguntas: [] }
  }
};

function mensagemFinal(cat, direto) {
  const intro = direto
    ? 'Tudo certo! Vamos te encaminhar para um atendente. 🙌'
    : '✅ Atendimento registrado com sucesso!';
  return intro
    + '\n\n*Protocolo:* {{PROTOCOLO}}\n*Assunto:* ' + cat
    + '\n\nSuas informações foram encaminhadas para nossa equipe e um *atendente humano* dará continuidade por aqui em breve.'
    + '\n\nGuarde o número do protocolo. 📌\n_(digite *0* para iniciar um novo atendimento)_';
}

let reply = '';
let finalizar = false;
let prioridade = false;

function resetInicio() {
  etapa = 'MENU_INICIAL'; trilha = null; opcao = null; passo = 0; categoria = null; dados = { respostas: [] };
}

if (lower === '0' || lower === 'menu' || lower === 'inicio' || lower === 'início') {
  resetInicio();
  reply = GREETING;
} else if (etapa === 'FINALIZADO') {
  resetInicio();
  reply = GREETING;
} else if (etapa === 'MENU_INICIAL') {
  if (t === '1') { trilha = 'PASSAGEIRO'; etapa = 'MENU_PASSAGEIRO'; reply = MENU_PASS; }
  else if (t === '2') { trilha = 'MOTORISTA'; etapa = 'MENU_MOTORISTA'; reply = MENU_MOTO; }
  else { reply = GREETING; }
} else if (etapa === 'MENU_PASSAGEIRO' || etapa === 'MENU_MOTORISTA') {
  const opt = parseInt(t, 10);
  const cfg = MAP[trilha] ? MAP[trilha][opt] : null;
  if (cfg) {
    opcao = opt;
    categoria = cfg.categoria;
    dados = { respostas: [] };
    prioridade = (cfg.categoria === 'Segurança');
    if (cfg.perguntas.length === 0) {
      finalizar = true; etapa = 'FINALIZADO';
      reply = mensagemFinal(categoria, true);
    } else {
      etapa = 'COLETA'; passo = 0;
      reply = cfg.perguntas[0];
    }
  } else {
    const m = (etapa === 'MENU_PASSAGEIRO') ? MENU_PASS : MENU_MOTO;
    reply = '⚠️ Opção inválida. Tente novamente.\n\n' + m;
  }
} else if (etapa === 'COLETA') {
  const cfg = MAP[trilha][opcao];
  dados.respostas.push({ pergunta: cfg.perguntas[passo], resposta: t });
  passo = passo + 1;
  prioridade = (categoria === 'Segurança');
  if (passo < cfg.perguntas.length) {
    reply = cfg.perguntas[passo];
  } else {
    finalizar = true; etapa = 'FINALIZADO';
    reply = mensagemFinal(categoria, false);
  }
} else {
  resetInicio();
  reply = GREETING;
}

const dadosResumo = dados.respostas
  .map(function (r) { return r.pergunta.replace(/\*/g, '') + ' -> ' + r.resposta; })
  .join(' | ');
const status = prioridade ? 'URGENTE - Aguardando atendente' : 'Aguardando atendente';

return [{
  json: {
    phone: phone,
    phoneNumberId: phoneNumberId,
    nome: nome,
    etapa: etapa,
    trilha: trilha,
    opcao: opcao,
    passo: passo,
    dados: JSON.stringify(dados),
    categoria: categoria,
    protocolo: null,
    reply: reply,
    finalizar: finalizar,
    prioridade: prioridade,
    dadosResumo: dadosResumo,
    status: status
  }
}];
'@

function Esc([string]$s) {
  $s = $s -replace "`r", ""
  $j = $s | ConvertTo-Json
  return $j.Substring(1, $j.Length - 2)
}

$content = Get-Content -Raw -Encoding UTF8 $template
$content = $content.Replace('@@NORMALIZAR@@', (Esc $normalizar))
$content = $content.Replace('@@MAQUINA@@',    (Esc $maquina))

# Valida o JSON antes de gravar
[void]($content | ConvertFrom-Json)

# Grava em UTF-8 SEM BOM (n8n importa melhor)
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($output, $content, $utf8NoBom)
Write-Output "OK -> $output"
