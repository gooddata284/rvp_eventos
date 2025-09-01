-- Habilita schema e cria o módulo /api/v1 com handlers básicos
-- Execute com um usuário que possa chamar ORDS.ENABLE_SCHEMA (muitas vezes via SYS/DBA ou ORDS_ADMIN).
BEGIN
  ORDS.ENABLE_SCHEMA(
    p_enabled             => TRUE,
    p_schema              => USER,
    p_url_mapping_type    => 'BASE_PATH',
    p_url_mapping_pattern => 'api',
    p_auto_rest_auth      => FALSE
  );
  COMMIT;
END;
/
-- Módulo
BEGIN
  ORDS.DEFINE_MODULE(
    p_module_name    => 'votacao.v1',
    p_base_path      => '/v1/',
    p_items_per_page => 50
  );
  -- Templates
  ORDS.DEFINE_TEMPLATE( p_module_name => 'votacao.v1', p_pattern => 'events' );
  ORDS.DEFINE_TEMPLATE( p_module_name => 'votacao.v1', p_pattern => 'events/:id' );
  ORDS.DEFINE_TEMPLATE( p_module_name => 'votacao.v1', p_pattern => 'events/:id/people' );
  ORDS.DEFINE_TEMPLATE( p_module_name => 'votacao.v1', p_pattern => 'events/:id/roster' );
  ORDS.DEFINE_TEMPLATE( p_module_name => 'votacao.v1', p_pattern => 'events/:id/checkin' );
  ORDS.DEFINE_TEMPLATE( p_module_name => 'votacao.v1', p_pattern => 'people' );

  -- GET /events
  ORDS.DEFINE_HANDLER(
    p_module_name => 'votacao.v1',
    p_pattern     => 'events',
    p_method      => 'GET',
    p_source_type => ORDS.SOURCE_TYPE_COLLECTION_FEED,
    p_source      => q'[
      SELECT e.evento_id as "id",
             e.nome      as "nome",
             TO_CHAR(e.dt_inicio, 'YYYY-MM-DD"T"HH24:MI:SS') as "dt_inicio",
             TO_CHAR(e.dt_fim,    'YYYY-MM-DD"T"HH24:MI:SS') as "dt_fim",
             e.status    as "status"
        FROM gd_evento e
        ORDER BY e.evento_id DESC
    ]'
  );

  -- POST /events  {nome, dt_inicio, dt_fim?}
  ORDS.DEFINE_HANDLER(
    p_module_name => 'votacao.v1',
    p_pattern     => 'events',
    p_method      => 'POST',
    p_source_type => ORDS.SOURCE_TYPE_PLSQL,
    p_source      => q'[
      DECLARE
        j   JSON_OBJECT_T := JSON_OBJECT_T(:body);
        v_nome      VARCHAR2(200) := j.get_string('nome');
        v_dt_inicio VARCHAR2(50)  := j.get_string('dt_inicio');
        v_dt_fim    VARCHAR2(50)  := CASE WHEN j.has('dt_fim') THEN j.get_string('dt_fim') ELSE NULL END;
      BEGIN
        INSERT INTO gd_evento (nome, dt_inicio, dt_fim, status)
        VALUES (v_nome, TO_TIMESTAMP(v_dt_inicio,'YYYY-MM-DD"T"HH24:MI:SS'), 
                      CASE WHEN v_dt_fim IS NULL THEN NULL ELSE TO_TIMESTAMP(v_dt_fim,'YYYY-MM-DD"T"HH24:MI:SS') END,
                      'OPEN');
        COMMIT;
        :status := 201;
      END;
    ]'
  );

  -- GET /people
  ORDS.DEFINE_HANDLER(
    p_module_name => 'votacao.v1',
    p_pattern     => 'people',
    p_method      => 'GET',
    p_source_type => ORDS.SOURCE_TYPE_COLLECTION_FEED,
    p_source      => q'[
      SELECT p.pessoa_id as "id",
             p.nome      as "nome",
             p.codigo    as "codigo",
             p.ativo     as "ativo"
        FROM gd_pessoa p
        ORDER BY p.nome
    ]'
  );

  -- POST /people {nome, codigo}
  ORDS.DEFINE_HANDLER(
    p_module_name => 'votacao.v1',
    p_pattern     => 'people',
    p_method      => 'POST',
    p_source_type => ORDS.SOURCE_TYPE_PLSQL,
    p_source      => q'[
      DECLARE
        j JSON_OBJECT_T := JSON_OBJECT_T(:body);
      BEGIN
        INSERT INTO gd_pessoa (nome, codigo) VALUES ( j.get_string('nome'), j.get_string('codigo') );
        COMMIT;
        :status := 201;
      END;]'
  );

  -- POST /events/:id/people  {codigo}
  ORDS.DEFINE_HANDLER(
    p_module_name => 'votacao.v1',
    p_pattern     => 'events/:id/people',
    p_method      => 'POST',
    p_source_type => ORDS.SOURCE_TYPE_PLSQL,
    p_source      => q'[
      DECLARE
        j       JSON_OBJECT_T := JSON_OBJECT_T(:body);
        v_id    NUMBER        := TO_NUMBER(:id);
        v_codigo VARCHAR2(50) := j.get_string('codigo');
        v_pid   NUMBER;
      BEGIN
        SELECT pessoa_id INTO v_pid FROM gd_pessoa WHERE codigo = v_codigo AND ativo = 'S';
        INSERT INTO gd_evento_part (evento_id, pessoa_id, codigo) VALUES (v_id, v_pid, v_codigo);
        COMMIT;
        :status := 201;
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          :status := 404;
      END;]'
  );

  -- GET /events/:id/roster
  ORDS.DEFINE_HANDLER(
    p_module_name => 'votacao.v1',
    p_pattern     => 'events/:id/roster',
    p_method      => 'GET',
    p_source_type => ORDS.SOURCE_TYPE_COLLECTION_FEED,
    p_source      => q'[
      SELECT p.pessoa_id as "pessoa_id",
             p.nome      as "nome",
             p.codigo    as "codigo",
             ep.presente as "presente",
             TO_CHAR(ep.checkin_at, 'YYYY-MM-DD"T"HH24:MI:SS') as "checkin_at"
        FROM gd_evento_part ep
        JOIN gd_pessoa p ON p.pessoa_id = ep.pessoa_id
       WHERE ep.evento_id = TO_NUMBER(:id)
       ORDER BY UPPER(p.nome)
    ]'
  );

  -- POST /events/:id/checkin {codigo, presente}
  ORDS.DEFINE_HANDLER(
    p_module_name => 'votacao.v1',
    p_pattern     => 'events/:id/checkin',
    p_method      => 'POST',
    p_source_type => ORDS.SOURCE_TYPE_PLSQL,
    p_source      => q'[
      DECLARE
        j         JSON_OBJECT_T := JSON_OBJECT_T(:body);
        v_id      NUMBER        := TO_NUMBER(:id);
        v_codigo  VARCHAR2(50)  := j.get_string('codigo');
        v_pres    VARCHAR2(1)   := CASE WHEN j.get_boolean('presente') THEN 'S' ELSE 'N' END;
      BEGIN
        UPDATE gd_evento_part ep
           SET ep.presente   = v_pres,
               ep.checkin_at = CASE WHEN v_pres = 'S' THEN SYSTIMESTAMP ELSE NULL END
         WHERE ep.evento_id = v_id
           AND ep.codigo    = v_codigo;
        IF SQL%ROWCOUNT = 0 THEN
          :status := 404;
        ELSE
          COMMIT;
          :status := 200;
        END IF;
      END;]'
  );

  -- Publica o módulo
  ORDS.PUBLISH_MODULE('votacao.v1');
  COMMIT;
END;
/
-- CORS por módulo: ajuste a origem do seu front (opcional, recomendado)
BEGIN
  ORDS.SET_MODULE_ORIGINS_ALLOWED(
    p_module_name     => 'votacao.v1',
    p_origins_allowed => 'http://localhost,https://localhost,https://SEU_USUARIO.github.io'
  );
  COMMIT;
END;
/
