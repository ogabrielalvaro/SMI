--views
--sql/05_views.sql
----------------------------------------
-- view 1 -> sobre ...
--- codigo da 1

--view 2: resumo de cada equipamento (quantos sensores, leituras e alertas
--tem e quando foi a ultima manutencao concluida). serve pra gerencia
create or replace view_resumo_equipamento as 
SELECT e.id_equipamento,
       e.tag,
       e.nome,
       e.status,
       li.nome as linha,
       p.nome as planta,
       (select count(*) from sensor s
        where s.id_equipamento = e.id_equipamento) as qtd_sensores,
       (select count(*) from leitura l 
        where l.id_equipamento = e.id_equipamento) as qtd_leituras,
       (select count(*) from alerta a 
       join leitura l on l.id_leitura = a.id_leitura
        where l.id_equipamento = e.id_equipamento) as qtd_alertas,
       (select max(m.data_fim) from manutencao m 
        where m.id_equipamento = e.id_equipamento
            and m.status = 'concluida') as ultima_manutencao
from equipamento e 
join linha_producao li on li.id_linha = e.id_linha
join planta p on p.id_planta = li.id_planta;




       