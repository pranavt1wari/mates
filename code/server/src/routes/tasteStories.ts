import { Type } from '@sinclair/typebox';
import type { FastifyPluginAsync } from 'fastify';
import { answerRound, plotTwist, saveCapsule, startRound, tasteStory, vibes } from '../services/tasteStories.js';
const matchParams=Type.Object({id:Type.String({format:'uuid'})});
export const tasteStoryRoutes:FastifyPluginAsync=async app=>{
 app.addHook('onRequest',app.authenticate);
 app.get('/me/taste-story',req=>tasteStory(app.db,req.userId));
 app.patch('/me/taste-story',{schema:{body:Type.Object({vibe:Type.Union(vibes.map(v=>Type.Literal(v)))})}},async req=>{
  const {vibe}=req.body as {vibe:string};
  await app.db.query('INSERT INTO taste_story_settings(user_id,vibe) VALUES($1,$2) ON CONFLICT(user_id) DO UPDATE SET vibe=EXCLUDED.vibe',[req.userId,vibe]);
  return tasteStory(app.db,req.userId);
 });
 app.get('/me/taste-capsules',async req=>{
  const {rows}=await app.db.query('SELECT id,created_at AS "createdAt",snapshot FROM taste_capsules WHERE user_id=$1 ORDER BY created_at DESC,id DESC LIMIT 12',[req.userId]);return {items:rows};
 });
 app.post('/me/taste-capsules',req=>saveCapsule(app.db,req.userId));
 app.delete('/me/taste-capsules/:id',{schema:{params:matchParams}},async req=>{
  await app.db.query('DELETE FROM taste_capsules WHERE id=$1 AND user_id=$2',[(req.params as {id:string}).id,req.userId]);return {ok:true};
 });
 app.get('/matches/:id/plot-twist',{schema:{params:matchParams}},req=>plotTwist(app.db,(req.params as {id:string}).id,req.userId));
 app.post('/matches/:id/plot-twist',{schema:{params:matchParams}},req=>startRound(app.db,(req.params as {id:string}).id,req.userId));
 app.post('/matches/:id/plot-twist/answers',{schema:{params:matchParams,body:Type.Object({roundId:Type.String({format:'uuid'}),answers:Type.Array(Type.Integer({minimum:0,maximum:2}),{minItems:3,maxItems:3})})}},req=>{
  const b=req.body as {roundId:string;answers:number[]};return answerRound(app.db,(req.params as {id:string}).id,req.userId,b.roundId,b.answers);
 });
};
