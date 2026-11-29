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
left join alerta a on a.id_leitura = e.id_leitura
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
--Consulta 5: sensores com equipamento, tipo, unidade e limites.
--Consulta 6: quantos alertas tem de cada severidade e quantos ainda estão abertos.
--Consulta 7: equipamentos com mais alertas.
--Consulta 8: manutenções por técnico, com a duração média das concluídas.


--consulta de equipamento
--planta, linha puxa, status 
