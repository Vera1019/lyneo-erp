// Copie de tous les fichiers d'un bucket Supabase Storage (PDF, photos…) dans un dossier, avec un inventaire.
// Usage : node fichiers.mjs <dossier de sortie>   — SUPABASE_URL, SUPABASE_SERVICE_KEY (secrets GitHub), BUCKET (défaut : Documents)
import fs from 'node:fs'; import path from 'node:path';
const URL_ = (process.env.SUPABASE_URL || '').replace(/\/+$/, ''), KEY = process.env.SUPABASE_SERVICE_KEY || '', BUCKET = process.env.BUCKET || 'Documents';
const OUT = process.argv[2];
if(!URL_ || !KEY || !OUT){ console.error('ÉCHEC : SUPABASE_URL, SUPABASE_SERVICE_KEY et le dossier de sortie sont obligatoires.'); process.exit(2); }
const H = {apikey: KEY, Authorization: 'Bearer ' + KEY};   // clé « service_role » (onglet Legacy API keys) ou nouvelle clé secrète
const pause = ms => new Promise(r => setTimeout(r, ms));
async function essai(f, quoi){ let err; for(let i = 1; i <= 4; i++){ try{ return await f(); }catch(e){ err = e; await pause(1000 * i * i); } } throw new Error(quoi + ' : ' + (err && err.message || err)); }
async function lister(prefixe){
  const tout = [];
  for(let offset = 0; ; offset += 1000){
    const page = await essai(async () => {
      const r = await fetch(`${URL_}/storage/v1/object/list/${encodeURIComponent(BUCKET)}`, {method: 'POST', headers: {...H, 'Content-Type': 'application/json'},
        body: JSON.stringify({prefix: prefixe, limit: 1000, offset, sortBy: {column: 'name', order: 'asc'}})});
      if(!r.ok) throw new Error('HTTP ' + r.status + ' ' + (await r.text()).slice(0, 200)); return r.json(); }, 'liste « ' + (prefixe || '/') + ' »');
    tout.push(...page); if(page.length < 1000) break;
  }
  const fichiers = [];
  for(const e of tout){
    const p = prefixe ? prefixe + '/' + e.name : e.name;
    if(e.id === null || e.id === undefined) fichiers.push(...await lister(p));       // dossier
    else if(e.name !== '.emptyFolderPlaceholder') fichiers.push({chemin: p, taille: e.metadata && Number(e.metadata.size) || null});
  }
  return fichiers;
}
const sur = p => { const c = path.normalize(p).replace(/^(\.\.[/\\])+/, ''); if(path.isAbsolute(c) || c.split(/[/\\]/).includes('..')) throw new Error('chemin refusé : ' + p); return c; };
let fichiers;
try{ fichiers = await lister(''); }catch(e){ console.log('ÉCHEC fichiers : impossible de lister le bucket « ' + BUCKET + ' » (' + e.message + '). Vérifiez SUPABASE_URL et la clé service_role.'); process.exit(1); }
let fait = 0, octets = 0; const echecs = [];
const file = fichiers.slice();
await Promise.all([1,2,3,4].map(async () => {
  for(let f; (f = file.shift()); ){
    try{
      const dest = path.join(OUT, 'fichiers', sur(f.chemin));
      const buf = await essai(async () => { const r = await fetch(`${URL_}/storage/v1/object/${encodeURIComponent(BUCKET)}/${f.chemin.split('/').map(encodeURIComponent).join('/')}`, {headers: H});
        if(!r.ok) throw new Error('HTTP ' + r.status); return Buffer.from(await r.arrayBuffer()); }, f.chemin);
      if(f.taille != null && buf.length !== f.taille) throw new Error(`taille ${buf.length} au lieu de ${f.taille}`);
      fs.mkdirSync(path.dirname(dest), {recursive: true}); fs.writeFileSync(dest, buf); fait++; octets += buf.length;
    }catch(e){ echecs.push(f.chemin + ' — ' + e.message); }
  }
}));
fs.mkdirSync(OUT, {recursive: true});
fs.writeFileSync(path.join(OUT, 'fichiers-inventaire.csv'), fichiers.map(f => `${f.chemin.replace(/;/g, ',')};${f.taille ?? ''}`).join('\n') + '\n');
const mo = (octets / 1048576).toFixed(1).replace('.', ',');
if(echecs.length){ console.log(`ÉCHEC fichiers : ${fait}/${fichiers.length} copiés (${mo} Mo) ; non copiés :\n  ` + echecs.slice(0, 20).join('\n  ')); process.exit(1); }
console.log(`OK fichiers : ${fait} fichier(s) du bucket « ${BUCKET} » copiés et vérifiés (${mo} Mo)`);
