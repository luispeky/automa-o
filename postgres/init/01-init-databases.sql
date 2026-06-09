-- ============================================================
-- Ominitech - Inicialização do PostgreSQL
-- Executado automaticamente na PRIMEIRA subida do container.
-- Cria os 2 bancos (n8n, ominitech) e a estrutura
-- de estado/protocolos do Ominitech.
-- ============================================================

-- ---- Bancos de dados ----
CREATE DATABASE n8n;
CREATE DATABASE ominitech;

-- ============================================================
-- Estrutura do banco Ominitech
-- ============================================================
\connect ominitech

-- Estado da conversa (máquina de estados por telefone)
CREATE TABLE IF NOT EXISTS conversation_state (
  phone         TEXT PRIMARY KEY,
  etapa         TEXT NOT NULL DEFAULT 'MENU_INICIAL',
  trilha        TEXT,                       -- PASSAGEIRO | MOTORISTA
  categoria     TEXT,                       -- assunto escolhido
  opcao         INTEGER,                    -- número da opção do submenu
  passo         INTEGER NOT NULL DEFAULT 0, -- pergunta atual na coleta
  dados         TEXT NOT NULL DEFAULT '{}', -- JSON com respostas coletadas
  protocolo     TEXT,
  nome          TEXT,
  atualizado_em TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Contador sequencial de protocolos por dia
CREATE TABLE IF NOT EXISTS protocol_counter (
  dia DATE PRIMARY KEY,
  seq INTEGER NOT NULL DEFAULT 0
);

-- Registro de atendimentos (backup local, além do Google Sheets)
CREATE TABLE IF NOT EXISTS atendimentos (
  id         BIGSERIAL PRIMARY KEY,
  protocolo  TEXT UNIQUE NOT NULL,
  telefone   TEXT NOT NULL,
  nome       TEXT,
  trilha     TEXT,
  categoria  TEXT,
  dados      TEXT,
  status     TEXT,
  criado_em  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ============================================================
-- Função que gera o protocolo no formato OM-AAAAMMDD-XXXX
-- (XXXX = sequencial diário, reinicia a cada dia, fuso de Belém)
-- ============================================================
CREATE OR REPLACE FUNCTION next_protocol() RETURNS TEXT AS $$
DECLARE
  v_dia DATE := (now() AT TIME ZONE 'America/Belem')::date;
  v_seq INTEGER;
BEGIN
  INSERT INTO protocol_counter (dia, seq)
  VALUES (v_dia, 1)
  ON CONFLICT (dia) DO UPDATE SET seq = protocol_counter.seq + 1
  RETURNING seq INTO v_seq;

  RETURN 'OM-' || to_char(v_dia, 'YYYYMMDD') || '-' || lpad(v_seq::text, 4, '0');
END;
$$ LANGUAGE plpgsql;
