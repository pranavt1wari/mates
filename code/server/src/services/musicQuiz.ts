import { randomInt } from 'node:crypto';
import type { Db } from '../db/index.js';
import { ApiError } from '../lib/errors.js';

export interface Track { trackId:number; artistId:number; trackName:string; collectionName:string; }
export interface Question { prompt:string; options:string[]; correct:number; explanation:string; kind:string; }
const norm=(s:string)=>s.normalize('NFKC').toLocaleLowerCase().replace(/[^\p{L}\p{N}]/gu,'');
function shuffle<T>(items:T[]):T[] { const a=[...items]; for(let i=a.length-1;i>0;i--){const j=randomInt(i+1);[a[i],a[j]]=[a[j]!,a[i]!];}return a; }
function question(prompt:string,answer:string,distractors:string[],explanation:string,kind:string):Question|null {
 const wrong=[...new Map(distractors.map(v=>[norm(v),v])).values()].filter(v=>norm(v)!==norm(answer));
 if(wrong.length<3)return null;
 const options=shuffle([answer,...shuffle(wrong).slice(0,3)]);
 return {prompt,options,correct:options.indexOf(answer),explanation,kind};
}
export function buildMusicQuestions(tracks:Track[]):Question[] {
 const title=(s:string)=>s.replace(/\s*[([][^)\]]*[)\]]/g,'').trim();
 const unique=[...new Map(tracks.map(t=>[norm(title(t.trackName)),{...t,trackName:title(t.trackName)}])).values()];
 const albums=[...new Set(tracks.map(t=>t.collectionName))];
 const words=unique.flatMap(t=>t.trackName.split(/\s+/)).filter(w=>/^[\p{L}]{3,}$/u.test(w));
 const titles:Question[]=[], records:Question[]=[];
 for(const t of shuffle(unique)) {
  const parts=t.trackName.split(/\s+/);
  const candidates=parts.map((word,i)=>({word,i})).filter(p=>/^[\p{L}]{3,}$/u.test(p.word));
  if(parts.length>1&&candidates.length){
   const {word,i}=shuffle(candidates)[0]!; const mask=[...parts];mask[i]='_____';
   // Exclude any word that also completes a real title in this catalog.
   const wrong=words.filter(w=>!unique.some(other=>norm(other.trackName)===norm(parts.map((p,j)=>j===i?w:p).join(' '))));
   const q=question(`Complete the song title: “${mask.join(' ')}”`,word,wrong,`“${t.trackName}” · ${t.collectionName}`,'NAME THAT TRACK');if(q)titles.push(q);
  }
  const validAlbums=new Set(tracks.filter(other=>norm(title(other.trackName))===norm(t.trackName)).map(other=>norm(other.collectionName)));
  const q=question(`Which release features “${t.trackName}”?`,t.collectionName,albums.filter(a=>!validAlbums.has(norm(a))),`“${t.trackName}” appears on ${t.collectionName}.`,'KNOW THE RECORD');if(q)records.push(q);
 }
 const chosen:Question[]=[];
 const mixed=shuffle(records);
 for(let i=0;chosen.length<5&&(i<titles.length||i<mixed.length);i++){if(titles[i])chosen.push(titles[i]!);if(chosen.length<5&&mixed[i])chosen.push(mixed[i]!);}
 return chosen;
}
async function catalog(path:string,signal:AbortSignal):Promise<Record<string,any>[]> {
 const res=await fetch(`https://itunes.apple.com/${path}`,{signal});
 if(!res.ok)throw new Error('catalog unavailable');
 return ((await res.json()) as {results:Record<string,any>[]}).results;
}
const cache=new Map<string,{until:number;id:string;name:string;tracks:Track[]}>();
export async function artistCatalog(key:string,name:string) {
 const cached=cache.get(key);if(cached&&cached.until>Date.now())return cached;
 try {
  const signal=AbortSignal.timeout(10000);
  let id=key.match(/^itunes:artist:(\d+)$/)?.[1];
  if(!id){
   const artists=await catalog(`search?entity=musicArtist&limit=25&term=${encodeURIComponent(name)}`,signal);
   const matches=artists.filter(a=>norm(a.artistName??'')===norm(name));
   if(matches.length>1){
    const songs=await catalog(`search?entity=song&limit=100&term=${encodeURIComponent(name)}`,signal);
    const ranked=matches.map(a=>({artist:a,count:songs.filter(t=>t.artistId===a.artistId).length})).sort((a,b)=>b.count-a.count);
    if(ranked[0]!.count>=3&&ranked[0]!.count>ranked[1]!.count)matches.splice(0,matches.length,ranked[0]!.artist);
   }
   if(matches.length!==1)throw ApiError.badRequest('artist_unavailable','We could not identify this artist confidently. Try another artist.');
   id=String(matches[0]!.artistId);
  }
  const rows=await catalog(`lookup?id=${id}&entity=song&limit=200`,signal);
  const artist=rows.find(r=>r.wrapperType==='artist'&&String(r.artistId)===id);
  if(!artist)throw new Error('artist unavailable');
  const tracks=rows.filter(r=>r.kind==='song'&&String(r.artistId)===id&&r.trackName&&r.collectionName) as Track[];
  const result={id,name:String(artist.artistName),tracks,until:Date.now()+3600000};
  if(cache.size>=100)cache.delete(cache.keys().next().value!);cache.set(key,result);return result;
 }catch(e){if(e instanceof ApiError)throw e;throw new ApiError(503,'catalog_unavailable','The music catalog is taking a break. Please try again shortly.');}
}
export async function musicPower(db:Db,userId:string) {
 const {rows}=await db.query<{artist:string;score:number}>(`SELECT artist_name AS artist,MAX(score)::int AS score FROM music_quiz_runs WHERE user_id=$1 AND score IS NOT NULL GROUP BY artist_id,artist_name ORDER BY score DESC,artist_name LIMIT 100`,[userId]);
 return {score:rows.length?Math.round(rows.reduce((s,r)=>s+r.score,0)/rows.length):null,artists:rows.length,best:rows.slice(0,3)};
}
