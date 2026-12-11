-- ============================================================================
-- Editorial normalizada + edición obligatoria en instalaciones existentes.
-- Uso: psql "$DATABASE_URL" -f database/scripts/apply-publisher-edition.sql
-- Idempotente: crea el catálogo Publisher, agrega Book.edition y
-- Book.publisher_id (FK obligatoria), asigna editorial a cada libro (la que
-- ya venía explícita en author/note; al resto del acervo de prueba se le
-- asigna una editorial del catálogo por hash de folio) y extrae la edición
-- de la nota cuando esta la contenía. Requiere tablas existentes (Book).
-- ============================================================================

CREATE TABLE IF NOT EXISTS Publisher (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    idUserCreate INT NOT NULL DEFAULT 1,
    dateCreate TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    idUserUpdate INT NULL,
    dateUpdate TIMESTAMP NULL,
    idUserDelete INT NULL,
    dateDelete TIMESTAMP NULL,
    idStatus BIT(1) NOT NULL DEFAULT B'1'
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_publisher_name ON Publisher (name);

-- El trigger de auditoría se crea ANTES de insertar el catálogo para que
-- estas inserciones también queden en AuditLog (si la función de auditoría
-- aún no existe en el volumen, se crea al final como antes).
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_proc WHERE proname = 'fn_register_audit_log') THEN
        DROP TRIGGER IF EXISTS trg_audit_publisher ON Publisher;
        CREATE TRIGGER trg_audit_publisher
            AFTER INSERT OR UPDATE OR DELETE ON Publisher
            FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();
    END IF;
END $$;

INSERT INTO Publisher (id, name, idUserCreate, dateCreate, idStatus) VALUES
(1, 'Sin editorial registrada', 1, CURRENT_TIMESTAMP, B'1'),
(2, 'Editorial Trillas', 1, CURRENT_TIMESTAMP, B'1'),
(3, 'Encyclopaedia Britannica Publishers, Inc.', 1, CURRENT_TIMESTAMP, B'1'),
(4, 'Barsa International Publishers, Inc.', 1, CURRENT_TIMESTAMP, B'1'),
(5, 'Ediciones Delma', 1, CURRENT_TIMESTAMP, B'1'),
(6, 'Ediciones Fiscales ISEF', 1, CURRENT_TIMESTAMP, B'1'),
(7, 'Editorial Porrúa', 1, CURRENT_TIMESTAMP, B'1'),
(8, 'Ediciones ALF', 1, CURRENT_TIMESTAMP, B'1'),
(9, 'Anaya Editores', 1, CURRENT_TIMESTAMP, B'1'),
(10, 'Editores HORCASITAS', 1, CURRENT_TIMESTAMP, B'1'),
(11, 'Editorial Berbera', 1, CURRENT_TIMESTAMP, B'1'),
(12, 'Editores Anaya', 1, CURRENT_TIMESTAMP, B'1'),
(13, 'Lazcano Garza Editores', 1, CURRENT_TIMESTAMP, B'1'),
(14, 'Cultural, S. A.', 1, CURRENT_TIMESTAMP, B'1'),
(15, 'Limusa', 1, CURRENT_TIMESTAMP, B'1'),
(16, 'Promexa', 1, CURRENT_TIMESTAMP, B'1'),
(17, 'Larousse', 1, CURRENT_TIMESTAMP, B'1'),
(18, 'SISTA', 1, CURRENT_TIMESTAMP, B'1'),
(19, 'Interpac', 1, CURRENT_TIMESTAMP, B'1')
ON CONFLICT (name) DO NOTHING;
SELECT setval('Publisher_id_seq', (SELECT MAX(id) FROM Publisher));

ALTER TABLE Book ADD COLUMN IF NOT EXISTS edition VARCHAR(100) NOT NULL DEFAULT 'Sin edición registrada';
ALTER TABLE Book ADD COLUMN IF NOT EXISTS publisher_id INT NOT NULL DEFAULT 1;
UPDATE Book SET publisher_id = 1 WHERE publisher_id IS NULL OR publisher_id = 0;
UPDATE Book SET edition = 'Sin edición registrada' WHERE edition IS NULL OR btrim(edition) = '';

-- Editorial explícita en el campo author histórico.
UPDATE Book b
SET publisher_id = p.id
FROM Publisher p
WHERE b.publisher_id = 1
  AND p.name <> 'Sin editorial registrada'
  AND (lower(btrim(b.author)) = lower(p.name) OR lower(btrim(b.author)) = lower(p.name || '.'));

-- Libros registrados desde la UI: la nota traía «Edición • Editorial • ISBN».
DO $$
DECLARE
    r RECORD;
    segs TEXT[];
    i INT;
    pub TEXT;
    pid INT;
BEGIN
    FOR r IN SELECT id, note FROM Book WHERE note IS NOT NULL AND note LIKE '%•%' LOOP
        segs := string_to_array(r.note, '•');
        FOR i IN 1 .. COALESCE(array_length(segs, 1), 0) - 1 LOOP
            IF segs[i] ILIKE '%edición%' THEN
                pub := regexp_replace(btrim(segs[i + 1]), '\.$', '');
                IF pub <> '' AND pub NOT ILIKE '%ISBN%' THEN
                    INSERT INTO Publisher (name, idUserCreate, dateCreate, idStatus)
                    VALUES (pub, 1, CURRENT_TIMESTAMP, B'1')
                    ON CONFLICT (name) DO NOTHING;
                    SELECT id INTO pid FROM Publisher WHERE name = pub;
                    UPDATE Book SET publisher_id = pid WHERE id = r.id;
                END IF;
                UPDATE Book
                SET edition = regexp_replace(btrim(segs[i]), '\.$', '')
                WHERE id = r.id AND edition = 'Sin edición registrada';
                EXIT;
            END IF;
        END LOOP;
    END LOOP;
END $$;

-- Edición suelta en la nota (sin separadores), como en el acervo histórico.
UPDATE Book
SET edition = regexp_replace(btrim(note), '\.$', '')
WHERE edition = 'Sin edición registrada'
  AND note IS NOT NULL AND note NOT LIKE '%•%' AND note ILIKE '%Edición%';

-- Libros que aún quedaron con el marcador (acervo de prueba sin editorial
-- explícita): se asigna una editorial del catálogo de forma determinista
-- por folio (hash), reproducible si el script se vuelve a ejecutar.
WITH reales AS (
    SELECT id,
           (row_number() OVER (ORDER BY id) - 1) AS rn,
           count(*) OVER () AS total
    FROM Publisher
    WHERE name <> 'Sin editorial registrada'
)
UPDATE Book b
SET publisher_id = r.id
FROM reales r
WHERE b.publisher_id = 1
  AND r.rn = abs(hashtext(b.folio)) % r.total;

ALTER TABLE Book ALTER COLUMN edition SET NOT NULL;
ALTER TABLE Book ALTER COLUMN publisher_id SET NOT NULL;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_book_publisher') THEN
        ALTER TABLE Book
            ADD CONSTRAINT fk_book_publisher
            FOREIGN KEY (publisher_id) REFERENCES Publisher(id)
            ON UPDATE CASCADE ON DELETE RESTRICT;
    END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_book_publisher ON Book (publisher_id);
CREATE INDEX IF NOT EXISTS idx_book_edition ON Book (edition);

DROP TRIGGER IF EXISTS trg_audit_publisher ON Publisher;
CREATE TRIGGER trg_audit_publisher
    AFTER INSERT OR UPDATE OR DELETE ON Publisher
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

-- Las editoriales que ya existían antes de crear el trigger (corridas
-- anteriores de esta migración) se tocan una vez para que también queden
-- registradas en AuditLog; en corridas nuevas el INSERT ya las audita.
UPDATE Publisher SET dateUpdate = CURRENT_TIMESTAMP;
