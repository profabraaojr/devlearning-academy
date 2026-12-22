#!/usr/bin/env bash
# Executa a migração e a suíte de testes de comportamento em um PostgreSQL local.
# Uso: sudo -u postgres bash supabase/testes/executar.sh
# Requer PostgreSQL com papéis anon/authenticated (criados pelo script do stub).
# O stub simula o Supabase (schema auth e auth.uid()). Não use em projeto real.
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
BANCO="devlearning_teste"
psql -q -c "drop database if exists $BANCO;" -c "create database $BANCO;" postgres
psql -q -d "$BANCO" -v ON_ERROR_STOP=1 -f "$DIR/00_stub_supabase.sql"
psql -q -d "$BANCO" -v ON_ERROR_STOP=1 -f "$DIR/../migrations/0001_schema_inicial.sql"
psql -q -d "$BANCO" -v ON_ERROR_STOP=1 -f "$DIR/../migrations/0002_entrega_competencias.sql"
psql -q -d "$BANCO" -v ON_ERROR_STOP=1 -f "$DIR/../migrations/0003_preferencia_tema.sql"
psql -q -d "$BANCO" -v ON_ERROR_STOP=1 -f "$DIR/03_grants.sql"
psql -q -d "$BANCO" -v ON_ERROR_STOP=1 -f "$DIR/01_helpers.sql"
{
  psql -d "$BANCO" -v ON_ERROR_STOP=1 -f "$DIR/02_dados_e_testes.sql"
  psql -d "$BANCO" -v ON_ERROR_STOP=1 -f "$DIR/04_entregas.sql"
  psql -d "$BANCO" -v ON_ERROR_STOP=1 -f "$DIR/05_preferencia_tema.sql"
} 2>&1 | grep NOTICE | sed 's/^.*NOTICE:  //' | tee /tmp/resultado_testes.txt
echo "--- resumo ---"
echo "PASS:  $(grep -c '^PASS' /tmp/resultado_testes.txt)"
echo "FALHA: $(grep -c '^FALHA' /tmp/resultado_testes.txt)"
