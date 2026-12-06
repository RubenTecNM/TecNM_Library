-- ============================================================================
-- Fase 5: Auditoría y Triggers (PostgreSQL)
-- Tabla: audit_log | Entidades críticas: book, loan, borrower
-- ============================================================================

CREATE TABLE IF NOT EXISTS audit_log (
    id BIGSERIAL PRIMARY KEY,
    table_name VARCHAR(64) NOT NULL,
    operation VARCHAR(10) NOT NULL CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE')),
    record_id INTEGER,
    old_data JSONB,
    new_data JSONB,
    changed_by VARCHAR(100) NOT NULL DEFAULT current_user,
    changed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_audit_log_table_changed_at
    ON audit_log (table_name, changed_at DESC);

CREATE OR REPLACE FUNCTION fn_audit_log_trigger()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_record_id INTEGER;
    v_old_data JSONB;
    v_new_data JSONB;
BEGIN
    IF (TG_OP = 'INSERT') THEN
        v_record_id := NEW.id;
        v_old_data := NULL;
        v_new_data := to_jsonb(NEW);
    ELSIF (TG_OP = 'UPDATE') THEN
        v_record_id := NEW.id;
        v_old_data := to_jsonb(OLD);
        v_new_data := to_jsonb(NEW);
    ELSIF (TG_OP = 'DELETE') THEN
        v_record_id := OLD.id;
        v_old_data := to_jsonb(OLD);
        v_new_data := NULL;
    END IF;

    INSERT INTO audit_log (
        table_name,
        operation,
        record_id,
        old_data,
        new_data,
        changed_by,
        changed_at
    )
    VALUES (
        TG_TABLE_NAME,
        TG_OP,
        v_record_id,
        v_old_data,
        v_new_data,
        current_user,
        CURRENT_TIMESTAMP
    );

    IF (TG_OP = 'DELETE') THEN
        RETURN OLD;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_audit_log_book ON book;
CREATE TRIGGER trg_audit_log_book
    AFTER INSERT OR UPDATE OR DELETE ON book
    FOR EACH ROW
    EXECUTE FUNCTION fn_audit_log_trigger();

DROP TRIGGER IF EXISTS trg_audit_log_loan ON loan;
CREATE TRIGGER trg_audit_log_loan
    AFTER INSERT OR UPDATE OR DELETE ON loan
    FOR EACH ROW
    EXECUTE FUNCTION fn_audit_log_trigger();

DROP TRIGGER IF EXISTS trg_audit_log_borrower ON borrower;
CREATE TRIGGER trg_audit_log_borrower
    AFTER INSERT OR UPDATE OR DELETE ON borrower
    FOR EACH ROW
    EXECUTE FUNCTION fn_audit_log_trigger();
