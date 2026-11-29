-- Funções e procedures (média/consumo, checagem de limites, registro de manutenção)
-- Parte 2
-- Ordem de execução: arquivos sql/0*.sql em sequência
--=================


--TABELA de EQUIPAMENTO

-- funcao que confere a data de instalacao contra o status
-- data futura = maquina comprada que ainda vai ser instalada -> tem que estar em 'envio'
-- data passada (ou hoje) = maquina ja instalada -> nao pode estar em 'envio'
-- obs: usei data > hoje (e nao >=) pq se fosse >= a maquina que chega hoje
-- nunca conseguiria sair de 'envio' (a data de hoje ia exigir 'envio' de novo)

CREATE OR REPLACE FUNCTION fn_check_data_equip() RETURNS TRIGGER
AS $$
BEGIN
    --FUTURO
    IF (NEW.data_instalacao > CURRENT_DATE) AND (NEW.status != 'envio') THEN
    RAISE EXCEPTION 'operacao invalida: instalacao futura exige status "envio"';
    END IF;
    --PASSADO
    IF (NEW.data_instalacao <= CURRENT_DATE) AND (NEW.status = 'envio') THEN
    RAISE EXCEPTION ' equipamento ja instalado nao pode ter status em envio';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
--trg da data do equipamento
DROP TRIGGER IF EXISTS trg_check_data_equip on equipamento;
CREATE TRIGGER trg_check_data_equip
BEFORE INSERT OR UPDATE ON equipamento
FOR EACH ROW EXECUTE FUNCTION fn_check_data_equip();


-- funcao que confere a troca de status do equipamento (o lado do status)
-- so olha quando o status muda de verdade
CREATE OR REPLACE FUNCTION fn_check_status_equip() RETURNS TRIGGER
AS $$
BEGIN
    -- sstatus igual nao da erro
    IF old.status = NEW.status THEN
    RETURN NEW;
    END IF;
    -- quem ja foi instalado nao volta pra envio
    IF old.status != 'envio' AND NEW.status = 'envio' THEN
    RAISE EXCEPTION 'invalido: "envio" é somente para chegada';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

--trg do status do equipameento
DROP TRIGGER IF EXISTS trg_check_status_equip on equipamento;
CREATE TRIGGER trg_check_status_equip
BEFORE UPDATE ON equipamento
FOR EACH ROW EXECUTE FUNCTION fn_check_status_equip();

----------------------------------------------------------------------------------------------

--tabela de MANUTENCAO

-- CONCLUIDA    -> data_inicio < data_fim <= hoje e tem que ter fim
-- em andamento -> data_inicio <= hoje < data_fim
-- agendada     -> hoje < data_inicio < data_fim
-- cancelada    -> sem restricao de data, so muda o status
--todas as outras pode ter null na data final
CREATE OR REPLACE FUNCTION fn_check_data_manut() RETURNS TRIGGER
AS $$
BEGIN
        IF NEW.data_fim IS NOT NULL AND NEW.data_fim <= NEW.data_inicio THEN
        RAISE EXCEPTION'operacao invalida: data de inicio deve ser antes do fim';
        END IF;
--cada status separado
    IF NEW.status = 'cancelada' THEN
    RETURN NEW;

    ELSIF NEW.status = 'concluida' THEN
        IF (NEW.data_fim IS NULL) OR NOT ((NEW.data_inicio < NEW.data_fim) AND (NEW.data_fim <= CURRENT_DATE)) THEN
        RAISE EXCEPTION 'operacao invalida: manutencao realizada exige inicio e fim antes de hoje';
        END IF;
    
    ELSIF NEW.status = 'em_andamento' THEN
        IF (NEW.data_fim IS NOT NULL AND NEW.data_fim <= CURRENT_DATE) OR NOT (NEW.data_inicio <= CURRENT_DATE ) THEN
        RAISE EXCEPTION 'operacao invalida: manutencao em andamento nao comeca no futuro e deve ter fim depois';
        END IF;
    
    ELSIF NEW.status = 'agendada' THEN
        IF NOT (NEW.data_inicio > CURRENT_DATE) THEN
        RAISE EXCEPTION 'operacao invalida: manutencao agendada deve ter começo depois de hoje';
        END IF;
    
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
--trg chamar funcao de checagem de data de mantuençao
DROP TRIGGER IF EXISTS trg_check_data_manut on manutencao;
CREATE TRIGGER trg_check_data_manut
BEFORE INSERT OR UPDATE ON manutencao
FOR EACH ROW EXECUTE FUNCTION fn_check_data_manut();

-- funcao que calcula a media de duracao dedia das manutencoes de um equipamento
-- so conta as  com status concluida
CREATE OR REPLACE FUNCTION fn_media_manut_equip(p_id_equipamento INTEGER, inicio_procura DATE, fim_procura DATE)
RETURNS NUMERIC
AS $$
DECLARE
    media NUMERIC;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM equipamento WHERE id_equipamento = p_id_equipamento) THEN
    RAISE EXCEPTION 'operacao invalida: equipamento nao existe';
    END IF;

    IF inicio_procura >= fim_procura THEN
    RAISE EXCEPTION 'operacao invalida: inicio do periodo deve ser antes do fim';
    END IF;

    SELECT AVG(data_fim - data_inicio) INTO media FROM manutencao WHERE id_equipamento = p_id_equipamento
    AND status = 'concluida' AND data_inicio >= inicio_procura AND data_fim<= fim_procura 
    AND data_inicio < fim_procura;
    RETURN media;
END;
$$ LANGUAGE plpgsql;

--- PROCEDURE

--REGISTRO DE MANUTENCAO
CREATE OR REPLACE PROCEDURE sp_registrar_manutencao(p_data_inicio DATE, p_data_fim DATE, p_descricao TEXT, p_status VARCHAR,
 p_id_equipamento INTEGER,p_id_tecnico INTEGER, p_id_tipo_manutencao INTEGER)
 LANGUAGE plpgsql
AS $$
DECLARE
    v_status_equip equipamento.status%TYPE;
BEGIN
    --trata data
    IF p_data_inicio IS NULL THEN
    RAISE EXCEPTION 'Data de inicio invalida';
    END IF;
--descricao deve ter algo
    IF p_descricao IS NULL OR p_descricao = '' THEN
    RAISE EXCEPTION 'Descricao da manutencao nao pode ser vazia';
    END IF;
--status dentro do check
    IF p_status IS NULL OR p_status NOT IN ('agendada', 'em_andamento', 'concluida', 'cancelada') THEN
    RAISE EXCEPTION 'Status invalido';
    END IF;
--deve ter tecnico correspondente
    IF NOT EXISTS (SELECT 1 FROM tecnico WHERE id_tecnico = p_id_tecnico) THEN
    RAISE EXCEPTION 'Tecnicoine xistente';
    END IF;
--manutencao correspondete tambem
    IF NOT EXISTS (SELECT 1 FROM tipo_manutencao WHERE id_tipo_manutencao = p_id_tipo_manutencao) THEN
    RAISE EXCEPTION 'Tipo de manutencao inexistente';
    END IF;

    -- trava a linha do equipamento ate o fim da procedure
    SELECT status INTO v_status_equip FROM equipamento WHERE id_equipamento = p_id_equipamento FOR UPDATE;
--verifica o equipamento cuja manutencao trata
    IF NOT FOUND THEN
    RAISE EXCEPTION 'Equipamento inexistente';
    END IF;

    -- equipamento em envio ainda nao foi instalado entao nao faz sentido ter manutencao
    IF v_status_equip = 'envio' THEN
    RAISE EXCEPTION 'Equipamento ainda em envio, nao recebe manutencao';
    END IF;

    -- as datas por status quem confere e o trigger trg_check_data_manut do 03
    INSERT INTO manutencao (data_inicio, data_fim, descricao, status, id_equipamento, id_tecnico, id_tipo_manutencao)
    VALUES (p_data_inicio, p_data_fim, p_descricao, p_status, p_id_equipamento, p_id_tecnico, p_id_tipo_manutencao);

    -- se manutencao que ja comeca em andamento quer dizer que o seu equipamento deveria estar cadastrado como manutencao
    IF p_status = 'em_andamento' THEN 
    UPDATE equipamento SET status = 'manutencao' WHERE id_equipamento = p_id_equipamento AND status = 'operando';
    END IF;
END $$;

----------------------------------------------------------------------------
-- MDOULO DA TABELA DE LEITURA
-- funcao que calcula a media das leituras de um sensor num periodo
-- retorna a media. se nao teve leitura no periodo retorna NULL sensor é media so dele

CREATE OR REPLACE FUNCTION fn_media_leitura_sensor( p_id_sensor INTEGER, inicio_procura TIMESTAMP, fim_procura TIMESTAMP) 
RETURNS NUMERIC
AS $$
DECLARE
    media NUMERIC;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sensor WHERE id_sensor = p_id_sensor) THEN
    RAISE EXCEPTION 'operacao invalida: sensor nao existe';
    END IF;

    IF inicio_procura >= fim_procura THEN
    RAISE EXCEPTION 'operacao invalida: inicio do periodo deve ser antes do fim';
    END IF;

    SELECT AVG(valor) INTO media FROM leitura WHERE id_sensor = p_id_sensor
    AND data_hora >= inicio_procura AND data_hora <fim_procura;
    RETURN media;
END;
$$ LANGUAGE plpgsql;

-- funcao que verifica o valor da leitura contra os limites do sensor
-- retorna a flag: 1 = fora dos limites (gera alerta), 0 = dentro
-- obs: no rascunho era raise exception, mas exception cancela o INSERT da leitura
-- e o alerta nunca ia ser gerado, entao virou raise notice + flag

CREATE OR REPLACE FUNCTION fn_verifica_leitura(l_id_sensor INTEGER, l_valor NUMERIC)
RETURNS INTEGER
AS $$
DECLARE li sensor.limite_inferior%TYPE;
    ls     sensor.limite_superior%TYPE;
BEGIN

    SELECT limite_inferior, limite_superior INTO li, ls FROM sensor WHERE id_sensor = l_id_sensor;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'operacao invalida: sensor nao existe';
    END IF;
--avisos
    IF l_valor < li THEN
        RAISE NOTICE 'erro: valor abaixo do limite';
        RETURN 1;

    ELSIF l_valor > ls THEN
        RAISE NOTICE 'erro: valor acima do limite';
        RETURN 1;
    ELSE
        RETURN 0; -- tudo ok
    END IF;
END;
$$ LANGUAGE plpgsql;


-- funcao que define a qualidade da leitura
--   escolhemos uma faixa = de 0,85*media ate 1,15*media para trabalhar a definicao de qualidade
--   media é a media dos limites = (limite_sup + limite_inf) / 2
-- estavel é valor dentro da faixa de 15prct em volta da media dos limites, prox do centro
-- fora da faixa é instavel, ja que estaria longe do centro
CREATE OR REPLACE FUNCTION fn_check_qualidade_leitura() RETURNS TRIGGER
AS $$
DECLARE
    media_limites NUMERIC(5,2);
    menor NUMERIC(5,2); -- menor_desvio_limites
    maior NUMERIC(5,2); -- maior_desvio_limites
    li sensor.limite_inferior%TYPE;
    ls sensor.limite_superior%TYPE;
BEGIN
    SELECT limite_inferior, limite_superior INTO li, ls FROM sensor WHERE id_sensor = NEW.id_sensor;

    IF NOT FOUND THEN RAISE EXCEPTION 'operacao invalida: nao tem sensor';
    END IF;
--contas
    media_limites = (li + ls) / 2;
    menor = (0.85 * media_limites);
    maior = (1.15 * media_limites);

    IF ((NEW.valor >= menor) AND (NEW.valor <= maior)) THEN
        NEW.qualidade = 'estavel';
    ELSE
        NEW.qualidade = 'instavel';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
--trg que checka os status de qualidade da leitura
DROP TRIGGER IF EXISTS trg_check_qualidade_leitura ON leitura;
CREATE TRIGGER trg_check_qualidade_leitura
BEFORE INSERT ON leitura
FOR EACH ROW EXECUTE FUNCTION fn_check_qualidade_leitura();



-------------------------------------------------------------------------------------------
-- ALERTA

-- funcao que calcula a severidade a partir de quanto o valor passou do limite
--   acima:  critica >= 1,25*ls 
-- alta [1,10; 1,25[ 
-- media [1,03; 1,1[
 --  baixa > ls
--   abaixo: critica <= 0,75*li | alta <= 0,90*li | media <= 0,97*li | baixa < li
--   dentro dos limites: nula
CREATE OR REPLACE FUNCTION fn_check_severidade_alerta(p_id_sensor INTEGER, p_valor NUMERIC)
RETURNS VARCHAR
AS $$
DECLARE li sensor.limite_inferior%TYPE;
ls         sensor.limite_superior%TYPE;
BEGIN
    SELECT limite_inferior, limite_superior INTO li, ls FROM sensor WHERE id_sensor = p_id_sensor;

    IF NOT FOUND THEN
    RAISE EXCEPTION 'operacao invalida: sensor % nao existe', p_id_sensor;
    END IF;
--checagem das possibilidades uma a uma
    IF p_valor >= li AND p_valor <= ls THEN RETURN 'nula';
    END IF;

    IF p_valor > ls THEN
        IF p_valor >= 1.25 *    ls THEN RETURN 'critica';
        ELSIF p_valor >= 1.10 * ls THEN RETURN 'alta';
        ELSIF p_valor >= 1.03 * ls THEN RETURN 'media';
        ELSE
            RETURN 'baixa';
        END IF;

    ELSE
        IF p_valor <= 0.75    * li THEN RETURN 'critica';
        ELSIF p_valor <= 0.90 * li THEN RETURN 'alta';
        ELSIF p_valor <= 0.97 * li THEN RETURN 'media';
        ELSE
            RETURN 'baixa';
        END IF;
    END IF;
END;
$$ LANGUAGE plpgsql;

-- funcao que converte a flag da fn_verifica_leitura no status do alerta
--gera o alerta depois de inserir a leitura
--alerta fora dos limites, ok quando resolver o alerta é atualizado depois
CREATE OR REPLACE FUNCTION fn_gera_alerta() RETURNS TRIGGER
AS $$
DECLARE flag_verifica_leitura INTEGER;

BEGIN
    flag_verifica_leitura = fn_verifica_leitura(NEW.id_sensor, NEW.valor);
    IF flag_verifica_leitura = 1 THEN --return é o insert
    INSERT INTO alerta (data_hora, severidade, descricao, status, id_leitura)
     VALUES (NEW.data_hora, fn_check_severidade_alerta(NEW.id_sensor, NEW.valor), 'alerta gerado automaticamente', 'alerta', NEW.id_leitura);
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_gera_alerta ON leitura; --é na leitura porque é de onde vem osdados
CREATE TRIGGER trg_gera_alerta
AFTER INSERT ON leitura
FOR EACH ROW EXECUTE FUNCTION fn_gera_alerta();


--==========
