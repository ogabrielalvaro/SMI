-- Views (mínimo 2)
-- Parte 2
-- Ordem de execução: arquivos sql/0*.sql em sequência
-----------------------------------------------------------------------------------
-- SMI - Sistema de Monitoramento e Gestao de Dados Industriais
-- 04_views.sql (previa)
--
-- rodar depois do 01_schema.sql, 03_funcoes.sql e 02_dados.sql (nessa ordem):
--   psql -d industrial -v ON_ERROR_STOP=1 -f sql/04_views.sql
--
-- pode rodar de novo (CREATE OR REPLACE VIEW).
-- a vw_resumo_equipamento e a vw_equipamento_critico usam a vw_alerta_detalhado,
-- entao a ordem aqui dentro importa: a vw_alerta_detalhado vem primeiro.
--
-- =====================================================================
-- O QUE FOI FEITO
--   3 views (o minimo pedido e 2):
--   1) vw_alerta_detalhado     cada alerta com a leitura, o sensor, o tipo, a
--                              unidade e o caminho equipamento -> linha -> planta
--                              (so JOINs; evita repetir 7 JOINs em toda consulta)
--   2) vw_resumo_equipamento   uma linha por equipamento com contagens: sensores,
--                              leituras, alertas, alertas ativos e manutencoes
--   3) vw_equipamento_critico  pontuacao de criticidade por equipamento e o nivel
--                              (critico / atencao / normal)
--
-- REGRA DA CRITICIDADE (vw_equipamento_critico)
--   pontos de cada alerta ATIVO (status 'alerta'; os 'ok' ja foram resolvidos):
--     critica = 4, alta = 3, media = 2, baixa = 1
--   + 3 pontos por manutencao corretiva em andamento (equipamento em reparo)
--   nivel: pontuacao >= 6 'critico'; >= 3 'atencao'; senao 'normal'
--
-- O QUE FALTA / PROXIMOS PASSOS
--   - os pesos (4/3/2/1 e o +3 da corretiva) e os cortes (6 e 3) foram escolhidos
--     por mim pra ter uma separacao boa com os dados de exemplo. confirmar com o
--     enunciado/professor; se mudar, e so ajustar nos CASE da vw_equipamento_critico
--   - conferir os nomes das colunas com o que o enunciado pedir nos relatorios
--   - ver se vale uma view por planta (resumo por planta e linha)
--   - testar de novo quando os arquivos 01 e 03 ficarem definitivos
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1) vw_alerta_detalhado
-- um alerta com tudo que ajuda a entender ele. o equipamento vem pelo sensor
-- (sensor -> equipamento), que e o mesmo equipamento guardado na leitura
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_alerta_detalhado AS
SELECT a.id_alerta, a.data_hora, a.severidade, a.status, a.descricao,
       l.id_leitura, l.valor, l.qualidade, -- leitura
       s.id_sensor, s.tag AS tag_sensor, s.limite_inferior, s.limite_superior, -- sensor
       ts.nome AS tipo_sensor, um.sigla AS unidade, -- tipo e unidade
       e.id_equipamento, e.tag AS tag_equipamento, e.nome AS nome_equipamento, e.status AS status_equipamento, -- equipamento
       lp.id_linha, lp.nome AS linha, -- linha
       p.id_planta, p.nome AS planta -- planta
FROM alerta AS a
    INNER JOIN leitura AS l
    ON a.id_leitura = l.id_leitura
        INNER JOIN sensor AS s
        ON l.id_sensor = s.id_sensor
            INNER JOIN tipo_sensor AS ts
            ON s.id_tipo_sensor = ts.id_tipo_sensor
                INNER JOIN unidade_medida AS um
                ON s.id_unidade = um.id_unidade
                    INNER JOIN equipamento AS e
                    ON s.id_equipamento = e.id_equipamento
                        INNER JOIN linha_producao AS lp
                        ON e.id_linha = lp.id_linha
                            INNER JOIN planta AS p
                            ON lp.id_planta = p.id_planta;


-- ---------------------------------------------------------------------
-- 2) vw_resumo_equipamento
-- uma linha por equipamento, mesmo o que nao tem sensor, leitura, alerta ou
-- manutencao (por isso LEFT JOIN + COALESCE pra virar 0 em vez de NULL).
-- cada contagem vem de uma subconsulta propria: se juntasse sensor, leitura e
-- manutencao direto, as linhas se multiplicariam e as contagens sairiam erradas
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_resumo_equipamento AS
SELECT e.id_equipamento, e.tag, e.nome, e.status, e.data_instalacao,
       lp.nome AS linha, p.nome AS planta,
       COALESCE(sen.qtd_sensores, 0) AS qtd_sensores,
       COALESCE(lei.qtd_leituras, 0) AS qtd_leituras,
       lei.ultima_leitura, -- NULL = nunca teve leitura
       COALESCE(ale.qtd_alertas, 0) AS qtd_alertas,
       COALESCE(ale.qtd_alertas_ativos, 0) AS qtd_alertas_ativos,
       COALESCE(man.qtd_manutencoes, 0) AS qtd_manutencoes,
       COALESCE(man.qtd_manut_abertas, 0) AS qtd_manut_abertas -- agendada ou em andamento
FROM equipamento AS e
    INNER JOIN linha_producao AS lp
    ON e.id_linha = lp.id_linha
        INNER JOIN planta AS p
        ON lp.id_planta = p.id_planta
    LEFT JOIN (SELECT id_equipamento, COUNT(*) AS qtd_sensores
               FROM sensor
               GROUP BY id_equipamento) AS sen
    ON e.id_equipamento = sen.id_equipamento
    LEFT JOIN (SELECT id_equipamento, COUNT(*) AS qtd_leituras, MAX(data_hora) AS ultima_leitura
               FROM leitura
               GROUP BY id_equipamento) AS lei
    ON e.id_equipamento = lei.id_equipamento
    LEFT JOIN (SELECT id_equipamento, COUNT(*) AS qtd_alertas,
                      SUM(CASE WHEN status = 'alerta' THEN 1 ELSE 0 END) AS qtd_alertas_ativos
               FROM vw_alerta_detalhado
               GROUP BY id_equipamento) AS ale
    ON e.id_equipamento = ale.id_equipamento
    LEFT JOIN (SELECT id_equipamento, COUNT(*) AS qtd_manutencoes,
                      SUM(CASE WHEN status IN ('agendada', 'em_andamento') THEN 1 ELSE 0 END) AS qtd_manut_abertas
               FROM manutencao
               GROUP BY id_equipamento) AS man
    ON e.id_equipamento = man.id_equipamento;


-- ---------------------------------------------------------------------
-- 3) vw_equipamento_critico
-- pontuacao = pontos dos alertas ativos + 3 por manutencao corretiva em andamento.
-- a conta fica na subconsulta de dentro pra o nivel poder usar a pontuacao
-- sem repetir a formula
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_equipamento_critico AS
SELECT x.id_equipamento, x.tag, x.nome, x.status_equipamento,
       x.alertas_ativos, x.pontos_alertas, x.corretivas_abertas, x.pontuacao,
       CASE WHEN x.pontuacao >= 6 THEN 'critico'
            WHEN x.pontuacao >= 3 THEN 'atencao'
            ELSE 'normal' END AS nivel
FROM (SELECT e.id_equipamento, e.tag, e.nome, e.status AS status_equipamento,
             COALESCE(al.alertas_ativos, 0) AS alertas_ativos,
             COALESCE(al.pontos_alertas, 0) AS pontos_alertas,
             COALESCE(ma.corretivas_abertas, 0) AS corretivas_abertas,
             COALESCE(al.pontos_alertas, 0) + 3 * COALESCE(ma.corretivas_abertas, 0) AS pontuacao
      FROM equipamento AS e
          LEFT JOIN (SELECT id_equipamento, COUNT(*) AS alertas_ativos,
                            SUM(CASE severidade WHEN 'critica' THEN 4
                                                WHEN 'alta' THEN 3
                                                WHEN 'media' THEN 2
                                                WHEN 'baixa' THEN 1
                                                ELSE 0 END) AS pontos_alertas
                     FROM vw_alerta_detalhado
                     WHERE status = 'alerta'
                     GROUP BY id_equipamento) AS al
          ON e.id_equipamento = al.id_equipamento
          LEFT JOIN (SELECT m.id_equipamento, COUNT(*) AS corretivas_abertas
                     FROM manutencao AS m
                         INNER JOIN tipo_manutencao AS tm
                         ON m.id_tipo_manutencao = tm.id_tipo_manutencao
                     WHERE tm.nome = 'Corretiva' AND m.status = 'em_andamento'
                     GROUP BY m.id_equipamento) AS ma
          ON e.id_equipamento = ma.id_equipamento) AS x;
