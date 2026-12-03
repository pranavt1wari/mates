import {beforeAll,afterAll,it,expect} from 'vitest';
import {createTestDb,type Db} from '../db/index.js';
import {runMigrations} from '../db/migrate.js';
import {buildApp} from '../app.js';
import {newId,orderPair} from '../lib/ids.js';
import {issueToken} from './auth.js';
import {addTasteItem,removeTasteItem} from './taste.js';
import {tasteStory} from './tasteStories.js';
import type {FastifyInstance} from 'fastify';
let db:Db,app:FastifyInstance,a:string,b:string,c:string,match:string,ha:{authorization:string},hb:{authorization:string},hc:{authorization:string};
const base=()=>`/matches/${match}/plot-twist`;
beforeAll(async()=>{
 db=await createTestDb();await runMigrations(db);app=await buildApp(db);await app.ready();
 [a,b,c,match]=[newId(),newId(),newId(),newId()];
 for(const id of [a,b,c])await db.query('INSERT INTO users(id,email) VALUES($1,$2)',[id,`${id}@test.local`]);
 await db.query('INSERT INTO matches(id,user_a_id,user_b_id) VALUES($1,$2,$3)',[match,...orderPair(a,b)]);
 ha={authorization:`Bearer ${await issueToken(a)}`};hb={authorization:`Bearer ${await issueToken(b)}`};hc={authorization:`Bearer ${await issueToken(c)}`};
});
afterAll(async()=>{await app.close();await db.close();});
it('reports real favourites and handles empty profiles without fabricated listening data',async()=>{
 const empty=await tasteStory(db,a);expect(empty.total).toBe(0);expect(empty.vibe.id).toBe('discovery');
 expect((await app.inject({method:'POST',url:'/me/taste-capsules',headers:ha,payload:{}})).statusCode).toBe(400);
 for(const id of [a,b])await addTasteItem(db,id,'music',{key:'artist:shared',label:'Shared artist',meta:{genres:['pop','pop'],creator:'Shared artist'}});
 await addTasteItem(db,a,'book',{key:'book:a',label:'Secret book'});
 await addTasteItem(db,b,'movie',{key:'movie:b',label:'Their film'});
 const story=await tasteStory(db,a);expect(story.total).toBe(2);expect(story.topGenres[0]).toEqual({label:'pop',count:1});expect(story.basis).toContain('Not listening history');
});
it('persists only supported playful statuses behind authentication',async()=>{
 expect((await app.inject({url:'/me/taste-story'})).statusCode).toBe(401);
 const status=await app.inject({method:'PATCH',url:'/me/taste-story',headers:ha,payload:{vibe:'open'}});
 expect(status.statusCode).toBe(200);expect(status.json().vibe.title).toBe('In an open relationship with genres');
 expect((await app.inject({method:'PATCH',url:'/me/taste-story',headers:ha,payload:{vibe:'invalid'}})).statusCode).toBe(400);
});
it('stores immutable capsules, computes additions/removals and prevents cross-account deletion',async()=>{
 const saved=await app.inject({method:'POST',url:'/me/taste-capsules',headers:ha,payload:{}});expect(saved.statusCode).toBe(200);
 await addTasteItem(db,a,'movie',{key:'movie:new',label:'New era'});await removeTasteItem(db,a,'book','book:a');
 const replay=(await tasteStory(db,a)).replay!;expect(replay.added.map(i=>i.label)).toEqual(['New era']);expect(replay.removed.map(i=>i.label)).toEqual(['Secret book']);
 expect((await app.inject({url:'/me/taste-capsules',headers:hb})).json().items).toHaveLength(0);
 await app.inject({method:'DELETE',url:`/me/taste-capsules/${saved.json().id}`,headers:hb});
 expect((await app.inject({url:'/me/taste-capsules',headers:ha})).json().items[0].snapshot.total).toBe(2);
 await app.inject({method:'DELETE',url:`/me/taste-capsules/${saved.json().id}`,headers:ha});expect((await tasteStory(db,a)).replay).toBeNull();
});
it('hides partner answers until both lock, validates input, deduplicates starts and retries',async()=>{
 expect((await app.inject({url:base(),headers:hc})).statusCode).toBe(403);
 const starts=await Promise.all([app.inject({method:'POST',url:base(),headers:ha,payload:{}}),app.inject({method:'POST',url:base(),headers:hb,payload:{}})]);
 expect(starts[0]!.json().id).toBe(starts[1]!.json().id);const roundId=starts[0]!.json().id;
 const submit={method:'POST' as const,url:`${base()}/answers`,headers:ha,payload:{roundId,answers:[0,1,2]}};
 expect((await app.inject(submit)).statusCode).toBe(200);expect((await app.inject(submit)).statusCode).toBe(200);
 const hidden=(await app.inject({url:base(),headers:hb})).json();expect(hidden.partnerReady).toBe(true);expect(hidden.mine).toBeNull();expect(hidden.reveal).toBeNull();expect(hidden).not.toHaveProperty('answers');
 expect((await app.inject({...submit,payload:{roundId,answers:[2,2,2]}})).statusCode).toBe(400);
 expect((await app.inject({...submit,headers:hb,payload:{roundId,answers:[0,1,9]}})).statusCode).toBe(400);
 expect((await app.inject({...submit,headers:hb,payload:{roundId,answers:[0,2,2]}})).statusCode).toBe(200);
 const reveal=(await app.inject({url:base(),headers:ha})).json().reveal;expect(reveal.same).toBe(2);expect(reveal.shared).toEqual([{label:'Shared artist',domain:'music'}]);
});
it('respects updated privacy after reveal and rejects stale round submissions',async()=>{
 await db.query("INSERT INTO privacy_settings(user_id,music_visibility,movie_visibility) VALUES($1,'hidden','aggregate')",[b]);
 const view=(await app.inject({url:base(),headers:ha})).json();expect(view.reveal.shared).toHaveLength(0);expect(JSON.stringify(view)).not.toContain('Their film');
 const next=await app.inject({method:'POST',url:base(),headers:hb,payload:{}});expect(next.statusCode).toBe(200);expect(next.json().id).not.toBe(view.round.id);
 const reset=(await app.inject({url:base(),headers:ha})).json();expect(reset.mine).toBeNull();expect(reset.reveal).toBeNull();expect(reset.round.number).toBe(2);
 expect((await app.inject({method:'POST',url:`${base()}/answers`,headers:ha,payload:{roundId:view.round.id,answers:[0,0,0]}})).statusCode).toBe(400);
});
it('blocks game reads and writes for both participants after a block',async()=>{
 await db.query('INSERT INTO blocks(blocker_id,blocked_id) VALUES($1,$2)',[b,a]);
 for(const headers of [ha,hb]){
  expect((await app.inject({url:base(),headers})).statusCode).toBe(403);
  expect((await app.inject({method:'POST',url:base(),headers,payload:{}})).statusCode).toBe(403);
  expect((await app.inject({method:'POST',url:`${base()}/answers`,headers,payload:{roundId:newId(),answers:[0,1,2]}})).statusCode).toBe(403);
 }
});
it('exports own stories and deletes them with the account',async()=>{
 await app.inject({method:'POST',url:'/me/taste-capsules',headers:ha,payload:{}});
 const exported=(await app.inject({url:'/me/export',headers:ha})).json();expect(exported.taste_capsules).toHaveLength(1);expect(exported.taste_story_settings[0].vibe).toBe('open');expect(exported.plot_twist_answers).toHaveLength(1);
 expect((await app.inject({method:'DELETE',url:'/me',headers:ha,payload:{confirmation:'DELETE'}})).statusCode).toBe(200);
 expect((await db.query('SELECT id FROM taste_capsules WHERE user_id=$1',[a])).rows).toHaveLength(0);
});
