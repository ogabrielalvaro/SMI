-- SMI - 07_roles.sql

-- cria os roles que ainda nao existem.
-- roda por ultimo porque da permissao nas tabelas, funcoes e views

-- roles (um pra cada perfil de usuario)

-- CREATE ROLE 
do $$
begin
    if not exists (select from pg_roles where rolname = 'admin_industrial') then create role admin_industrial; end if;
    if not exists (select from pg_roles where rolname = 'operador')         then create role operador;         end if;
    if not exists (select from pg_roles where rolname = 'gestor')           then create role gestor;           end if;
    if not exists (select from pg_roles where rolname = 'somente_leitura')  then create role somente_leitura;  end if;
end $$;

-- login e senha
set password_encryption = 'scram-sha-256';
alter role admin_industrial login password 'Admin#2026';
alter role operador         login password 'Oper#2026';
alter role gestor           login password 'Gest#2026';
alter role somente_leitura  login password 'Leit#2026';

--  tira o acesso que o PostgreSQL da por padrao a todos (PUBLIC)
revoke all on database industrial from public;
revoke all on schema public from public;
revoke execute on all functions in schema public from public;
revoke execute on all procedures in schema public from public;

grant connect on database industrial to admin_industrial, operador, gestor, somente_leitura;
grant usage on schema public to admin_industrial, operador, gestor, somente_leitura;

-- admin_industrial, tem privilégios
grant create on schema public to admin_industrial;
grant all on all tables    in schema public to admin_industrial;
grant all on all sequences in schema public to admin_industrial;
grant execute on all functions  in schema public to admin_industrial;
grant execute on all procedures in schema public to admin_industrial;

-- insere e consulta leituras e alertas
grant select on sensor, equipamento to operador;
grant select, insert on leitura, alerta to operador;
grant usage on sequence seq_leitura, seq_alerta to operador;

-- funcoes chamadas pelo trigger de alerta quando o operador insere uma leitura
grant execute on function fn_verifica_leitura(integer, numeric),
                          fn_check_severidade_alerta(integer, numeric) to operador;

-- gestor, tem acesso a todas as views e tabelas, mas nao pode alterar nada
do $$
declare v record;
begin
    for v in select viewname from pg_views where schemaname = 'public' loop
        execute format('grant select on %I to gestor', v.viewname);
    end loop;
end $$;

-- somente_leitura: apenas SELECT em tabelas e views
grant select on all tables in schema public to somente_leitura;
