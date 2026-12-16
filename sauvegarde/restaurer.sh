#!/usr/bin/env bash
# Restaure une sauvegarde (bases) dans une base Supabase DE TEST vide, puis vérifie le nombre de lignes de chaque table.
# Usage : restaurer.sh <erp|pointages> <dossier déchiffré>   — CIBLE_DB_URL : la base de test ; PROD_URLS : adresses de production (séparées par des espaces), jamais visées.
set -uo pipefail
NOM="$1"; DIR="$2"; ici="$(cd "$(dirname "$0")" && pwd)"
: "${CIBLE_DB_URL:?CIBLE_DB_URL manquant (secret RESTAURATION_DB_URL)}"
PSQL="${PSQL:-psql}"; PGRESTORE="${PGRESTORE:-pg_restore}"
cible=$(bash "$ici/ref_projet.sh" "$CIBLE_DB_URL")
for p in ${PROD_URLS:-}; do
  r=$(bash "$ici/ref_projet.sh" "$p")
  if [ "$p" = "$CIBLE_DB_URL" ] || { [ -n "$r" ] && [ "$r" = "$cible" ]; }; then echo "REFUSÉ : la base cible est une base de PRODUCTION. Rien n'a été modifié."; exit 3; fi
done
[ -f "$DIR/$NOM-public.dump" ] || { echo "ÉCHEC : $NOM-public.dump introuvable dans la sauvegarde"; exit 2; }
n=$("$PSQL" "$CIBLE_DB_URL" -X -A -t -c "select count(*) from pg_class c join pg_namespace s on s.oid=c.relnamespace where s.nspname='public' and c.relkind in ('r','p')") || { echo "ÉCHEC : connexion à la base de test impossible"; exit 2; }
if [ "$n" != "0" ]; then echo "REFUSÉ : la base de test contient déjà $n table(s) dans « public ». Utilisez un projet Supabase neuf (ou videz-le). Rien n'a été modifié."; exit 3; fi
"$PGRESTORE" --no-owner --no-privileges -d "$CIBLE_DB_URL" "$DIR/$NOM-public.dump" 2> "$DIR/$NOM-restauration-cible.log"
nerr=$(grep -c "error:" "$DIR/$NOM-restauration-cible.log" || true)
if [ -s "$DIR/$NOM-auth.dump" ]; then "$PGRESTORE" --no-owner --no-privileges --data-only -d "$CIBLE_DB_URL" "$DIR/$NOM-auth.dump" 2>> "$DIR/$NOM-restauration-cible.log" && echo "  comptes de connexion restaurés" || echo "  comptes de connexion : non restaurés (voir le journal) — recréez-les dans Authentication si besoin"; fi
"$PSQL" "$CIBLE_DB_URL" -X -A -t -F ';' -c "
  select c.relname, (xpath('/row/n/text()', query_to_xml(format('select count(*) as n from public.%I', c.relname), false, true, '')))[1]::text
    from pg_class c join pg_namespace s on s.oid = c.relnamespace where s.nspname = 'public' and c.relkind in ('r','p') order by 1" > "$DIR/$NOM-lignes-cible.csv"
ko=$(join -t';' -a1 -e '?' -o '0,1.2,2.2' <(sort "$DIR/$NOM-lignes.csv") <(sort "$DIR/$NOM-lignes-cible.csv") | awk -F';' '$2!=$3 {print $1" ("$2" → "$3")"}')
if [ -n "$ko" ]; then echo "ÉCHEC $NOM : différences après restauration : $(echo $ko)"; echo "  journal : $NOM-restauration-cible.log ($nerr erreur(s))"; exit 1; fi
echo "OK $NOM : $(wc -l < "$DIR/$NOM-lignes.csv") tables restaurées dans le projet de test ($nerr avertissement(s), voir $NOM-restauration-cible.log). Pensez à exécuter les scripts de sécurité avant de l'utiliser."
