-- SMI - 08_testes_permissoes.sql

-- testa o principio do menor privilegio entra com cada role e tenta uma
-- coisa que ele pode fazer e outras que nao pode.
--   [OK]    = tem que funcionar
--   [NEGAR] = tem que dar "permission denied"

-- echo queries: mostra cada comando antes do resultado 
\set ON_ERROR_ROLLBACK on
\set ECHO queries

\echo '===== OPERADOR ====='
\c "host=localhost dbname=industrial user=operador password=Oper#2026"
begin;
\echo '[OK] insere leitura fora do limite (TT-101, limite 90) -> trigger gera alerta'
insert into leitura (data_hora, valor, id_sensor, id_equipamento) values ('2026-11-16 10:00', 99.5, 1, 1);
select a.severidade, a.status, a.descricao from alerta a
join leitura l on l.id_leitura = a.id_leitura where l.data_hora = '2026-11-16 10:00';
\echo '[NEGAR] apagar leitura'
delete from leitura where id_sensor = 1;
\echo '[NEGAR] alterar limite do sensor'
update sensor set limite_superior = 999 where id_sensor = 1;
\echo '[NEGAR] ver manutencoes'
select * from manutencao limit 1;
rollback;

\echo '===== GESTOR ====='
\c "host=localhost dbname=industrial user=gestor password=Gest#2026"
begin;
\echo '[OK] consultar as views (substituir pelo nome de uma view do 05)'
select viewname from pg_views where schemaname = 'public';
\echo '[NEGAR] ler a tabela leitura direto'
select * from leitura limit 1;
\echo '[NEGAR] inserir leitura'
insert into leitura (data_hora, valor, id_sensor, id_equipamento) values ('2026-11-16 11:00', 50, 1, 1);
rollback;

\echo '===== SOMENTE_LEITURA ====='
\c "host=localhost dbname=industrial user=somente_leitura password=Leit#2026"
begin;
\echo '[OK] consultar'
select count(*) as leituras from leitura;
\echo '[NEGAR] inserir'
insert into planta (nome, localizacao, responsavel) values ('X', 'Y', 'Z');
\echo '[NEGAR] apagar'
delete from alerta;
rollback;

\echo '===== ADMIN_INDUSTRIAL ====='
\c "host=localhost dbname=industrial user=admin_industrial password=Admin#2026"
begin;
\echo '[OK] alterar cadastro'
update sensor set limite_superior = 95 where id_sensor = 1;
\echo '[OK] criar tabela'
create table teste_admin (x int);
\echo '[NEGAR] criar role (nao e superusuario)'
create role invasor;
rollback;
