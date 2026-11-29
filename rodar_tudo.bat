@echo off
chcp 65001 >nul
set PGCLIENTENCODING=UTF8
cd /d "%~dp0"

echo ==========================================
echo  SMI - cria o banco e carrega tudo
echo ==========================================
echo.

rem procura o psql.exe dentro de C:\Program Files\PostgreSQL\
set PSQL=
for /d %%D in ("C:\Program Files\PostgreSQL\*") do if exist "%%D\bin\psql.exe" set PSQL=%%D\bin\psql.exe

if "%PSQL%"=="" goto sem_psql

echo Usando: %PSQL%
echo.
set PGUSER=postgres
set /p PGPASSWORD=Senha do usuario postgres: 
echo.

rem cria o banco industrial so se ainda nao existir
"%PSQL%" -d postgres -tAc "select 1 from pg_database where datname='industrial'" | find "1" >nul
if errorlevel 1 "%PSQL%" -d postgres -c "create database industrial"

rem roda todos os sql\0*.sql em ordem (01, 02, 03...)
for %%F in (sql\0*.sql) do call :rodar "%%F" || goto erro

echo.
echo --- conferencia ---
"%PSQL%" -d industrial -c "select (select count(*) from leitura) as leituras, (select count(*) from alerta) as alertas, (select count(*) from equipamento) as equipamentos"

echo.
echo ==========================================
echo  PRONTO. Banco industrial criado.
echo  Deve aparecer: leituras = 2424, alertas = 12, equipamentos = 9
echo ==========================================
pause
exit /b 0

:rodar
echo.
echo --- rodando %~1 ---
rem a 06 (consultas) mostra muito resultado, entao so roda sem mostrar
if /i "%~nx1"=="06_consultas.sql" (
    "%PSQL%" -d industrial -v ON_ERROR_STOP=1 -q -f "%~1" >nul
) else (
    "%PSQL%" -d industrial -v ON_ERROR_STOP=1 -q -f "%~1"
)
exit /b %errorlevel%

:sem_psql
echo Nao achei o psql.exe em C:\Program Files\PostgreSQL\
echo Confere se o PostgreSQL esta instalado.
pause
exit /b 1

:erro
echo.
echo ==========================================
echo  DEU ERRO. Tira print dessa tela e manda.
echo  (senha errada tambem cai aqui)
echo ==========================================
pause
exit /b 1
