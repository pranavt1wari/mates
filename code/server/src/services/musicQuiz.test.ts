import {beforeAll,afterAll,it,expect,vi} from 'vitest';
import {createTestDb,type Db} from '../db/index.js';
import {runMigrations} from '../db/migrate.js';
import {buildApp} from '../app.js';
import {newId} from '../lib/ids.js';
import {issueToken} from './auth.js';
import {buildMusicQuestions,type Track} from './musicQuiz.js';
import type {FastifyInstance} from 'fastify';
const tracks:Track[]=Array.from({length:16},(_,i)=>({artistId:42,trackId:i,trackName:['Silver Moon','Golden Hour','Midnight Rain','Summer Heart','Winter Dreams','Electric Sky','Velvet Night','Ocean Eyes'][i%8]!,collectionName:`Record ${i%4}`}));
let db:Db,app:FastifyInstance,user:string,other:string,headers:{authorization:string};
beforeAll(async()=>{db=await createTestDb();await runMigrations(db);app=await buildApp(db);await app.ready();user=newId();other=newId();for(const id of [user,other])await db.query('INSERT INTO users(id,email) VALUES($1,$2)',[id,`${id}@test.local`]);headers={authorization:`Bearer ${await issueToken(user)}`};vi.stubGlobal('fetch',vi.fn(async()=>({ok:true,json:async()=>({results:[{wrapperType:'artist',artistId:42,artistName:'Test artist'},...tracks.map(t=>({...t,kind:'song'}))]})})));});
afterAll(async()=>{vi.unstubAllGlobals();await app.close();await db.close();});
it('builds real title/record questions with four distinct options and handles sparse catalogs',()=>{for(let n=0;n<15;n++){const qs=buildMusicQuestions(tracks);expect(qs).toHaveLength(5);for(const q of qs){expect(new Set(q.options.map(s=>s.toLowerCase())).size).toBe(4);expect(q.correct).toBeGreaterThanOrEqual(0);expect(q.explanation).toMatch(/Record/);}}expect(buildMusicQuestions([])).toEqual([]);});
it('requires authentication, hides answers, enforces owner, order and time; retry cannot change a score',async()=>{
 expect((await app.inject({method:'POST',url:'/me/music-quiz',payload:{key:'itunes:artist:42',name:'Test artist'}})).statusCode).toBe(401);
 const start=await app.inject({method:'POST',url:'/me/music-quiz',headers,payload:{key:'itunes:artist:42',name:'Test artist'}});expect(start.statusCode).toBe(200);const run=start.json();expect(run.question).not.toHaveProperty('correct');expect(run.question).not.toHaveProperty('explanation');
 const stored=(await db.query<{questions:Array<{correct:number}>}>('SELECT questions FROM music_quiz_runs WHERE id=$1',[run.id])).rows[0]!;
 const answer=(index:number,value:number,h=headers)=>app.inject({method:'POST',url:`/me/music-quiz/${run.id}/answer`,headers:h,payload:{index,answer:value}});
 expect((await answer(0,0,{authorization:`Bearer ${await issueToken(other)}`})).statusCode).toBe(404);
 expect((await answer(1,0)).statusCode).toBe(400);
 const first=await answer(0,stored.questions[0]!.correct);expect(first.json().index).toBe(1);expect((await answer(0,-1)).json().selected).toBe(stored.questions[0]!.correct);
 await db.query("UPDATE music_quiz_runs SET deadline=now()-interval '10 seconds' WHERE id=$1",[run.id]);expect((await answer(1,stored.questions[1]!.correct)).json().selected).toBe(-1);
 for(let i=2;i<5;i++){const result=await answer(i,stored.questions[i]!.correct);expect(result.statusCode).toBe(200);if(i===4){expect(result.json().score).toBe(80);expect(result.json().power.score).toBe(80);}}
 expect((await answer(4,-1)).json().score).toBe(80);
 const power=await app.inject({url:'/me/music-power',headers});expect(power.json()).toMatchObject({score:80,artists:1});
 const exported=(await app.inject({url:'/me/export',headers})).json();expect(exported.music_quiz_runs[0]).not.toHaveProperty('questions');
});
it('shows earned scores on other profiles and respects music privacy',async()=>{
 const h={authorization:`Bearer ${await issueToken(other)}`};
 const response=await app.inject({url:`/compatibility/${user}`,headers:h});
 // Read the same public profile used by discovery and compatibility.
 expect(response.statusCode).toBe(200);expect(response.json().user.musicPower.score).toBe(80);
 await db.query("INSERT INTO privacy_settings(user_id,music_visibility) VALUES($1,'hidden')",[user]);
 const hidden=await app.inject({url:`/compatibility/${user}`,headers:h});expect(hidden.json().user).not.toHaveProperty('musicPower');
});
