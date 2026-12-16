#!/usr/bin/env bash
# Sauvegarde d'une base Supabase (schéma public + comptes de connexion), avec le nombre de lignes de chaque table.
# Usage : dump_base.sh <nom> <dossier de sortie>   — l'adresse de la base est dans la variable DB_URL (secret GitHub).
set -euo pipefail
NOM="$1"; OUT="$2"; mkdir -p "$OUT"
: "${DB_URL:?DB_URL manquant (secret GitHub)}"
PGDUMP="${PGDUMP:-pg_dump}"; PSQL="${PSQL:-psql}"
# tables dont on ne garde que la structure : le tarif fournisseur (1 million de lignes) se recharge depuis le fichier du fournisseur
SANS_DONNEES="${SANS_DONNEES-catalogue_fournisseur_lignes}"
EXCL=(); LISTE="''"; for t in $SANS_DONNEES; do EXCL+=("--exclude-table-data=public.$t"); LISTE="$LISTE,'$t'"; done
# 1. données + structure du schéma public (tables, fonctions, règles de sécurité, déclencheurs)
"$PGDUMP" "$DB_URL" --format=custom --compress=9 --no-owner --no-privileges --schema=public "${EXCL[@]}" --file="$OUT/$NOM-public.dump"
# 2. comptes de connexion (auth.users / identities) : données seulement, pour une restauration complète dans Supabase
"$PGDUMP" "$DB_URL" --format=custom --compress=9 --data-only --no-owner --no-privileges \
  --table=auth.users --table=auth.identities --file="$OUT/$NOM-auth.dump" 2>"$OUT/$NOM-auth.err" || echo "  (comptes de connexion non sauvegardés : $(head -c 200 "$OUT/$NOM-auth.err"))"
# 3. nombre de lignes par table au moment de la sauvegarde (sert à vérifier la restauration)
"$PSQL" "$DB_URL" -X -A -t -F ';' -v ON_ERROR_STOP=1 -c "
  select c.relname, case when c.relname in ($LISTE) then '0' else (xpath('/row/n/text()', query_to_xml(format('select count(*) as n from public.%I', c.relname), false, true, '')))[1]::text end
    from pg_class c join pg_namespace s on s.oid = c.relnamespace
   where s.nspname = 'public' and c.relkind in ('r','p') order by 1" > "$OUT/$NOM-lignes.csv"
[ -n "$SANS_DONNEES" ] && echo "  structure seulement (données rechargeables) : $SANS_DONNEES"
echo "$NOM : $(wc -l < "$OUT/$NOM-lignes.csv") tables, $(awk -F';' '{s+=$2} END {print s+0}' "$OUT/$NOM-lignes.csv") lignes, $(du -h "$OUT/$NOM-public.dump" | cut -f1)"
