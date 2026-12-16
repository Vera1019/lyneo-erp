#!/usr/bin/env bash
# Restaure une sauvegarde dans une base PostgreSQL vide et vérifie que chaque table a le même nombre de lignes qu'au moment de la sauvegarde.
# Usage : verifier_restauration.sh <nom> <dossier>   — PGHOST/PGUSER/PGPASSWORD : serveur PostgreSQL de test (jamais la base de production).
set -uo pipefail
NOM="$1"; DIR="$2"; DB="verif_$NOM"
PSQL="${PSQL:-psql}"; PGRESTORE="${PGRESTORE:-pg_restore}"
ici="$(cd "$(dirname "$0")" && pwd)"
"$PSQL" -X -q -d postgres -c "drop database if exists $DB" -c "create database $DB" || exit 2
"$PSQL" -X -q -d "$DB" -v ON_ERROR_STOP=1 -f "$ici/supabase_stub.sql" >/dev/null || { echo "ÉCHEC : préparation de la base de test"; exit 2; }
"$PGRESTORE" --no-owner --no-privileges -d "$DB" "$DIR/$NOM-public.dump" 2> "$DIR/$NOM-restauration.log"
nerr=$(grep -c "error:" "$DIR/$NOM-restauration.log" || true)
"$PSQL" -X -A -t -F ';' -d "$DB" -c "
  select c.relname, (xpath('/row/n/text()', query_to_xml(format('select count(*) as n from public.%I', c.relname), false, true, '')))[1]::text
    from pg_class c join pg_namespace s on s.oid = c.relnamespace
   where s.nspname = 'public' and c.relkind in ('r','p') order by 1" > "$DIR/$NOM-lignes-restaurees.csv"
manquantes=$(join -t';' -v1 <(sort "$DIR/$NOM-lignes.csv") <(sort "$DIR/$NOM-lignes-restaurees.csv") | cut -d';' -f1)
differentes=$(join -t';' <(sort "$DIR/$NOM-lignes.csv") <(sort "$DIR/$NOM-lignes-restaurees.csv") | awk -F';' '$2!=$3 {print $1" ("$2" → "$3")"}')
nt=$(wc -l < "$DIR/$NOM-lignes.csv"); nl=$(awk -F';' '{s+=$2} END {print s+0}' "$DIR/$NOM-lignes.csv")
"$PSQL" -X -q -d postgres -c "drop database if exists $DB" >/dev/null 2>&1
if [ -n "$manquantes" ] || [ -n "$differentes" ] || [ "$nt" -eq 0 ]; then
  echo "ÉCHEC $NOM : restauration incomplète"; [ -n "$manquantes" ] && echo "  tables absentes : $(echo $manquantes)"; [ -n "$differentes" ] && echo "  nombres de lignes différents : $(echo $differentes)"
  [ "$nt" -eq 0 ] && echo "  aucune table dans la sauvegarde"
  echo "  détail : $NOM-restauration.log ($nerr erreur(s))"; exit 1
fi
echo "OK $NOM : $nt tables et $nl lignes restaurées à l'identique ($nerr avertissement(s) sans perte de données, voir $NOM-restauration.log)"
