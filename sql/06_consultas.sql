-- Consultas analíticas (mínimo 8)
-- Parte 2
-- Ordem de execução: arquivos sql/0*.sql em sequência

-- 1) leituras por dia de cada sensor num intervalo de tempo
--    (pra mudar o intervalo, e so trocar as duas datas da linha "periodo")
with periodo as (
    select date '2026-11-10' as data_ini, date '2026-11-12' as data_fim
)
select s.tag as sensor, l.data_hora::date as dia, count(*) as qtd,
       round(avg(l.valor), 2) as media, min(l.valor) as minimo, max(l.valor) as maximo
from leitura l
join sensor s on s.id_sensor = l.id_sensor
cross join periodo p
where l.data_hora >= p.data_ini and l.data_hora < p.data_fim + 1
group by s.tag, l.data_hora::date
order by s.tag, dia;

-- 2) equipamentos que nunca tiveram alerta
select e.tag, e.nome, e.status
from equipamento e 
left join leitura l on l.id_equipamento = e.id_equipamento 
left join alerta a on a.id_leitura = l.id_leitura
group by e.tag, e.nome, e.status
having count(a.id_alerta) = 0
order by e.tag;

-- 3) equipamentos criticos: os que tem alerta de severidade alta ou critica
select e.tag, e.nome, count(*) as alertas_graves,
       min(l.data_hora) as primeiro, max(l.data_hora) as ultimo
from alerta a
join leitura l on l.id_leitura = a.id_leitura
join equipamento e on e.id_equipamento = l.id_equipamento
where a.severidade in ('alta', 'critica')
group by e.tag, e.nome
order by alertas_graves desc, e.tag;



--Consulta 4: equipamentos de cada planta e linha, com o status.
SELECT planta.nome AS planta, linha_producao.nome AS linha,
equipamento.tag AS equipamento, equipamento.status, equipamento.nome
FROM equipamento
    INNER JOIN linha_producao ON
    equipamento.id_linha = linha_producao.id_linha
        INNER JOIN planta ON
        linha_producao.id_planta = planta.id_planta
    ORDER BY equipamento;
--Consulta 5: sensores com equipamento, tipo, unidade e limites.
SELECT sensor.tag AS sensor, equipamento.tag AS equipamento, tipo_sensor.nome AS tipo,
unidade_medida.sigla AS unidade, sensor.limite_inferior AS li, sensor.limite_superior AS ls
FROM sensor
    INNER JOIN equipamento ON
    sensor.id_equipamento = equipamento.id_equipamento
        INNER JOIN tipo_sensor ON 
         sensor.id_tipo_sensor = tipo_sensor.id_tipo_sensor
            INNER JOIN unidade_medida ON
            sensor.id_unidade = unidade_medida.id_unidade
ORDER BY sensor, equipamento;

--Consulta 6: quantos alertas tem de cada severidade e quantos ainda estão abertos.
SELECT COUNT (*) AS total_linhas, COUNT(*) FILTER (WHERE status = 'alerta') AS alertas_abertos, severidade
FROM alerta
GROUP BY severidade ORDER BY total_linhas;

--Consulta 7: equipamentos com mais alertas.
SELECT equipamento.tag AS equipamento, COUNT(*) AS quant
FROM alerta 
INNER JOIN leitura ON
alerta.id_leitura = leitura.id_leitura
    INNER JOIN equipamento ON 
    leitura.id_equipamento =  equipamento.id_equipamento
GROUP BY equipamento ORDER BY quant DESC;

--Consulta 8: manutenções por técnico, com a duração média das concluídas.
SELECT tecnico.nome AS tecnico, COUNT (*) AS quant, 
AVG(data_fim - data_inicio) FILTER (WHERE status = 'concluida')
FROM manutencao
INNER JOIN tecnico ON
tecnico.id_tecnico = manutencao.id_tecnico
GROUP BY tecnico.id_tecnico
ORDER BY quant DESC;
--consulta de equipamento
--planta, linha puxa, status 
