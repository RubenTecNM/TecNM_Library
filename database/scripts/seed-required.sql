-- ============================================================================
-- Seeds obligatorios idempotentes (Topic, Book, Major, user_access + prerrequisitos)
-- Generado desde los bloques de población de database.sql. Ejecutar sobre una BD
-- ya creada (tablas existentes): no duplica filas (ON CONFLICT DO NOTHING; libros
-- por folio) y no borra datos. Lo aplican install.ps1 / install.sh.
-- ============================================================================
-- 1. Catálogo obligatorio de BookStatus
INSERT INTO BookStatus (id, name, idUserCreate, dateCreate, idStatus) VALUES
(1, 'Disponible', 1, CURRENT_TIMESTAMP, B'1'),
(2, 'Prestado', 1, CURRENT_TIMESTAMP, B'1'),
(3, 'En reparación', 1, CURRENT_TIMESTAMP, B'1'),
(4, 'En proceso de baja', 1, CURRENT_TIMESTAMP, B'1'),
(5, 'En catálogo', 1, CURRENT_TIMESTAMP, B'1')
ON CONFLICT DO NOTHING;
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
ORDER BY r, c, l
ON CONFLICT DO NOTHING;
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
(11, 'Psicología y Desarrollo', 1, CURRENT_TIMESTAMP, B'1')
ON CONFLICT DO NOTHING;
SELECT setval('Topic_id_seq', (SELECT MAX(id) FROM Topic));

-- 4. Catálogo de Roles del Módulo de Biblioteca (Role)
INSERT INTO Role (id, name, description, idUserCreate, dateCreate, idStatus) VALUES
(1, 'Admin', 'Gestión total del sistema de biblioteca, catálogos, roles y reportes', 1, CURRENT_TIMESTAMP, B'1'),
(2, 'Bibliotecario', 'Gestión operativa de acervo, préstamos, devoluciones y registro de visitas', 1, CURRENT_TIMESTAMP, B'1'),
(3, 'Lector', 'Consulta de catálogo e historial propio de préstamos y visitas', 1, CURRENT_TIMESTAMP, B'1')
ON CONFLICT DO NOTHING;
SELECT setval('Role_id_seq', (SELECT MAX(id) FROM Role));

-- 5. Accesos por correo institucional (user_access)
--    Admin y Bibliotecario se autorizan aquí; el resto de correos son Lector por defecto.
INSERT INTO user_access (email, role_id, idUserCreate, dateCreate, idStatus) VALUES
('i23050333@monclova.tecnm.mx', 1, 1, CURRENT_TIMESTAMP, B'1'),
('i23050353@monclova.tecnm.mx', 2, 1, CURRENT_TIMESTAMP, B'1')
ON CONFLICT (email) DO NOTHING;

-- 5-B. Catálogo de Editoriales (Publisher) + columnas en Book (idempotente;
--    en volúmenes antiguos crea la tabla y las columnas si faltan).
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
ALTER TABLE Book ADD COLUMN IF NOT EXISTS edition VARCHAR(100) NOT NULL DEFAULT 'Sin edición registrada';
ALTER TABLE Book ADD COLUMN IF NOT EXISTS publisher_id INT NOT NULL DEFAULT 1;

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

-- Asignación editorial/edición del acervo histórico (solo filas sin corregir):
-- editorial explícita en author y edición que venía en la nota.
UPDATE Book b
SET publisher_id = p.id
FROM Publisher p
WHERE b.publisher_id = 1
  AND p.name <> 'Sin editorial registrada'
  AND (lower(btrim(b.author)) = lower(p.name) OR lower(btrim(b.author)) = lower(p.name || '.'));

-- Acervo de prueba aún con marcador: editorial del catálogo asignada de
-- forma determinista por folio (hash), reproducible entre corridas.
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

UPDATE Book
SET edition = regexp_replace(btrim(note), '\.$', '')
WHERE edition = 'Sin edición registrada'
  AND note IS NOT NULL AND note ILIKE '%Edición%';

-- 11. Catálogo de Carreras (Major)
INSERT INTO Major (id, name, idUserCreate, dateCreate, idStatus) VALUES
(1, 'Ing. Informática', 1, CURRENT_TIMESTAMP, B'1'),
(2, 'Ing. en Gestión Empresarial', 1, CURRENT_TIMESTAMP, B'1'),
(3, 'Ing. Mecánica', 1, CURRENT_TIMESTAMP, B'1'),
(4, 'Ing. Mecatrónica', 1, CURRENT_TIMESTAMP, B'1'),
(5, 'Ing. en Energías Renovables', 1, CURRENT_TIMESTAMP, B'1'),
(6, 'Ing. Industrial', 1, CURRENT_TIMESTAMP, B'1'),
(7, 'Ing. Electrónica', 1, CURRENT_TIMESTAMP, B'1')
ON CONFLICT DO NOTHING;
SELECT setval('Major_id_seq', (SELECT MAX(id) FROM Major));

