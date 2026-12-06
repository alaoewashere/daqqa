import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {PGlite} from '@electric-sql/pglite';

test('branch can choose a daily first order number exactly once',async()=>{
 const db=new PGlite();
 await db.exec(`create role anon;create role authenticated;create role service_role bypassrls;create schema auth;create table auth.users(id uuid primary key);create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;grant usage on schema auth to anon,authenticated,service_role;`);
 await db.exec(await readFile(new URL('../migrations/001_core.sql',import.meta.url),'utf8'));
 await db.exec(await readFile(new URL('../migrations/20261206010816_daily_order_start.sql',import.meta.url),'utf8'));
 const user=crypto.randomUUID();
 await db.query('insert into auth.users values($1)',[user]);
 await db.query("select set_config('request.jwt.claim.sub',$1,false)",[user]);
 await db.exec('set role authenticated');
 const branch=(await db.query<any>("select onboard_cafe('Cafe','مقهى','Main','Asia/Riyadh') id")).rows[0].id;
 const before=(await db.query<any>('select * from order_numbering($1)',[branch])).rows[0];
 assert.equal(before.next_number,1);assert.equal(before.can_set_start,true);
 assert.equal((await db.query<any>('select set_order_start($1,90) as number',[branch])).rows[0].number,90);
 const first=(await db.query<any>('select * from create_order($1,$2)',[branch,crypto.randomUUID()])).rows[0];
 assert.equal(first.number,90);
 const after=(await db.query<any>('select * from order_numbering($1)',[branch])).rows[0];
 assert.equal(after.next_number,91);assert.equal(after.can_set_start,false);
 await assert.rejects(db.query('select set_order_start($1,120)',[branch]),/ORDER_NUMBER_LOCKED/);
 const second=(await db.query<any>('select * from create_order($1,$2)',[branch,crypto.randomUUID()])).rows[0];
 assert.equal(second.number,91);
 await db.close();
});
