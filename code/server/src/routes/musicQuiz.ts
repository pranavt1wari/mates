import { Type } from '@sinclair/typebox';
import type { FastifyPluginAsync } from 'fastify';
import { artistCatalog,buildMusicQuestions,musicPower,type Question } from '../services/musicQuiz.js';
import { newId } from '../lib/ids.js';
import { ApiError } from '../lib/errors.js';

function publicQuestion(q:Question){return {prompt:q.prompt,options:q.options,kind:q.kind};}
export const musicQuizRoutes:FastifyPluginAsync=async app=>{
 app.addHook('onRequest',app.authenticate);
 app.get('/me/music-power',req=>musicPower(app.db,req.userId));
 app.post('/me/music-quiz',{schema:{body:Type.Object({key:Type.String({minLength:1,maxLength:200}),name:Type.String({minLength:1,maxLength:200})})}},async req=>{
  const recent=await app.db.query('SELECT id FROM music_quiz_runs WHERE user_id=$1 AND created_at>now()-interval \'1 minute\'',[req.userId]);
  if(recent.rows.length>=5)throw ApiError.tooMany('quiz_limit','Take a breath. Try another round in a minute.');
  const b=req.body as {key:string;name:string};const artist=await artistCatalog(b.key,b.name);
  const questions=buildMusicQuestions(artist.tracks);
  if(questions.length<5)throw ApiError.badRequest('not_enough_music','Not enough verified songs for a fair round yet. Try another artist.');
  const id=newId();const deadline=new Date(Date.now()+25000);
  await app.db.query('INSERT INTO music_quiz_runs(id,user_id,artist_id,artist_name,questions,deadline) VALUES($1,$2,$3,$4,$5::jsonb,$6)',[id,req.userId,artist.id,artist.name,JSON.stringify(questions),deadline]);
  return {id,artist:artist.name,total:questions.length,index:0,question:publicQuestion(questions[0]!),seconds:25};
 });
 app.post('/me/music-quiz/:id/answer',{schema:{params:Type.Object({id:Type.String({format:'uuid'})}),body:Type.Object({index:Type.Integer({minimum:0,maximum:4}),answer:Type.Integer({minimum:-1,maximum:3})})}},async req=>app.db.transaction(async db=>{
  const {id}=req.params as {id:string};const b=req.body as {index:number;answer:number};
  const {rows}=await db.query<{questions:Question[];answers:number[];deadline:Date;score:number|null}>('SELECT questions,answers,deadline,score FROM music_quiz_runs WHERE id=$1 AND user_id=$2 FOR UPDATE',[id,req.userId]);
  const run=rows[0];if(!run)throw ApiError.notFound('quiz_missing','This round was not found.');
  if(b.index>run.answers.length)throw ApiError.badRequest('quiz_order','Answer the current question first.');
  if(b.index===run.answers.length&&run.score===null){
   run.answers.push(Date.now()<=new Date(run.deadline).getTime()+1500?b.answer:-1);
   if(run.answers.length===run.questions.length)run.score=Math.round(run.answers.filter((a,i)=>a===run.questions[i]!.correct).length/run.questions.length*100);
   run.deadline=new Date(Date.now()+25000);
   await db.query('UPDATE music_quiz_runs SET answers=$2::jsonb,score=$3,deadline=$4 WHERE id=$1',[id,JSON.stringify(run.answers),run.score,run.deadline]);
  }
  const answered=run.questions[b.index]!;
  return {correct:answered.correct,selected:run.answers[b.index],explanation:answered.explanation,index:run.answers.length,question:run.score===null?publicQuestion(run.questions[run.answers.length]!):null,seconds:Math.max(0,Math.ceil((new Date(run.deadline).getTime()-Date.now())/1000)),score:run.score,power:run.score===null?null:await musicPower(db,req.userId)};
 }));
};
