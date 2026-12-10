-- Historial de auditoría en instalaciones existentes (idempotente).
-- Uso: psql "$DATABASE_URL" -f database/scripts/apply-audit-history.sql
-- Agrega las columnas de actor a AuditLog, actualiza la función de triggers
-- para leer la sesión (app.actor_id/app.actor_name/app.actor_email) y crea
-- los triggers faltantes para auditar todas las tablas del módulo.

ALTER TABLE AuditLog ADD COLUMN IF NOT EXISTS actor_id VARCHAR(80) NULL;
ALTER TABLE AuditLog ADD COLUMN IF NOT EXISTS actor_name VARCHAR(200) NULL;
ALTER TABLE AuditLog ADD COLUMN IF NOT EXISTS actor_email VARCHAR(200) NULL;

CREATE OR REPLACE FUNCTION fn_register_audit_log()
RETURNS TRIGGER AS $$
DECLARE
    v_record_id INT;
    v_user_id INT := 1;
    v_old_json JSONB := NULL;
    v_new_json JSONB := NULL;
    v_actor_id VARCHAR(80) := NULLIF(current_setting('app.actor_id', true), '');
    v_actor_name VARCHAR(200) := NULLIF(current_setting('app.actor_name', true), '');
    v_actor_email VARCHAR(200) := NULLIF(current_setting('app.actor_email', true), '');
BEGIN
    IF (TG_OP = 'INSERT') THEN
        v_new_json := to_jsonb(NEW);
        v_record_id := (v_new_json->>'id')::INT;
        v_user_id := COALESCE((v_new_json->>'idusercreate')::INT, 1);
    ELSIF (TG_OP = 'UPDATE') THEN
        v_old_json := to_jsonb(OLD);
        v_new_json := to_jsonb(NEW);
        v_record_id := (v_new_json->>'id')::INT;
        v_user_id := COALESCE((v_new_json->>'iduserupdate')::INT, (v_new_json->>'idusercreate')::INT, 1);
    ELSIF (TG_OP = 'DELETE') THEN
        v_old_json := to_jsonb(OLD);
        v_record_id := (v_old_json->>'id')::INT;
        v_user_id := COALESCE((v_old_json->>'iduserdelete')::INT, (v_old_json->>'idusercreate')::INT, 1);
    END IF;

    INSERT INTO AuditLog (
        table_name,
        record_id,
        operation,
        institutional_user_id,
        actor_id,
        actor_name,
        actor_email,
        db_user,
        operation_date,
        old_data,
        new_data
    ) VALUES (
        TG_TABLE_NAME,
        v_record_id,
        TG_OP,
        v_user_id,
        v_actor_id,
        v_actor_name,
        v_actor_email,
        CURRENT_USER,
        CURRENT_TIMESTAMP,
        v_old_json,
        v_new_json
    );

    IF (TG_OP = 'DELETE') THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_audit_book ON Book;
CREATE TRIGGER trg_audit_book
    AFTER INSERT OR UPDATE OR DELETE ON Book
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

DROP TRIGGER IF EXISTS trg_audit_loan ON Loan;
CREATE TRIGGER trg_audit_loan
    AFTER INSERT OR UPDATE OR DELETE ON Loan
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

DROP TRIGGER IF EXISTS trg_audit_user_access ON user_access;
CREATE TRIGGER trg_audit_user_access
    AFTER INSERT OR UPDATE OR DELETE ON user_access
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

DROP TRIGGER IF EXISTS trg_audit_visit ON Visit;
CREATE TRIGGER trg_audit_visit
    AFTER INSERT OR UPDATE OR DELETE ON Visit
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

DROP TRIGGER IF EXISTS trg_audit_bookstatus ON BookStatus;
CREATE TRIGGER trg_audit_bookstatus
    AFTER INSERT OR UPDATE OR DELETE ON BookStatus
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

DROP TRIGGER IF EXISTS trg_audit_shelf ON Shelf;
CREATE TRIGGER trg_audit_shelf
    AFTER INSERT OR UPDATE OR DELETE ON Shelf
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

DROP TRIGGER IF EXISTS trg_audit_topic ON Topic;
CREATE TRIGGER trg_audit_topic
    AFTER INSERT OR UPDATE OR DELETE ON Topic
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

DROP TRIGGER IF EXISTS trg_audit_author ON Author;
CREATE TRIGGER trg_audit_author
    AFTER INSERT OR UPDATE OR DELETE ON Author
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

DROP TRIGGER IF EXISTS trg_audit_major ON Major;
CREATE TRIGGER trg_audit_major
    AFTER INSERT OR UPDATE OR DELETE ON Major
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

DROP TRIGGER IF EXISTS trg_audit_service ON Service;
CREATE TRIGGER trg_audit_service
    AFTER INSERT OR UPDATE OR DELETE ON Service
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

DROP TRIGGER IF EXISTS trg_audit_role ON Role;
CREATE TRIGGER trg_audit_role
    AFTER INSERT OR UPDATE OR DELETE ON Role
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

DROP TRIGGER IF EXISTS trg_audit_book_author ON Book_Author;
CREATE TRIGGER trg_audit_book_author
    AFTER INSERT OR UPDATE OR DELETE ON Book_Author
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

DROP TRIGGER IF EXISTS trg_audit_book_topic ON Book_Topic;
CREATE TRIGGER trg_audit_book_topic
    AFTER INSERT OR UPDATE OR DELETE ON Book_Topic
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();
