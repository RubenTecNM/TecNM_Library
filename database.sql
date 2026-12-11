-- ============================================================================
-- Sistema de Biblioteca del TecNM Campus Monclova
-- Script de Creación y Población de Base de Datos PostgreSQL
-- Orden: (A) DROP en orden inverso, (B) CREATE TABLE 1-13 en orden de dependencias,
--        (C) INSERTS 1-12 en el mismo orden (obligatorios: Topic, Book, Major, user_access),
--        (D) AuditLog particionada + triggers 14 tablas, (E) vistas analíticas.
-- Solo se ejecuta en volumen nuevo; en volúmenes existentes aplicar
-- database/scripts/apply-audit-history.sql y database/scripts/seed-required.sql.
-- ============================================================================

-- Eliminar vistas, triggers y tablas en orden inverso si ya existen para evitar conflictos de FK
DROP VIEW IF EXISTS vw_attendance_summary_by_type CASCADE;
DROP VIEW IF EXISTS vw_active_loans_detail CASCADE;
DROP VIEW IF EXISTS vw_inventory_metrics CASCADE;
DROP TABLE IF EXISTS AuditLog CASCADE;
DROP TABLE IF EXISTS Visit CASCADE;
DROP TABLE IF EXISTS Service CASCADE;
DROP TABLE IF EXISTS Book_Topic CASCADE;
DROP TABLE IF EXISTS Book_Author CASCADE;
DROP TABLE IF EXISTS Loan CASCADE;
DROP TABLE IF EXISTS Book CASCADE;
DROP TABLE IF EXISTS Publisher CASCADE;
DROP TABLE IF EXISTS user_access CASCADE;
DROP TABLE IF EXISTS Role CASCADE;
DROP TABLE IF EXISTS Topic CASCADE;
DROP TABLE IF EXISTS Shelf CASCADE;
DROP TABLE IF EXISTS BookStatus CASCADE;
DROP TABLE IF EXISTS Author CASCADE;

-- ----------------------------------------------------------------------------
-- 1. Tabla: BookStatus (Catálogo de Estados de Libros)
-- ----------------------------------------------------------------------------
CREATE TABLE BookStatus (
    id SERIAL PRIMARY KEY,
    name VARCHAR(50) NOT NULL,
    -- Campos de Auditoría Obligatorios
    idUserCreate INT NOT NULL DEFAULT 1,
    dateCreate TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    idUserUpdate INT NULL,
    dateUpdate TIMESTAMP NULL,
    idUserDelete INT NULL,
    dateDelete TIMESTAMP NULL,
    idStatus BIT(1) NOT NULL DEFAULT B'1'
);

-- ----------------------------------------------------------------------------
-- 2. Tabla: Shelf (Estantes / Ubicaciones Físicas)
-- ----------------------------------------------------------------------------
CREATE TABLE Shelf (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    estante_number INT NOT NULL,
    column_number INT NOT NULL,
    level_number INT NOT NULL,
    -- Campos de Auditoría Obligatorios
    idUserCreate INT NOT NULL DEFAULT 1,
    dateCreate TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    idUserUpdate INT NULL,
    dateUpdate TIMESTAMP NULL,
    idUserDelete INT NULL,
    dateDelete TIMESTAMP NULL,
    idStatus BIT(1) NOT NULL DEFAULT B'1',
    CONSTRAINT uq_shelf_location UNIQUE (estante_number, column_number, level_number)
);

-- ----------------------------------------------------------------------------
-- 3. Tabla: Topic (Temas / Áreas de Conocimiento)
-- ----------------------------------------------------------------------------
CREATE TABLE Topic (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    -- Campos de Auditoría Obligatorios
    idUserCreate INT NOT NULL DEFAULT 1,
    dateCreate TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    idUserUpdate INT NULL,
    dateUpdate TIMESTAMP NULL,
    idUserDelete INT NULL,
    dateDelete TIMESTAMP NULL,
    idStatus BIT(1) NOT NULL DEFAULT B'1'
);

-- ----------------------------------------------------------------------------
-- 4. Tabla: Author (Autores)
-- ----------------------------------------------------------------------------
CREATE TABLE Author (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    lastName VARCHAR(100) NOT NULL,
    -- Campos de Auditoría Obligatorios
    idUserCreate INT NOT NULL DEFAULT 1,
    dateCreate TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    idUserUpdate INT NULL,
    dateUpdate TIMESTAMP NULL,
    idUserDelete INT NULL,
    dateDelete TIMESTAMP NULL,
    idStatus BIT(1) NOT NULL DEFAULT B'1'
);

-- ----------------------------------------------------------------------------
-- 5. Tabla: Publisher (Editoriales — catálogo normalizado; la editorial ya
--    NO se guarda en Book.note: el libro referencia este catálogo por FK)
-- ----------------------------------------------------------------------------
CREATE TABLE Publisher (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    -- Campos de Auditoría Obligatorios
    idUserCreate INT NOT NULL DEFAULT 1,
    dateCreate TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    idUserUpdate INT NULL,
    dateUpdate TIMESTAMP NULL,
    idUserDelete INT NULL,
    dateDelete TIMESTAMP NULL,
    idStatus BIT(1) NOT NULL DEFAULT B'1'
);

-- ----------------------------------------------------------------------------
-- 6. Tabla: Book (Libros / Ejemplares del Acervo)
--    edition es obligatoria (p. ej. '8va Edición') y publisher_id apunta al
--    catálogo Publisher; ambos salieron de la nota libre. Los valores por
--    defecto solo cubren filas heredadas sin dato capturado.
-- ----------------------------------------------------------------------------
CREATE TABLE Book (
    id SERIAL PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    note TEXT NULL,
    author VARCHAR(255) NULL,
    edition VARCHAR(100) NOT NULL DEFAULT 'Sin edición registrada',
    publisher_id INT NOT NULL DEFAULT 1,
    folio VARCHAR(50) NOT NULL UNIQUE,
    isbn VARCHAR(13) NULL,
    dewey VARCHAR(50) NOT NULL,
    cutter VARCHAR(50) NOT NULL,
    status_id INT NOT NULL,
    shelf_id INT NOT NULL,
    -- Campos de Auditoría Obligatorios
    idUserCreate INT NOT NULL DEFAULT 1,
    dateCreate TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    idUserUpdate INT NULL,
    dateUpdate TIMESTAMP NULL,
    idUserDelete INT NULL,
    dateDelete TIMESTAMP NULL,
    idStatus BIT(1) NOT NULL DEFAULT B'1',
    -- Llaves Foráneas
    CONSTRAINT fk_book_status FOREIGN KEY (status_id) REFERENCES BookStatus(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_book_shelf FOREIGN KEY (shelf_id) REFERENCES Shelf(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_book_publisher FOREIGN KEY (publisher_id) REFERENCES Publisher(id) ON UPDATE CASCADE ON DELETE RESTRICT
);

-- ----------------------------------------------------------------------------
-- 6. Tabla: Role (Catálogo de Roles del Módulo de Biblioteca)
-- ----------------------------------------------------------------------------
CREATE TABLE Role (
    id SERIAL PRIMARY KEY,
    name VARCHAR(50) NOT NULL UNIQUE,
    description VARCHAR(255) NULL,
    -- Campos de Auditoría Obligatorios
    idUserCreate INT NOT NULL DEFAULT 1,
    dateCreate TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    idUserUpdate INT NULL,
    dateUpdate TIMESTAMP NULL,
    idUserDelete INT NULL,
    dateDelete TIMESTAMP NULL,
    idStatus BIT(1) NOT NULL DEFAULT B'1'
);

-- ----------------------------------------------------------------------------
-- 7. Tabla: user_access (Mapeo de correo institucional LoginControl -> rol de biblioteca)
--    Los usuarios viven en TecNM_LoginControl; aquí solo se autoriza su correo.
--    Los correos no registrados se consideran rol Lector por defecto.
-- ----------------------------------------------------------------------------
CREATE TABLE user_access (
    id SERIAL PRIMARY KEY,
    email VARCHAR(150) NOT NULL UNIQUE,
    role_id INT NOT NULL DEFAULT 3,
    -- Campos de Auditoría Obligatorios
    idUserCreate INT NOT NULL DEFAULT 1,
    dateCreate TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    idUserUpdate INT NULL,
    dateUpdate TIMESTAMP NULL,
    idUserDelete INT NULL,
    dateDelete TIMESTAMP NULL,
    idStatus BIT(1) NOT NULL DEFAULT B'1',
    -- Llaves Foráneas y Restricciones de Integridad
    CONSTRAINT fk_user_access_role FOREIGN KEY (role_id) REFERENCES Role(id) ON UPDATE CASCADE ON DELETE RESTRICT
);
-- ----------------------------------------------------------------------------
-- 8. Tabla: Loan (Préstamos)
-- ----------------------------------------------------------------------------
CREATE TABLE Loan (
    id SERIAL PRIMARY KEY,
    loan_folio VARCHAR(20) NULL UNIQUE,
    book_id INT NOT NULL,
    external_user_id UUID NOT NULL,
    startDate DATE NOT NULL DEFAULT CURRENT_DATE,
    dueDate DATE NOT NULL,
    returnDate DATE NULL,
    responsible VARCHAR(150) NOT NULL,
    -- Campos de Auditoría Obligatorios
    idUserCreate INT NOT NULL DEFAULT 1,
    dateCreate TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    idUserUpdate INT NULL,
    dateUpdate TIMESTAMP NULL,
    idUserDelete INT NULL,
    dateDelete TIMESTAMP NULL,
    idStatus BIT(1) NOT NULL DEFAULT B'1',
    -- Llaves Foráneas (el usuario externo se valida contra LoginControl vía API)
    CONSTRAINT fk_loan_book FOREIGN KEY (book_id) REFERENCES Book(id) ON UPDATE CASCADE ON DELETE RESTRICT
);

-- ----------------------------------------------------------------------------
-- 9. Tabla Intermedia N:M: Book_Author
-- ----------------------------------------------------------------------------
CREATE TABLE Book_Author (
    id SERIAL PRIMARY KEY,
    book_id INT NOT NULL,
    author_id INT NOT NULL,
    -- Campos de Auditoría Obligatorios
    idUserCreate INT NOT NULL DEFAULT 1,
    dateCreate TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    idUserUpdate INT NULL,
    dateUpdate TIMESTAMP NULL,
    idUserDelete INT NULL,
    dateDelete TIMESTAMP NULL,
    idStatus BIT(1) NOT NULL DEFAULT B'1',
    -- Llaves Foráneas y Restricción de Unicidad
    CONSTRAINT fk_ba_book FOREIGN KEY (book_id) REFERENCES Book(id) ON DELETE CASCADE,
    CONSTRAINT fk_ba_author FOREIGN KEY (author_id) REFERENCES Author(id) ON DELETE CASCADE,
    CONSTRAINT uq_book_author UNIQUE (book_id, author_id)
);

-- ----------------------------------------------------------------------------
-- 10. Tabla Intermedia N:M: Book_Topic
-- ----------------------------------------------------------------------------
CREATE TABLE Book_Topic (
    id SERIAL PRIMARY KEY,
    book_id INT NOT NULL,
    topic_id INT NOT NULL,
    -- Campos de Auditoría Obligatorios
    idUserCreate INT NOT NULL DEFAULT 1,
    dateCreate TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    idUserUpdate INT NULL,
    dateUpdate TIMESTAMP NULL,
    idUserDelete INT NULL,
    dateDelete TIMESTAMP NULL,
    idStatus BIT(1) NOT NULL DEFAULT B'1',
    -- Llaves Foráneas y Restricción de Unicidad
    CONSTRAINT fk_bt_book FOREIGN KEY (book_id) REFERENCES Book(id) ON DELETE CASCADE,
    CONSTRAINT fk_bt_topic FOREIGN KEY (topic_id) REFERENCES Topic(id) ON DELETE CASCADE,
    CONSTRAINT uq_book_topic UNIQUE (book_id, topic_id)
);

-- ----------------------------------------------------------------------------
-- 11. Tabla: Service (Catálogo de Servicios de Biblioteca)
-- ----------------------------------------------------------------------------
CREATE TABLE Service (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    description VARCHAR(255) NULL,
    -- Campos de Auditoría Obligatorios
    idUserCreate INT NOT NULL DEFAULT 1,
    dateCreate TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    idUserUpdate INT NULL,
    dateUpdate TIMESTAMP NULL,
    idUserDelete INT NULL,
    dateDelete TIMESTAMP NULL,
    idStatus BIT(1) NOT NULL DEFAULT B'1'
);

-- ----------------------------------------------------------------------------
-- 12. Tabla: Major (Catálogo de Carreras TecNM Campus Monclova)
-- ----------------------------------------------------------------------------
CREATE TABLE Major (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    -- Campos de Auditoría Obligatorios
    idUserCreate INT NOT NULL DEFAULT 1,
    dateCreate TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    idUserUpdate INT NULL,
    dateUpdate TIMESTAMP NULL,
    idUserDelete INT NULL,
    dateDelete TIMESTAMP NULL,
    idStatus BIT(1) NOT NULL DEFAULT B'1'
);

-- ----------------------------------------------------------------------------
-- 13. Tabla: Visit (Registro de Visitas / Uso de Servicios)
-- ----------------------------------------------------------------------------
CREATE TABLE Visit (
    id SERIAL PRIMARY KEY,
    visitor_name VARCHAR(150) NOT NULL,
    visitor_type VARCHAR(20) NOT NULL DEFAULT 'Alumno',
    gender VARCHAR(20) NOT NULL,
    major_id INT NULL,
    librarian_external_id UUID NULL,
    service_id INT NOT NULL,
    entryDate TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    shift VARCHAR(20) NOT NULL DEFAULT 'Matutino',
    notes TEXT NULL,
    -- Campos de Auditoría Obligatorios
    idUserCreate INT NOT NULL DEFAULT 1,
    dateCreate TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    idUserUpdate INT NULL,
    dateUpdate TIMESTAMP NULL,
    idUserDelete INT NULL,
    dateDelete TIMESTAMP NULL,
    idStatus BIT(1) NOT NULL DEFAULT B'1',
    -- Llaves Foráneas y Restricciones
    CONSTRAINT fk_visit_major FOREIGN KEY (major_id) REFERENCES Major(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_visit_service FOREIGN KEY (service_id) REFERENCES Service(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_visit_shift CHECK (shift IN ('Matutino', 'Vespertino')),
    CONSTRAINT chk_visit_visitor_type CHECK (visitor_type IN ('Alumno', 'Docente', 'Administrativo', 'Otro')),
    CONSTRAINT chk_visit_gender CHECK (gender IN ('Masculino', 'Femenino')),
    CONSTRAINT chk_visit_major_by_type CHECK (
        (visitor_type = 'Alumno' AND major_id IS NOT NULL)
        OR
        (visitor_type IN ('Docente', 'Administrativo', 'Otro') AND major_id IS NULL)
    )
);

CREATE INDEX idx_visit_service_entry ON Visit (service_id, entryDate);
CREATE INDEX idx_visit_type_entry ON Visit (visitor_type, entryDate);

-- ============================================================================
-- POBLACIÓN DE DATOS INICIALES Y DE PRUEBA (INSERTS)
-- ============================================================================

-- 1. Catálogo obligatorio de BookStatus
INSERT INTO BookStatus (id, name, idUserCreate, dateCreate, idStatus) VALUES
(1, 'Disponible', 1, CURRENT_TIMESTAMP, B'1'),
(2, 'Prestado', 1, CURRENT_TIMESTAMP, B'1'),
(3, 'En reparación', 1, CURRENT_TIMESTAMP, B'1'),
(4, 'En proceso de baja', 1, CURRENT_TIMESTAMP, B'1'),
(5, 'En catálogo', 1, CURRENT_TIMESTAMP, B'1');
SELECT setval('BookStatus_id_seq', (SELECT MAX(id) FROM BookStatus));

-- 2. Estantes (Shelf) — Todos los 120 estantes consecutivos del 1.1.1 al 8.3.5 (8 estantes × 3 columnas × 5 repisas)
INSERT INTO Shelf (id, name, estante_number, column_number, level_number, idUserCreate, dateCreate, idStatus)
SELECT
    ROW_NUMBER() OVER (ORDER BY r, c, l) AS id,
    'Estante ' || r || '.' || c || '.' || l AS name,
    r AS estante_number,
    c AS column_number,
    l AS level_number,
    1,
    CURRENT_TIMESTAMP,
    B'1'
FROM generate_series(1, 8) AS r
CROSS JOIN generate_series(1, 3) AS c
CROSS JOIN generate_series(1, 5) AS l
ORDER BY r, c, l;
SELECT setval('Shelf_id_seq', (SELECT MAX(id) FROM Shelf));

-- 3. Temas (Topic) — Únicamente los 11 temas reales presentes en el catálogo del Excel
INSERT INTO Topic (id, name, idUserCreate, dateCreate, idStatus) VALUES
(1, 'Ingeniería de Software', 1, CURRENT_TIMESTAMP, B'1'),
(2, 'Bases de Datos', 1, CURRENT_TIMESTAMP, B'1'),
(3, 'Redes de Computadoras', 1, CURRENT_TIMESTAMP, B'1'),
(4, 'Algoritmos y Estructuras de Datos', 1, CURRENT_TIMESTAMP, B'1'),
(5, 'Literatura', 1, CURRENT_TIMESTAMP, B'1'),
(6, 'Derecho y Legislación', 1, CURRENT_TIMESTAMP, B'1'),
(7, 'Economía y Finanzas', 1, CURRENT_TIMESTAMP, B'1'),
(8, 'Energía y Electricidad', 1, CURRENT_TIMESTAMP, B'1'),
(9, 'Enciclopedias y Diccionarios', 1, CURRENT_TIMESTAMP, B'1'),
(10, 'Ingeniería Mecánica y Manufactura', 1, CURRENT_TIMESTAMP, B'1'),
(11, 'Psicología y Desarrollo', 1, CURRENT_TIMESTAMP, B'1');
SELECT setval('Topic_id_seq', (SELECT MAX(id) FROM Topic));

-- 4. Catálogo de Roles del Módulo de Biblioteca (Role)
INSERT INTO Role (id, name, description, idUserCreate, dateCreate, idStatus) VALUES
(1, 'Admin', 'Gestión total del sistema de biblioteca, catálogos, roles y reportes', 1, CURRENT_TIMESTAMP, B'1'),
(2, 'Bibliotecario', 'Gestión operativa de acervo, préstamos, devoluciones y registro de visitas', 1, CURRENT_TIMESTAMP, B'1'),
(3, 'Lector', 'Consulta de catálogo e historial propio de préstamos y visitas', 1, CURRENT_TIMESTAMP, B'1');
SELECT setval('Role_id_seq', (SELECT MAX(id) FROM Role));

-- 5. Accesos por correo institucional (user_access)
--    Admin y Bibliotecario se autorizan aquí; el resto de correos son Lector por defecto.
INSERT INTO user_access (email, role_id, idUserCreate, dateCreate, idStatus) VALUES
('i23050333@monclova.tecnm.mx', 1, 1, CURRENT_TIMESTAMP, B'1'),
('i23050353@monclova.tecnm.mx', 2, 1, CURRENT_TIMESTAMP, B'1')
ON CONFLICT (email) DO NOTHING;

-- 5-B. Catálogo de Editoriales (Publisher)
--    Id 1 es el marcador 'Sin editorial registrada' (solo queda visible si
--    alguien la elige a mano); el resto son las editoriales del registro
--    histórico, y el acervo de prueba sin editorial explícita recibe una
--    de ellas por hash de folio (ver asignación tras el INSERT de Book).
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

-- 6. Libros de acervo universitario (Book)
--    Nota: Author (paso 7) se genera después, a partir de estos libros.
--    publisher_id/edition quedan en su valor por defecto y se corrigen abajo.
INSERT INTO Book (title, note, author, folio, dewey, cutter, status_id, shelf_id, idUserCreate, dateCreate, idStatus) VALUES
('Diccionario de Informática', NULL, 'Cultural, S. A.', '69', 'C004', 'D545', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia Universal Diana', NULL, NULL, '5000', 'C030', 'E56', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Diccionario ilustrado de Computación para Inexpertos', NULL, 'Dan Gookin. Wally Wang. Chris Van Buren.', '74', 'C004', 'G659', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Diccionario Enciclopédico de Informática', 'Volumen 1', 'Héctor G. Tejera.', '1460', 'C004', 'T253d V.1', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Diccionario Enciclopédico de Informática', 'Volumen 2', 'Héctor G. Tejera.', '1461', 'C004', 'T253dV.2', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Diccionario para Usuarios de Computadoras', NULL, 'Bryan Pfaffenberger.', '71', 'C004', 'P523d', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Diccionarios de redes', NULL, 'Peter Dyson', '72', 'C004.6', 'D994d', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Diccionarios de redes', NULL, 'Peter Dyson', '73', 'C004.6', 'D994d', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Diccionario de la computación e internet', NULL, 'Editorial Trillas.', '76', 'C004.678', 'D545', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica', NULL, 'Encyclopaedia Britannica Publishers, inc.', '3', 'C036', 'B862 V.1', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica', NULL, 'Encyclopaedia Britannica Publishers, inc.', '4', 'C036', 'B862 V.2', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica', NULL, 'Encyclopaedia Britannica Publishers, inc.', '5', 'C036', 'B862 V.3', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica', NULL, 'Encyclopaedia Britannica Publishers, inc.', '6', 'C036', 'B862 V.4', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica', NULL, 'Encyclopaedia Britannica Publishers, inc.', '7', 'C036', 'B862 V.5', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica', NULL, 'Encyclopaedia Britannica Publishers, inc.', '8', 'C036', 'B862 V.6', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica', NULL, 'Encyclopaedia Britannica Publishers, inc.', '9', 'C036', 'B862 V.7', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica', NULL, 'Encyclopaedia Britannica Publishers, inc.', '10', 'C036', 'B862 V.8', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica', NULL, 'Encyclopaedia Britannica Publishers, inc.', '11', 'C036', 'B862 V.9', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica', NULL, 'Encyclopaedia Britannica Publishers, inc.', '12', 'C036', 'B862 V.10', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica', NULL, 'Encyclopaedia Britannica Publishers, inc.', '13', 'C036', 'B862 V.11', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica', NULL, 'Encyclopaedia Britannica Publishers, inc.', '14', 'C036', 'B862 V.12', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica', NULL, 'Encyclopaedia Britannica Publishers, inc.', '15', 'C036', 'B862 V.13', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica', NULL, 'Encyclopaedia Britannica Publishers, inc.', '16', 'C036', 'B862 V.14', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Millennium', NULL, 'Barsa International Publishers, inc.', '20', 'C036', 'H673 2000 V.1', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Millennium', NULL, 'Barsa International Publishers, inc.', '21', 'C036', 'H673 2000 V.2', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Millennium', NULL, 'Barsa International Publishers, inc.', '22', 'C036', 'H673 2000 V.3', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Millennium', NULL, 'Barsa International Publishers, inc.', '23', 'C036', 'H673 2000 V.4', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Millennium', NULL, 'Barsa International Publishers, inc.', '24', 'C036', 'H673 2000 V.5', 1, 7, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Millennium', NULL, 'Barsa International Publishers, inc.', '25', 'C036', 'H673 2000 V.6', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Millennium', NULL, 'Barsa International Publishers, inc.', '26', 'C036', 'H673 2000 V.7', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Millennium', NULL, 'Barsa International Publishers, inc.', '27', 'C036', 'H673 2000 V.8', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Millennium', NULL, 'Barsa International Publishers, inc.', '28', 'C036', 'H673 2000 V.9', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Millennium', NULL, 'Barsa International Publishers, inc.', '29', 'C036', 'H673 2000 V.10', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Millennium', NULL, 'Barsa International Publishers, inc.', '30', 'C036', 'H673 2000 V.11', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Millennium', NULL, 'Barsa International Publishers, inc.', '31', 'C036', 'H673 2000 V.12', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Millennium', NULL, 'Barsa International Publishers, inc.', '32', 'C036', 'H673 2000 V.13', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Millennium', NULL, 'Barsa International Publishers, inc.', '33', 'C036', 'H673 2000 V.14', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Micropedia e Índice', NULL, 'Encyclopaedia Britannica Publishers, inc.', '1', 'C036', 'H673  MICROPEDIA V.1', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Micropedia e Índice', NULL, 'Encyclopaedia Britannica Publishers, inc.', '2', 'C036', 'H673 MICROPEDIA V.2', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Micropedia e Índice', NULL, 'Barsa International Publishers, inc.', '18', 'C036', 'H673  2000  MICROPEDIA', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Micropedia e Índice', NULL, 'Barsa International Publishers, inc.', '19', 'C036', 'H673  2000  MICROPEDIA', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Micropedia e Índice', NULL, 'Encyclopaedia Britannica Publishers, inc.', '17', 'C036', 'H673  DATAPEDIA', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Micropedia e Índice', NULL, 'Barsa International Publishers, inc.', '34', 'C036', 'H673  2000 TEMAPEDIA', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Micropedia e Índice', NULL, 'Encyclopaedia Britannica Publishers, inc.', '35', 'C036', 'H673  TEMAPEDIA', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Hispánica Micropedia e Índice', NULL, 'Barsa International Publishers, inc.', '36', 'C036', 'H673 2000 DATAPEDIA', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de México', NULL, 'José Rogelio Alvarez', '37', 'C036', 'M479 V.1', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de México', NULL, 'José Rogelio Alvarez', '38', 'C036', 'M479 V.2', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de México', NULL, 'José Rogelio Alvarez', '39', 'C036', 'M479 V.3', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de México', NULL, 'José Rogelio Alvarez', '40', 'C036', 'M479 V.4', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de México', NULL, 'José Rogelio Alvarez', '41', 'C036', 'M479 V.5', 1, 8, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de México', NULL, 'José Rogelio Alvarez', '42', 'C036', 'M479 V.6', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de México', NULL, 'José Rogelio Alvarez', '43', 'C036', 'M479 V.7', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de México', NULL, 'José Rogelio Alvarez', '44', 'C036', 'M479 V.8', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de México', NULL, 'José Rogelio Alvarez', '45', 'C036', 'M479 V.9', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de México', NULL, 'José Rogelio Alvarez', '46', 'C036', 'M479 V.10', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de México', NULL, 'José Rogelio Alvarez', '47', 'C036', 'M479 V.11', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de México', NULL, 'José Rogelio Alvarez', '48', 'C036', 'M479 V.12', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de México', NULL, 'José Rogelio Alvarez', '49', 'C036', 'M479 V.13', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de México', NULL, 'José Rogelio Alvarez', '50', 'C036', 'M479 V.14', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Milenios de México', NULL, 'Humberto Musacchio', '1375', 'C036', 'M642 T.1', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Milenios de México', NULL, 'Humberto Musacchio', '1376', 'C036', 'M642 T.2', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Milenios de México', NULL, 'Humberto Musacchio', '1377', 'C036', 'M642 T.3', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia Práctica del Estudiante', NULL, 'Promexa', '814', 'C300', 'E56', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Diccionario Económico, Contable, Comercial y Financiero', NULL, 'Carlos Javier Sanz', '2121', 'C330.3', 'S238D Ej. 1', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Diccionario Económico, Contable, Comercial y Financiero', NULL, 'Carlos Javier Sanz', '2122', 'C330.3', 'S238D Ej. 2', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Diccionario Económico, Contable, Comercial y Financiero', NULL, 'Carlos Javier Sanz', '2123', 'C330.3', 'S238D Ej. 3', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de Energía, Tecnología del Carbón', NULL, 'Douglas M. Considine', '553', 'C333.79', 'E56 V.1', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de Energía, Tecnología del Petróleo', NULL, 'Douglas M. Considine', '554', 'C333.79', 'E56 V.2', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de Energía, Tecnología del Gas Natural', NULL, 'Douglas M. Considine', '555', 'C333.79', 'E56 V.3', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de Energía, Tecnología de la Energía Nuclear', NULL, 'Douglas M. Considine', '556', 'C333.79', 'E56 V.4', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de Energía Solar, Hidráulica, Geotérmica y Combustibles Químicos', NULL, 'Douglas M. Considine', '557', 'C333.79', 'E56 V.5', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de Energía, Tendencias de las Tecnologías Energéticas', NULL, 'Douglas M. Considine', '558', 'C333.79', 'E56 V.6', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('Enciclopedia de Energía, Diccionario de Energía.', NULL, 'V. Daniel Hunt', '559', 'C333.79', 'E56 V.7', 1, 9, 1, CURRENT_TIMESTAMP, B'1'),
('La Guía Completas sobre Instalaciones Eléctricas', 'Segunda Edición.', 'Limusa', '4724', 'C333.7932', 'B627g', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Manual del Instalador Electricista', NULL, 'Enríquez Harper', '4730', 'C333.7932', 'E379', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Las 1000 empresas más importantes de México', NULL, NULL, '1875', 'C338.7', 'M479 V.1 2002', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Las 1000 empresas más importantes de México', NULL, NULL, '2928', 'C338.7', 'M479 ej.1 v.1 2003', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Mundo  Ejecutivo', NULL, NULL, '740', 'C338.7', 'M479 V.1', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Mundo  Ejecutivo', NULL, NULL, '739', 'C338.7', 'M479 V.2', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('32 Oportunidades de Inversión', 'Tomo 2', NULL, '2299', 'C338.7', 'M479 2003 EJ.1', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('32 Oportunidades de Inversión', NULL, NULL, '1876', 'C338.7', 'M479 2002 EJ.2', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Las 1000 empresas más importantes de México', NULL, NULL, '1873', 'C338.7', 'M479 2000 V.1', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Las 1000 empresas más importantes de México', NULL, NULL, '1874', 'C338.7', 'M479 2000 V.2', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Ley General de Sociedades Mercantiles', NULL, 'SISTA', '3552', 'C338.74', 'L681 2010 EJ.1', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Prontuario de Introducción al Estudio del Derecho y Nociones de Derecho Civil', '3a. Edición', 'Soto Álvarez.', '842', 'C340.56', 'S718p', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Constitución Política de los Estados Unidos Mexicanos', 'Primera Edición', 'Ediciones Delma.', '834', 'C342.0272', 'C756 2001 EJ.1', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Constitución Política de los Estados Unidos Mexicanos', 'Segunda Edición.', 'Ediciones Delma.', '835', 'C342.0272', 'C756 2001 EJ.2', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Constitución Política de los Estados Unidos Mexicanos', 'Tercer Edición.', 'Ediciones Delma.', '836', 'C342.0272', 'C756 2001 EJ.3', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Constitución Política de los Estados Unidos Mexicanos', NULL, 'Ediciones Fiscales ISEF.', '837', 'C342.0272', 'C756', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Constitución Política de los Estados Unidos Mexicanos', NULL, 'Miguel Carbonell.', '3563', 'C342.0272', 'C756 2009', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Temas Selectos de Derecho  Laboral', NULL, 'Ana María Alvarado Larios.', '860', 'C344.01', 'A472t', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Temas Selectos de Derecho  Laboral', NULL, 'Ana María Alvarado Larios.', '861', 'C344.01', 'A472t EJ.2', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Ley del Instituto del Fondo Nacional De la Vivienda para los Trabajadores', NULL, 'Ediciones ALF.', '867', 'C344.063635', 'L681', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Ley Federal del Trabajo', NULL, 'Anaya Editores.', '862', 'C344.026', 'L681 EJ.1', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Ley Federal del Trabajo', NULL, 'Anaya Editores.', '863', 'C344.026', 'L681 EJ.3', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Constitución Política de los Estados Unidos Mexicanos', NULL, 'Editores HORCASITAS.', '4885', 'C342.0727', 'C756 EJ.2', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Constitución Política de los Estados Unidos Mexicanos', NULL, 'Editores HORCASITAS.', '4886', 'C342.0727', 'C756 EJ.1', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Ley Federal del Trabajo', NULL, 'Alberto Trueba Urbina. Jorge Trueba Barrera.', '865', 'C344', 'T8651', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Ley ''98 Federal del Derecho del Autor', NULL, 'Ediciones Fiscales ISEF.', '925', 'C348', 'L681', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Prontuario Fiscal Correlacionado 1999 Cosas Prácticas', NULL, 'Gustavo Gasca Bretón.', '746', 'C348.02', 'G246p 1999', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Prontuario Fiscal Correlacionado 2000 Estudiantil', NULL, 'Gustavo Gasca Bretón.', '820', 'C348.02', 'P962 2000', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Prontuario Fiscal Correlacionado 2001 Estudiantil', NULL, 'Gustavo Gasca Bretón.', '824', 'C348.02', 'P962 2001', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Prontuario Fiscal Correlacionado 2001 Estudiantil', NULL, 'Gustavo Gasca Bretón.', '823', 'C348.02', 'P962 2001 EJ. 2', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Fisco Agenda 2001', NULL, 'Ediciones Fiscales ISEF.', '822', 'C348.02', 'F528', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Fisco Agenda 2001', NULL, 'Ediciones Fiscales ISEF.', '825', 'C348.02', 'F528 EJ.2', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Código Fiscal de la Federación', NULL, 'Editorial Porrúa', '858', 'C348.023', 'L681', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Agenda Fiscal 2000', NULL, 'Ediciones Fiscales ISEF.', '859', 'C348.023', 'A265', 1, 10, 1, CURRENT_TIMESTAMP, B'1'),
('Código Civil', 'Trigesima Octava Edición', 'Ediciones Delma.', '838', 'C348.02372', 'C669', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Código Fiscal de la Federación y su Reglamento', 'Primera Edición', 'Ediciones Delma.', '852', 'C348.02372', 'C669 2001 EJ.1', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Código Fiscal de la Federación y su Reglamento', 'Primera Edición', 'Ediciones Delma.', '853', 'C348.02372', 'C669 2001 EJ.2', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Código Fiscal de la Federación y su Reglamento', 'Primera Edición', 'Ediciones Delma.', '854', 'C348.02372', 'C669 2001 EJ.3', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Código Civil Para el Estado de Coahuila de Zaragoza', NULL, 'Lazcano Garza Editores.', '840', 'C348.0237214', 'C669', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Código Civil Para el  Distrito Federal', NULL, 'Editorial Porrúa', '839', 'C348.0237253', 'L681', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Ley  del Impuesto Sobre la Renta y su Reglamento', NULL, 'Ediciones Delma.', '855', 'C348.024', 'L681  EJ.1', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Ley  del Impuesto Sobre la Renta y su Reglamento', NULL, 'Ediciones Delma.', '856', 'C348.024', 'L681 EJ.2', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Ley  del Impuesto Sobre la Renta y su Reglamento', NULL, 'Ediciones Delma.', '857', 'C348.024', 'L681 EJ.3', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Ley del Impuesto Sobre la Renta 2010', NULL, 'Intituto Mexicano de Contadores Publicos.', '3555', 'C348.024', 'L681 2010 EJ.1', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Manual de Fórmulas Financieras', NULL, 'José de Jesús Gonzáles Serna.', '4731', 'C352.4', 'G643m', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Manual del Derecho Ambiental Mexicano', NULL, 'Raúl Brañes.', '3858', 'C352.3', 'B812 EJ.1', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Manual del Derecho Ambiental Mexicano', NULL, 'Raúl Brañes.', '3859', 'C352.3', 'B812 EJ.2', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Normas de Construcción', NULL, 'Coordinación Subsectorial de Normas.', '904', 'C354.64', 'D419 T.1', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Normas de Construcción', NULL, 'Coordinación Subsectorial de Normas.', '905', 'C354.64', 'D419 T.2', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Normas de Construcción', NULL, 'Coordinación Subsectorial de Normas.', '906', 'C354.64', 'D419 T.3', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Normas de Construcción', NULL, 'Coordinación Subsectorial de Normas.', '907', 'C354.64', 'D419 T.4', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Normas de Construcción', NULL, 'Coordinación Subsectorial de Normas.', '908', 'C354.64', 'D419 T.5', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Normas de Construcción', NULL, 'Coordinación Subsectorial de Normas.', '909', 'C354.64', 'D419 T.6', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Normas de Construcción', NULL, 'Coordinación Subsectorial de Normas.', '910', 'C354.64', 'D419 T.7', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Normas de Construcción', NULL, 'Coordinación Subsectorial de Normas.', '911', 'C354.64', 'D419 T.8', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Ley del Seguro Social', NULL, 'Editorial Berbera', '849', 'C368.3822', 'L681 2001', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Ley del Seguro Social', NULL, 'Editorial Berbera', '850', 'C368.3822', 'L681 2001 EJ.2', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Ley del Seguro Social', NULL, 'Editorial Berbera', '851', 'C368.3822', 'L681 2001 EJ.3', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Ley del Seguro Social', NULL, 'Editores Anaya', '3510', 'C368.3822', 'L681 2009 EJ. 1', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Seguro Social  2010', NULL, 'Ediciones Fiscales ISEF.', '3479', 'C368.3822', 'L681 2010 EJ.1', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Ley del Seguro Social', NULL, 'Interpac.', '3499', 'C368.3822', 'N964 2010', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Programa Jóvenes destacados de Coahuila', NULL, 'Nazario S. Ortiz Garza. Lic. Francisco Lopez Serrano.', '736', 'C370.08427214', 'L8642p', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Palabras Frases y Hechos', NULL, 'Carlos Flores Revuelta', '2135', 'C401.4', 'F634p EJ.1', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Marco Juridico del Acuerdo Educativo Nacional', NULL, 'SEP', '5001', 'C004.6730', 'S/C', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Nuevos Escenarios Educativos', NULL, 'Ruth Harf, Delia Azzerboni, Sandra Sánchez y Néstor Zorzoli', '5002', 'C004.6731', 'S/C', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Diccionario de Sinónimos y Antónimos', NULL, 'Larousse', '5003', 'C004.6732', 'S/C', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Diccionario Enciclopédico', NULL, NULL, '5004', 'C004.6733', 'S/C', 1, 11, 1, CURRENT_TIMESTAMP, B'1'),
('Lecciones de Electricidad', NULL, 'J. Ney / G. Louis', '1932', '333.7932', 'N568L', 2, 6, 1, CURRENT_TIMESTAMP, B'1'),
('Programación TRANSACT', NULL, 'Manuel Torres', '4346', '005.133', 'T636s', 2, 1, 1, CURRENT_TIMESTAMP, B'1'),
('Aprenda Programación Microsoft SQL', NULL, 'Rebeca M. Riordan', '5005', '005.74', 'R56', 2, 1, 1, CURRENT_TIMESTAMP, B'1'),
('Tecnología de las Máquinas Herramientas', NULL, 'Steve F. Krar / Arthur. Gill / Peter Smid', '4343', '621.902', 'K898t 2009', 2, 6, 1, CURRENT_TIMESTAMP, B'1'),
('C++ Como Programar', NULL, 'Daitel', '4075', '005.133', 'D324e Ej.1', 2, 1, 1, CURRENT_TIMESTAMP, B'1'),
('Ruta Interior', NULL, 'Hermann Hesse', '1611', '830.39', 'H586r', 2, 5, 1, CURRENT_TIMESTAMP, B'1'),
('La Inteligencia Emocional', NULL, 'Vergara', '3547', '153.9', 'G625I', 1, 5, 1, CURRENT_TIMESTAMP, B'1'),
('Programacion en algoritmos', NULL, 'Luis Joyanes Aguilar', '1799', '005.13', 'E96XJ', 2, 1, 1, CURRENT_TIMESTAMP, B'1'),
('Estructuras de datos Básicas', NULL, 'Silvia Guardiati', '4812', '005.73', 'G914e', 2, 1, 1, CURRENT_TIMESTAMP, B'1'),
('Estructuras de datos', NULL, 'Luis Joyanes Aguilar', '1765', '005.73', 'J88E', 2, 1, 1, CURRENT_TIMESTAMP, B'1'),
('Estructuras de datos a objetos algoritmos', NULL, 'Silvia Guardiati', '4686', '005.73', 'G914e', 2, 1, 1, CURRENT_TIMESTAMP, B'1'),
('Estructuras de datos con CYC++', NULL, 'Luis Joyanes Aguilar', '263', '005.73', 'L585e', 2, 1, 1, CURRENT_TIMESTAMP, B'1'),
('Estructura de datos', NULL, 'Luis Joyanes Aguilar', '1764', '005.73', 'J88E', 2, 1, 1, CURRENT_TIMESTAMP, B'1'),
('El Lenguaje de programación', NULL, 'Kernichan / Ritchie', '3542', '005.13', 'K399L', 2, 1, 1, CURRENT_TIMESTAMP, B'1'),
('Estructura de datos con CyC++', NULL, 'Yedidyah L.', '1536', '005.73', 'L265E', 2, 1, 1, CURRENT_TIMESTAMP, B'1'),
('Estructura de Datos Algoritmicos', NULL, 'Luis Joyanes Aguilar', '1766', '005.73', 'J88E Ej.3', 1, 1, 1, CURRENT_TIMESTAMP, B'1'),
('Estructura de datos con CyC++', NULL, 'Yedidyah L.', '1535', '005.73', 'L285E', 1, 1, 1, CURRENT_TIMESTAMP, B'1'),
('Programacion con C metodologia', NULL, 'Luis Joyanes Aguilar', '4536', '005.3', 'J88p', 2, 1, 1, CURRENT_TIMESTAMP, B'1'),
('Estructura de datos algorítmicos', NULL, 'Luis Joyanes Aguilar', '1767', '005.73', 'J88E Ej.4', 2, 1, 1, CURRENT_TIMESTAMP, B'1'),
('Estructura de datos con CyC++', NULL, 'Yedidyah L.', '1534', '005.73', 'L285E', 2, 1, 1, CURRENT_TIMESTAMP, B'1'),
('Estructura de Datos con Pascal', NULL, 'Aron M. Tenen baum', '1269', '005.133', 'T292e', 2, 1, 1, CURRENT_TIMESTAMP, B'1'),
('Libros Condensados', NULL, NULL, '3002', '810.6', 'L6979', 2, 5, 1, CURRENT_TIMESTAMP, B'1')
ON CONFLICT (folio) DO NOTHING;

-- Los ejemplares se siembran disponibles; "Prestado" se deriva de préstamos activos.
UPDATE Book SET status_id = 1
WHERE status_id = 2
  AND NOT EXISTS (
    SELECT 1 FROM Loan l
    WHERE l.book_id = Book.id AND l.returndate IS NULL AND l.idstatus = B'1'
  );

-- Editorial explícita en el registro histórico: el campo author de varias
-- filas trae en realidad a la editorial; se asigna su Publisher para que
-- ningún libro quede huérfano. El resto conserva el marcador (id 1).
UPDATE Book b
SET publisher_id = p.id
FROM Publisher p
WHERE p.name <> 'Sin editorial registrada'
  AND (lower(btrim(b.author)) = lower(p.name) OR lower(btrim(b.author)) = lower(p.name || '.'));

-- Acervo de prueba sin editorial explícita: se asigna una editorial del
-- catálogo de forma determinista por folio (hash), para que ningún libro
-- quede con el marcador. Es reproducible entre corridas del script.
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

-- Edición que venía en la nota (p. ej. 'Primera Edición'): pasa a su columna.
UPDATE Book
SET edition = regexp_replace(btrim(note), '\.$', '')
WHERE note IS NOT NULL AND note ILIKE '%Edición%';

-- 7. Catálogo de Autores (Author) generado desde los libros reales del paso 6
INSERT INTO Author (name, lastName, idUserCreate, dateCreate, idStatus)
SELECT
    CASE
        WHEN strpos(clean_author, ' ') > 0
            THEN btrim(regexp_replace(clean_author, '\s+\S+$', ''))
        ELSE clean_author
    END AS name,
    CASE
        WHEN strpos(clean_author, ' ') > 0
            THEN btrim(regexp_replace(clean_author, '^.*\s+(\S+)$', '\1'))
        ELSE 'Institucional'
    END AS lastName,
    1,
    CURRENT_TIMESTAMP,
    B'1'
FROM (
    SELECT DISTINCT btrim(author) AS clean_author
    FROM Book
    WHERE author IS NOT NULL AND btrim(author) <> ''
    ORDER BY clean_author
) AS distinct_authors;

-- 8. Relaciones N:M Book_Author (libro ↔ autor)
INSERT INTO Book_Author (book_id, author_id, idUserCreate, dateCreate, idStatus)
SELECT
    b.id,
    a.id,
    1,
    CURRENT_TIMESTAMP,
    B'1'
FROM Book b
INNER JOIN Author a
    ON (
        CASE
            WHEN a.lastName = 'Institucional' THEN a.name
            ELSE a.name || ' ' || a.lastName
        END
    ) = btrim(b.author)
WHERE b.author IS NOT NULL AND btrim(b.author) <> ''
ON CONFLICT (book_id, author_id) DO NOTHING;

-- 9. Relaciones N:M Book_Topic (Asignación de temas para todos los libros del catálogo)
INSERT INTO Book_Topic (book_id, topic_id, idUserCreate, dateCreate, idStatus)
SELECT
    b.id,
    CASE
        WHEN b.dewey IN ('830.39', '810.6') OR b.title ILIKE '%Ruta Interior%' OR b.title ILIKE '%Libros Condensados%' THEN 5 -- Literatura
        WHEN b.dewey ILIKE '005.74%' OR b.title ILIKE '%SQL%' THEN 2 -- Bases de Datos
        WHEN b.dewey ILIKE '%004.6%' OR b.title ILIKE '%redes%' THEN 3 -- Redes de Computadoras
        WHEN b.dewey ILIKE '005.%' THEN 4 -- Algoritmos y Estructuras de Datos
        WHEN b.dewey ILIKE 'C004%' THEN 1 -- Ingeniería de Software
        WHEN b.dewey ILIKE '%333.79%' THEN 8 -- Energía y Electricidad
        WHEN b.dewey ILIKE 'C330%' OR b.dewey ILIKE 'C338%' OR b.dewey ILIKE 'C352.4%' THEN 7 -- Economía y Finanzas
        WHEN b.dewey ILIKE 'C34%' OR b.dewey ILIKE 'C35%' OR b.dewey ILIKE 'C368%' OR b.title ILIKE '%Ley%' OR b.title ILIKE '%Código%' OR b.title ILIKE '%Constitución%' THEN 6 -- Derecho y Legislación
        WHEN b.dewey ILIKE '621.%' THEN 10 -- Ingeniería Mecánica y Manufactura
        WHEN b.dewey ILIKE '153.%' THEN 11 -- Psicología y Desarrollo
        ELSE 9 -- Enciclopedias y Diccionarios
    END AS topic_id,
    1,
    CURRENT_TIMESTAMP,
    B'1'
FROM Book b
ON CONFLICT (book_id, topic_id) DO NOTHING;

-- 10. Catálogo de Servicios de Biblioteca (Service)
INSERT INTO Service (id, name, description, idUserCreate, dateCreate, idStatus) VALUES
(1, 'Presencial', 'Consulta o estudio presencial en sala de biblioteca', 1, CURRENT_TIMESTAMP, B'1'),
(2, 'Virtual', 'Uso de biblioteca digital o equipo de cómputo', 1, CURRENT_TIMESTAMP, B'1'),
(3, 'Reunión', 'Uso de espacio para reunión o trabajo en equipo', 1, CURRENT_TIMESTAMP, B'1'),
(4, 'Clase', 'Sesión o clase impartida en instalaciones de biblioteca', 1, CURRENT_TIMESTAMP, B'1'),
(5, 'Mantenimiento', 'Soporte técnico o mantenimiento en instalaciones de biblioteca', 1, CURRENT_TIMESTAMP, B'1'),
(6, 'Otra', 'Otro servicio o motivo de visita a biblioteca', 1, CURRENT_TIMESTAMP, B'1');
SELECT setval('Service_id_seq', (SELECT MAX(id) FROM Service));

-- 11. Catálogo de Carreras (Major)
INSERT INTO Major (id, name, idUserCreate, dateCreate, idStatus) VALUES
(1, 'Ing. Informática', 1, CURRENT_TIMESTAMP, B'1'),
(2, 'Ing. en Gestión Empresarial', 1, CURRENT_TIMESTAMP, B'1'),
(3, 'Ing. Mecánica', 1, CURRENT_TIMESTAMP, B'1'),
(4, 'Ing. Mecatrónica', 1, CURRENT_TIMESTAMP, B'1'),
(5, 'Ing. en Energías Renovables', 1, CURRENT_TIMESTAMP, B'1'),
(6, 'Ing. Industrial', 1, CURRENT_TIMESTAMP, B'1'),
(7, 'Ing. Electrónica', 1, CURRENT_TIMESTAMP, B'1');
SELECT setval('Major_id_seq', (SELECT MAX(id) FROM Major));

-- 12. Visitas de prueba (Visit)
INSERT INTO Visit (id, visitor_name, visitor_type, gender, major_id, librarian_external_id, service_id, entryDate, shift, notes, idUserCreate, dateCreate, idStatus) VALUES
(1, 'Carlos Alberto Mendoza Rivas', 'Alumno', 'Masculino', 1, NULL, 1, CURRENT_TIMESTAMP - INTERVAL '2 days', 'Matutino', 'Consulta de bibliografía para proyecto de Sistemas Operativos', 1, CURRENT_TIMESTAMP, B'1'),
(2, 'Ana Sofía Garza Villalobos', 'Alumno', 'Femenino', 1, NULL, 2, CURRENT_TIMESTAMP - INTERVAL '1 day', 'Matutino', 'Acceso a base de datos digital IEEE', 1, CURRENT_TIMESTAMP, B'1'),
(3, 'Luis Fernando Treviño Peña', 'Alumno', 'Masculino', 6, NULL, 3, CURRENT_TIMESTAMP - INTERVAL '4 hours', 'Vespertino', 'Reunión de equipo para proyecto integrador', 1, CURRENT_TIMESTAMP, B'1'),
(4, 'Ing. Roberto Hernández Dávila', 'Docente', 'Masculino', NULL, NULL, 4, CURRENT_TIMESTAMP - INTERVAL '1 hour', 'Matutino', 'Clase de Bases de Datos en sala audiovisual', 1, CURRENT_TIMESTAMP, B'1');
SELECT setval('Visit_id_seq', (SELECT MAX(id) FROM Visit));

-- ============================================================================
-- TÓPICOS DE BASE DE DATOS (IFF-1026):
-- PARTICIONAMIENTO, BITÁCORA ACTIVA DE AUDITORÍA (TRIGGERS) Y VISTAS DE REPORTE
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 13. Tabla Particionada: AuditLog (Bitácora Activa de Auditoría de Transacciones)
--     Cumple con:
--     - Particionamiento declarativo por rango de fechas (PARTITION BY RANGE)
--     - Registro automático de usuario, fecha/hora, operación y detalle JSONB
-- ----------------------------------------------------------------------------
CREATE TABLE AuditLog (
    id BIGSERIAL,
    table_name VARCHAR(60) NOT NULL,
    record_id INT NULL,
    operation VARCHAR(15) NOT NULL,
    institutional_user_id INT NOT NULL DEFAULT 1,
    actor_id VARCHAR(80) NULL,
    actor_name VARCHAR(200) NULL,
    actor_email VARCHAR(200) NULL,
    db_user VARCHAR(60) NOT NULL DEFAULT CURRENT_USER,
    operation_date TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    old_data JSONB NULL,
    new_data JSONB NULL,
    PRIMARY KEY (id, operation_date),
    CONSTRAINT chk_audit_operation CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE'))
) PARTITION BY RANGE (operation_date);

-- Particiones Semestrales y Partición por Defecto para Continuidad Operativa
CREATE TABLE AuditLog_2026_H1 PARTITION OF AuditLog
    FOR VALUES FROM ('2026-01-01 00:00:00') TO ('2026-07-01 00:00:00');

CREATE TABLE AuditLog_2026_H2 PARTITION OF AuditLog
    FOR VALUES FROM ('2026-07-01 00:00:00') TO ('2027-01-01 00:00:00');

CREATE TABLE AuditLog_Default PARTITION OF AuditLog DEFAULT;

CREATE INDEX idx_auditlog_table_date ON AuditLog (table_name, operation_date DESC);

-- ----------------------------------------------------------------------------
-- 14. Función y Triggers Automáticos de Auditoría en Entidades Críticas
-- ----------------------------------------------------------------------------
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

-- Triggers activos sobre las entidades críticas del módulo de Biblioteca
CREATE TRIGGER trg_audit_book
    AFTER INSERT OR UPDATE OR DELETE ON Book
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

CREATE TRIGGER trg_audit_loan
    AFTER INSERT OR UPDATE OR DELETE ON Loan
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

CREATE TRIGGER trg_audit_user_access
    AFTER INSERT OR UPDATE OR DELETE ON user_access
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

CREATE TRIGGER trg_audit_visit
    AFTER INSERT OR UPDATE OR DELETE ON Visit
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

CREATE TRIGGER trg_audit_bookstatus
    AFTER INSERT OR UPDATE OR DELETE ON BookStatus
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

CREATE TRIGGER trg_audit_shelf
    AFTER INSERT OR UPDATE OR DELETE ON Shelf
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

CREATE TRIGGER trg_audit_topic
    AFTER INSERT OR UPDATE OR DELETE ON Topic
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

CREATE TRIGGER trg_audit_author
    AFTER INSERT OR UPDATE OR DELETE ON Author
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

CREATE TRIGGER trg_audit_publisher
    AFTER INSERT OR UPDATE OR DELETE ON Publisher
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

-- Las editoriales semilla se insertaron antes de crear los triggers; este
-- toque único las deja registradas en AuditLog como UPDATE del catálogo.
UPDATE Publisher SET dateUpdate = CURRENT_TIMESTAMP;

CREATE TRIGGER trg_audit_major
    AFTER INSERT OR UPDATE OR DELETE ON Major
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

CREATE TRIGGER trg_audit_service
    AFTER INSERT OR UPDATE OR DELETE ON Service
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

CREATE TRIGGER trg_audit_role
    AFTER INSERT OR UPDATE OR DELETE ON Role
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

CREATE TRIGGER trg_audit_book_author
    AFTER INSERT OR UPDATE OR DELETE ON Book_Author
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

CREATE TRIGGER trg_audit_book_topic
    AFTER INSERT OR UPDATE OR DELETE ON Book_Topic
    FOR EACH ROW EXECUTE FUNCTION fn_register_audit_log();

-- ----------------------------------------------------------------------------
-- 15. Vistas SQL para Lectura de Reportes (Instancia Maestro / Réplica Esclavo)
-- ----------------------------------------------------------------------------

-- Vista 1: Resumen de Asistencia y Visitas por Tipo de Usuario (Alumno, Docente, Administrativo, Otro)
CREATE OR REPLACE VIEW vw_attendance_summary_by_type AS
SELECT
    DATE(v.entryDate) AS visit_date,
    v.visitor_type AS borrower_type,
    v.gender,
    v.shift,
    COALESCE(m.name, 'No aplica') AS major,
    s.name AS service_name,
    COUNT(v.id) AS total_visits
FROM Visit v
LEFT JOIN Major m ON m.id = v.major_id
INNER JOIN Service s ON s.id = v.service_id
WHERE v.idStatus = B'1'
GROUP BY
    DATE(v.entryDate),
    v.visitor_type,
    v.gender,
    v.shift,
    COALESCE(m.name, 'No aplica'),
    s.name;

-- Vista 2: Detalle de Préstamos Activos y Vencidos (usuario externo de LoginControl)
CREATE OR REPLACE VIEW vw_active_loans_detail AS
SELECT
    l.id AS loan_id,
    l.loan_folio,
    bk.folio,
    bk.title AS book_title,
    l.external_user_id,
    l.startDate,
    l.dueDate,
    l.returnDate,
    l.responsible,
    CASE
        WHEN l.returnDate IS NOT NULL THEN 'Devuelto'
        WHEN l.dueDate < CURRENT_DATE THEN 'Vencido'
        WHEN l.dueDate = CURRENT_DATE THEN 'Vence Hoy'
        ELSE 'En Tiempo'
    END AS loan_status
FROM Loan l
INNER JOIN Book bk ON bk.id = l.book_id
WHERE l.idStatus = B'1';

-- Vista 3: Métricas Consolidadas de Inventario Bibliotecario
CREATE OR REPLACE VIEW vw_inventory_metrics AS
SELECT
    COUNT(*) FILTER (WHERE idStatus = B'1') AS total_books,
    COUNT(*) FILTER (WHERE idStatus = B'1' AND status_id = 1) AS available_count,
    COUNT(*) FILTER (WHERE idStatus = B'1' AND status_id = 2) AS borrowed_count,
    COUNT(*) FILTER (WHERE idStatus = B'1' AND status_id = 3) AS repair_count,
    COUNT(*) FILTER (WHERE idStatus = B'1' AND status_id = 4) AS discard_count,
    COUNT(*) FILTER (WHERE idStatus = B'1' AND status_id = 5) AS catalog_count
FROM Book;
