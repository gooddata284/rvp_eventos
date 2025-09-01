# Kit de Votação/Presença com Oracle + ORDS + Frontend

## Componentes
- **db/schema.sql**: Tabelas e índices (Oracle 19c).
- **db/sample_data.sql**: Dados de exemplo.
- **db/ords_setup.sql**: Habilita ORDS, cria módulo `/api/v1` e endpoints.
- **web/**: Site estático para cadastro e check-in de presença.

## Fluxo sugerido
1. **Banco**: execute `db/schema.sql` no seu schema.
2. **Dados de exemplo**: execute `db/sample_data.sql` (opcional).
3. **ORDS**: execute `db/ords_setup.sql` com um usuário que tenha privilégios para `ORDS.ENABLE_SCHEMA` (ou peça a um DBA).  
   O módulo será publicado em `/api/v1` (ex.: `https://SEU-SERVIDOR-ORDS/<pool>/api/v1/...`).
4. **CORS**: ajuste origens permitidas no módulo com `ORDS.SET_MODULE_ORIGINS_ALLOWED` se o front estiver em outro domínio.
5. **Frontend**: publique a pasta `web/` no GitHub Pages ou outro host estático. Edite `web/assets/js/config.js` com a URL base da sua API.

## Endpoints (resumo)
- `GET    /api/v1/events` — lista eventos
- `POST   /api/v1/events` — cria evento `{nome, dt_inicio, dt_fim?}`
- `GET    /api/v1/people` — lista pessoas
- `POST   /api/v1/people` — cria pessoa `{nome, codigo}`
- `POST   /api/v1/events/:id/people` — adiciona pessoa por `codigo` ao evento
- `GET    /api/v1/events/:id/roster` — lista participantes do evento
- `POST   /api/v1/events/:id/checkin` — marca presença `{codigo, presente}`

## Segurança
- Este kit cria endpoints **sem autenticação** para facilitar o teste. Em produção, crie **Privilégios/Roles** no ORDS ou use OAuth2/Basic.  
- Restrinja CORS ao(s) domínio(s) do seu front.

## Compasso rápido
- Teste com `curl`:
```
curl -X GET  $BASE/api/v1/events
curl -X POST $BASE/api/v1/people  -H "Content-Type: application/json" -d '{"nome":"Ana","codigo":"A001"}'
curl -X POST $BASE/api/v1/events  -H "Content-Type: application/json" -d '{"nome":"Assembleia","dt_inicio":"2025-09-02T14:00:00"}'
curl -X POST $BASE/api/v1/events/1/people   -H "Content-Type: application/json" -d '{"codigo":"A001"}'
curl -X POST $BASE/api/v1/events/1/checkin  -H "Content-Type: application/json" -d '{"codigo":"A001","presente":true}'
```
