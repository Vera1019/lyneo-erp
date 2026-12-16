# Sauvegardes LYNEO

## Ce qui est fait automatiquement (GitHub → Actions → « Sauvegarde »)
- **Chaque nuit (03:23)** : bases **ERP** et **Pointages** (toutes les tables du schéma public, avec règles de sécurité, fonctions, déclencheurs, + comptes de connexion).
  Exception : le **tarif fournisseur** (`catalogue_fournisseur_lignes`, ~1 million de lignes) n'est sauvegardé qu'en structure : il se recharge depuis le fichier Datanorm / Excel du fournisseur. Votre catalogue, vos prix et vos chiffrages sont, eux, sauvegardés.
- **Chaque dimanche** : tous les **fichiers** du bucket « Documents » (PDF archivés, photos, pièces jointes), vérifiés un par un (taille).
- **Chaque sauvegarde est restaurée** dans une base vide et vérifiée : même nombre de lignes dans chaque table. Sinon, la sauvegarde échoue et **GitHub envoie un e-mail**.
- **Chiffrées en AES-256** avec la phrase `SAUVEGARDE_PHRASE` : sans elle, personne ne peut les lire (même si le dépôt est public).
- Conservation : **bases 35 jours**, **fichiers 14 jours** (onglet Actions → une exécution → « Artifacts »).
- En plus : les copies quotidiennes de Supabase Pro (7 jours) et la sauvegarde JSON de l'ERP (Contrôle & clôture).

## Secrets à créer (Settings → Secrets and variables → Actions → New repository secret)
| Nom | Valeur |
|---|---|
| `ERP_DB_URL` | Supabase ERP → **Connect** → « Session pooler » → URI, avec le mot de passe de la base à la place de `[YOUR-PASSWORD]` |
| `POINTAGES_DB_URL` | idem pour le projet Pointages |
| `ERP_SUPABASE_URL` | `https://uhqbdbxfpiinihfilcpe.supabase.co` |
| `ERP_SERVICE_KEY` | Supabase ERP → Project Settings → API Keys → **Legacy API keys** → `service_role` |
| `SAUVEGARDE_PHRASE` | une phrase longue (20 caractères minimum), **gardée aussi dans OneDrive « Backups ERP »** : perdue = sauvegardes illisibles |
| `RESTAURATION_DB_URL` | (facultatif) l'adresse « Session pooler » d'un projet Supabase **de test** |

## Lire une sauvegarde sur un PC (Windows)
1. GitHub → Actions → « Sauvegarde » → l'exécution du jour → Artifacts → télécharger `lyneo-bases-AAAA-MM-JJ` (zip).
2. Installer **Gpg4win** (Kleopatra) → ouvrir le fichier `.gpg` → saisir la phrase → on obtient un `.tar.gz`.
3. Ouvrir le `.tar.gz` avec **7-Zip** : `erp-public.dump`, `pointages-public.dump`, `resultat.txt`…

## Restaurer
- **Tester / copie de travail** : créer un projet Supabase vide (test), mettre son adresse dans `RESTAURATION_DB_URL`, puis
  Actions → « Restauration (test) » → Run workflow → base, date (vide = la plus récente), taper `RESTAURER`.
  La restauration vers une base de production est **refusée automatiquement** ; une base de test non vide aussi.
- **Catastrophe (base de production perdue)** : d'abord Supabase → Database → Backups → « Restore » (copie de Supabase, 7 jours).
  Si elle n'est pas disponible : nouveau projet → restauration ci-dessus → mettre la nouvelle adresse dans l'ERP. Les fichiers sont dans `lyneo-fichiers-…`.

## Site de l'ERP
Le fichier `.vercelignore` empêche Vercel de publier les dossiers `.github` et `sauvegarde` sur le site : seul l'ERP est publié.
