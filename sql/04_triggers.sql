-- Triggers (alerta automático em leitura fora dos limites)
-- Parte 2
-- Ordem de execução: arquivos sql/0*.sql em sequência
---------------------------------------------------------
--triggers em ordem de aparciao das funçoes em 03_funcoes

--tabela de equipamento
--trg da data do equipamento
DROP TRIGGER IF EXISTS trg_check_data_equip on equipamento;
CREATE TRIGGER trg_check_data_equip
BEFORE INSERT OR UPDATE ON equipamento
FOR EACH ROW EXECUTE FUNCTION fn_check_data_equip();

--trigger de status do equiapamento
DROP TRIGGER IF EXISTS trg_check_status_equip on equipamento;
CREATE TRIGGER trg_check_status_equip
BEFORE UPDATE ON equipamento
FOR EACH ROW EXECUTE FUNCTION fn_check_status_equip();

--------------------------------------
--tabela de manutençao
--trg chamar funcao de checagem de data de mantuençao
DROP TRIGGER IF EXISTS trg_check_data_manut on manutencao;
CREATE TRIGGER trg_check_data_manut
BEFORE INSERT OR UPDATE ON manutencao
FOR EACH ROW EXECUTE FUNCTION fn_check_data_manut();

-----------------------------------------
--tabela de leitura
--trg que checka os status de qualidade da leitura
DROP TRIGGER IF EXISTS trg_check_qualidade_leitura ON leitura;
CREATE TRIGGER trg_check_qualidade_leitura
BEFORE INSERT ON leitura
FOR EACH ROW EXECUTE FUNCTION fn_check_qualidade_leitura();

---------------------------------------------
--tabela de alerta
--trg que gera alerta

DROP TRIGGER IF EXISTS trg_gera_alerta ON leitura; --é na leitura porque é de onde vem osdados
CREATE TRIGGER trg_gera_alerta
AFTER INSERT ON leitura
FOR EACH ROW EXECUTE FUNCTION fn_gera_alerta();

