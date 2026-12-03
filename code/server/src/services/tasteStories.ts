import type { Db } from '../db/index.js';
import { ApiError } from '../lib/errors.js';
import { newId } from '../lib/ids.js';
import { assertMatch } from './access.js';
import { getTasteProfile, type TasteItem } from './taste.js';

const domains = ['music','movie','book'] as const;
export const vibes = ['auto','married','open','situationship','heartbreak','discovery'] as const;
const vibeCopy: Record<string,{title:string;line:string}> = {
 married:{title:'Married to the repeat button',line:'You said “one more time”. That was twelve eras ago.'},
 open:{title:'In an open relationship with genres',line:'Commitment? Yes. To having range.'},
 situationship:{title:'In a situationship with your favourites',line:'You keep coming back. Nobody is defining the relationship.'},
 heartbreak:{title:'Emotionally unavailable. Culturally booked.',line:'The soundtrack has feelings. You plead the fifth.'},
 discovery:{title:'Single. Ready to find a new obsession.',line:'Your next personality is one recommendation away.'},
};
type Item = TasteItem & {domain: typeof domains[number]};
const parse = <T>(value: unknown):T => (typeof value === 'string' ? JSON.parse(value) : value) as T;
export async function storySettings(db: Db,userId:string) {
 const {rows}=await db.query<{vibe:string}>('SELECT vibe FROM taste_story_settings WHERE user_id=$1',[userId]);
 return {vibe:rows[0]?.vibe ?? 'auto'};
}
export async function tasteStory(db: Db,userId:string) {
 const profile=await getTasteProfile(db,userId);
 const items:Item[]=domains.flatMap(domain=>profile.domains[domain].items.map(i=>({...i,domain})));
 const settings=await storySettings(db,userId);
 const counts=Object.fromEntries(domains.map(d=>[d,profile.domains[d].items.length]));
 const genres=new Map<string,number>();
 const creators=new Map<string,{label:string;count:number}>();
 for(const item of items){
  for(const genre of new Set(item.meta?.genres?.map(g=>g.toLowerCase().trim()).filter(Boolean) ?? [])) genres.set(genre,(genres.get(genre)??0)+1);
  const creator=item.meta?.creator?.trim();
  if(creator){const key=creator.toLowerCase();creators.set(key,{label:creator,count:(creators.get(key)?.count??0)+1});}
 }
 const dominant=domains.reduce((a,b)=>(counts[a]??0)>=(counts[b]??0)?a:b);
 const spread=domains.filter(d=>(counts[d]??0)>0).length;
 const sortedGenres=[...genres].sort((a,b)=>b[1]-a[1]||a[0].localeCompare(b[0]));
 const topCreators=[...creators.values()].sort((a,b)=>b.count-a.count||a.label.localeCompare(b.label)).slice(0,3);
 const music=profile.domains.music.items;
 const musicGenres=new Set(music.flatMap(i=>i.meta?.genres?.map(g=>g.toLowerCase())??[]));
 const musicCreators=new Map<string,number>();
 for(const item of music){const key=item.meta?.creator?.toLowerCase();if(key)musicCreators.set(key,(musicCreators.get(key)??0)+1);}
 const auto=music.length<3?'discovery':musicGenres.size>=5?'open':[...musicCreators.values()].some(n=>n>=3)?'married':'situationship';
 const vibe=settings.vibe==='auto'?auto:settings.vibe;
 const personality=items.length===0?'The blank-canvas era':spread===3?'The multiverse main character':dominant==='music'?'The soundtrack main character':dominant==='movie'?'The director’s-cut romantic':'The one-more-chapter menace';
 const roast=items.length===0?'No lore yet. Add favourites and give us something to work with.':spread===3?'A song for the mood, a film for the aesthetic, a book to explain why. Subtle.':dominant==='music'?'You don’t have a mood. You have a soundtrack with supporting emotions.':dominant==='movie'?'You call it a normal evening. Your brain calls it Act Two.':'“Just one chapter” is your most consistent fictional statement.';
 const ordered=[...items].sort((a,b)=>(b.addedAt??'').localeCompare(a.addedAt??'')||a.key.localeCompare(b.key));
 const latest=(await db.query<{id:string;created_at:Date;snapshot:unknown}>('SELECT id,created_at,snapshot FROM taste_capsules WHERE user_id=$1 ORDER BY created_at DESC,id DESC LIMIT 1',[userId])).rows[0];
 const previous=latest?parse<{items:Item[]}>(latest.snapshot):null;
 const currentIds=new Set(items.map(i=>`${i.domain}:${i.key}`));
 const oldIds=new Set((previous?.items??[]).map(i=>`${i.domain}:${i.key}`));
 return {basis:'Your saved MATES favourites. Not listening history or streaming minutes.',personality,roast,
  vibe:{id:vibe,...vibeCopy[vibe]},settings,total:items.length,counts,genreCount:genres.size,topGenres:sortedGenres.slice(0,4).map(([label,count])=>({label,count})),topCreators,
  recent:ordered.slice(0,5),items,
  replay:latest?{since:latest.created_at,added:items.filter(i=>!oldIds.has(`${i.domain}:${i.key}`)),removed:(previous?.items??[]).filter(i=>!currentIds.has(`${i.domain}:${i.key}`))}:null};
}
export async function saveCapsule(db:Db,userId:string){
 return db.transaction(async tx=>{
  await tx.query('SELECT id FROM users WHERE id=$1 FOR UPDATE',[userId]);
  const story=await tasteStory(tx,userId);
  if(!story.total)throw ApiError.badRequest('empty_taste','Add a favourite before saving your era.');
  const id=newId();
  await tx.query('INSERT INTO taste_capsules(id,user_id,snapshot) VALUES($1,$2,$3::jsonb)',[id,userId,JSON.stringify(story)]);
  await tx.query('DELETE FROM taste_capsules WHERE user_id=$1 AND id NOT IN (SELECT id FROM taste_capsules WHERE user_id=$1 ORDER BY created_at DESC,id DESC LIMIT 12)',[userId]);
  return {id};
 });
}
export const questions=[
 {prompt:'The aux cable is yours. Your opening move?',options:['The comfort anthem','The deep cut nobody knows','A wildcard. Trust the process.']},
 {prompt:'A perfect night needs…',options:['A familiar favourite','Something neither of us knows','A terrible pick we can roast together']},
 {prompt:'Someone hates your favourite. You…',options:['Deliver a passionate defence','Ask them for a better recommendation','Agree to disagree. Press play anyway.']},
 {prompt:'Your cultural red flag?',options:['Replaying the same thing forever','Saying “the book was better”','Falling for the villain’s soundtrack']},
 {prompt:'Choose your shared side quest.',options:['Swap a comfort favourite','Try each other’s weirdest pick','Find something we both hate-love']},
 {prompt:'The ending was controversial. You…',options:['Need a two-hour discussion','Rewrite it together','Let the chaos be the point']},
];
function roundQuestions(round:number){return [0,1,2].map(i=>questions[((round-1)*3+i)%questions.length]!);}
async function matchPeople(db:Db,matchId:string,userId:string){
 await assertMatch(db,matchId,userId);
 const row=(await db.query<{user_a_id:string;user_b_id:string}>('SELECT user_a_id,user_b_id FROM matches WHERE id=$1',[matchId])).rows[0]!;
 return {other:row.user_a_id===userId?row.user_b_id:row.user_a_id};
}
async function visibleItems(db:Db,userId:string){
 const privacy=(await db.query<Record<string,string>>('SELECT music_visibility,movie_visibility,book_visibility FROM privacy_settings WHERE user_id=$1',[userId])).rows[0];
 const profile=await getTasteProfile(db,userId);
 return domains.filter(d=>(privacy?.[`${d}_visibility`]??'full')==='full').flatMap(domain=>profile.domains[domain].items.map(i=>({...i,domain})));
}
export async function plotTwist(db:Db,matchId:string,userId:string){
 const {other}=await matchPeople(db,matchId,userId);
 const round=(await db.query<{id:string;round_number:number}>('SELECT id,round_number FROM plot_twist_rounds WHERE match_id=$1 ORDER BY round_number DESC LIMIT 1',[matchId])).rows[0];
 const qs=roundQuestions(round?.round_number??1);
 if(!round)return {round:null,questions:qs,mine:null,partnerReady:false,reveal:null};
 const answers=(await db.query<{user_id:string;answers:unknown}>('SELECT user_id,answers FROM plot_twist_answers WHERE round_id=$1',[round.id])).rows;
 const mine=answers.find(a=>a.user_id===userId),theirs=answers.find(a=>a.user_id===other);
 let reveal=null;
 if(mine&&theirs){
  const a=parse<number[]>(mine.answers),b=parse<number[]>(theirs.answers);
  const same=a.filter((answer,i)=>answer===b[i]).length;
  const [ownItems,otherItems]=await Promise.all([visibleItems(db,userId),visibleItems(db,other)]);
  const common=ownItems.filter(i=>otherItems.some(j=>j.domain===i.domain&&j.key===i.key));
  const ownWild=ownItems.find(i=>!common.some(c=>c.domain===i.domain&&c.key===i.key));
  const otherWild=otherItems.find(i=>!common.some(c=>c.domain===i.domain&&c.key===i.key));
  reveal={same,total:3,title:same===3?'Same brain. Different tabs.':same===0?'Opposite tastes. Excellent plot.':'Enough in common. Enough to argue about.',
   answers:qs.map((q,i)=>({prompt:q.prompt,mine:q.options[a[i]!],theirs:q.options[b[i]!],same:a[i]===b[i]})),
   shared:common.slice(0,3).map(i=>({label:i.label,domain:i.domain})),
   wildcards:[...(ownWild?[{from:'you',label:ownWild.label,domain:ownWild.domain}]:[]),...(otherWild?[{from:'them',label:otherWild.label,domain:otherWild.domain}]:[])],
   challenge:common.length?`Both of you saved “${common[0]!.label}”. Each name the one moment that made it a favourite. No “the whole thing” allowed.`:'Each bring one favourite the other has never tried. Give it ten minutes, then defend your verdict.',
   disclaimer:'A conversation game, not a compatibility prediction.'};
 }
 return {round:{id:round.id,number:round.round_number},questions:qs,mine:mine?parse<number[]>(mine.answers):null,partnerReady:Boolean(theirs),reveal};
}
export async function startRound(db:Db,matchId:string,userId:string){
 return db.transaction(async tx=>{
  await matchPeople(tx,matchId,userId);
  await tx.query('SELECT id FROM matches WHERE id=$1 FOR UPDATE',[matchId]);
  const last=(await tx.query<{id:string;round_number:number}>('SELECT id,round_number FROM plot_twist_rounds WHERE match_id=$1 ORDER BY round_number DESC LIMIT 1',[matchId])).rows[0];
  if(last){const count=(await tx.query<{n:number}>('SELECT count(*)::int AS n FROM plot_twist_answers WHERE round_id=$1',[last.id])).rows[0]!.n;if(count<2)return {id:last.id};}
  const id=newId();await tx.query('INSERT INTO plot_twist_rounds(id,match_id,round_number) VALUES($1,$2,$3)',[id,matchId,(last?.round_number??0)+1]);return {id};
 });
}
export async function answerRound(db:Db,matchId:string,userId:string,roundId:string,answers:number[]){
 return db.transaction(async tx=>{
  await matchPeople(tx,matchId,userId);
  await tx.query('SELECT id FROM matches WHERE id=$1 FOR UPDATE',[matchId]);
  const current=(await tx.query<{id:string}>('SELECT id FROM plot_twist_rounds WHERE match_id=$1 ORDER BY round_number DESC LIMIT 1',[matchId])).rows[0];
  if(current?.id!==roundId)throw ApiError.badRequest('round_changed','A new round started. Refresh and choose again.');
  const prior=(await tx.query<{answers:unknown}>('SELECT answers FROM plot_twist_answers WHERE round_id=$1 AND user_id=$2',[roundId,userId])).rows[0];
  if(prior){if(JSON.stringify(parse(prior.answers))!==JSON.stringify(answers))throw ApiError.badRequest('locked','Your picks are locked for this round.');return {ok:true};}
  await tx.query('INSERT INTO plot_twist_answers VALUES($1,$2,$3::jsonb)',[roundId,userId,JSON.stringify(answers)]);return {ok:true};
 });
}
