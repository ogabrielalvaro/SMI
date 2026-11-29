--views
--sql/05_views.sql
----------------------------------------
--view 1: resumo de cada equipamento (quantos sensores, leituras e alertas
--tem e quando foi a ultima manutencao concluida). serve pra gerencia
create or replace VIEW view_resumo_equipamento as 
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
-------------------------------------------------------
--view 2 -> sobre alertas abertos
CREATE OR REPLACE VIEW view_alertas_abertos as
    SELECT alerta.id_alerta, alerta.severidade AS severidade, 
    equipamento.tag AS equipamento,sensor.tag AS sensor,linha_producao.nome AS linha,
     planta.nome AS planta, leitura.id_leitura AS leituraID
    FROM alerta
    INNER JOIN leitura ON 
    alerta.id_leitura = leitura.id_leitura
        INNER JOIN sensor ON
        leitura.id_sensor = sensor.id_sensor
            INNER JOIN equipamento ON
            sensor.id_equipamento =  equipamento.id_equipamento
                INNER JOIN linha_producao ON
                equipamento.id_linha = linha_producao.id_linha
                    INNER JOIN planta ON 
                    linha_producao.id_planta = planta.id_planta
    WHERE alerta.status = 'alerta'
    ORDER BY id_alerta;
=======
