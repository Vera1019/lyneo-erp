#!/usr/bin/env bash
# Affiche l'identifiant du projet Supabase contenu dans une adresse de base (pooler : utilisateur postgres.<ref> ; directe : db.<ref>.supabase.co).
u="$1"
r=$(printf '%s' "$u" | sed -nE 's#^[a-z]+://postgres\.([a-z0-9]{20})[:@].*#\1#p')
[ -z "$r" ] && r=$(printf '%s' "$u" | sed -nE 's#.*@db\.([a-z0-9]{20})\.supabase\.co.*#\1#p')
printf '%s' "$r"
