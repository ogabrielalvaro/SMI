--views
--sql/05_views.sql
----------------------------------------
-- view 1 -> sobre ...
--- codigo da 1


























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
