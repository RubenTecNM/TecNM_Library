--
-- PostgreSQL database dump
--

-- Dumped from database version 17.4 (Debian 17.4-1.pgdg120+2)
-- Dumped by pg_dump version 17.4 (Debian 17.4-1.pgdg120+2)

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: public; Type: SCHEMA; Schema: -; Owner: tecnm_admin
--

-- *not* creating schema, since initdb creates it


ALTER SCHEMA public OWNER TO tecnm_admin;

--
-- Name: SCHEMA public; Type: COMMENT; Schema: -; Owner: tecnm_admin
--

COMMENT ON SCHEMA public IS '';


--
-- Name: fn_register_audit_log(); Type: FUNCTION; Schema: public; Owner: tecnm_admin
--

CREATE FUNCTION public.fn_register_audit_log() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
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
$$;


ALTER FUNCTION public.fn_register_audit_log() OWNER TO tecnm_admin;

SET default_tablespace = '';

--
-- Name: auditlog; Type: TABLE; Schema: public; Owner: tecnm_admin
--

CREATE TABLE public.auditlog (
    id bigint NOT NULL,
    table_name character varying(60) NOT NULL,
    record_id integer,
    operation character varying(15) NOT NULL,
    institutional_user_id integer DEFAULT 1 NOT NULL,
    db_user character varying(60) DEFAULT CURRENT_USER NOT NULL,
    operation_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    old_data jsonb,
    new_data jsonb,
    actor_id character varying(80),
    actor_name character varying(200),
    actor_email character varying(200),
    CONSTRAINT chk_audit_operation CHECK (((operation)::text = ANY (ARRAY[('INSERT'::character varying)::text, ('UPDATE'::character varying)::text, ('DELETE'::character varying)::text])))
)
PARTITION BY RANGE (operation_date);


ALTER TABLE public.auditlog OWNER TO tecnm_admin;

--
-- Name: auditlog_id_seq; Type: SEQUENCE; Schema: public; Owner: tecnm_admin
--

CREATE SEQUENCE public.auditlog_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.auditlog_id_seq OWNER TO tecnm_admin;

--
-- Name: auditlog_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: tecnm_admin
--

ALTER SEQUENCE public.auditlog_id_seq OWNED BY public.auditlog.id;


SET default_table_access_method = heap;

--
-- Name: auditlog_2026_h1; Type: TABLE; Schema: public; Owner: tecnm_admin
--

CREATE TABLE public.auditlog_2026_h1 (
    id bigint DEFAULT nextval('public.auditlog_id_seq'::regclass) NOT NULL,
    table_name character varying(60) NOT NULL,
    record_id integer,
    operation character varying(15) NOT NULL,
    institutional_user_id integer DEFAULT 1 NOT NULL,
    db_user character varying(60) DEFAULT CURRENT_USER NOT NULL,
    operation_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    old_data jsonb,
    new_data jsonb,
    actor_id character varying(80),
    actor_name character varying(200),
    actor_email character varying(200),
    CONSTRAINT chk_audit_operation CHECK (((operation)::text = ANY (ARRAY[('INSERT'::character varying)::text, ('UPDATE'::character varying)::text, ('DELETE'::character varying)::text])))
);


ALTER TABLE public.auditlog_2026_h1 OWNER TO tecnm_admin;

--
-- Name: auditlog_2026_h2; Type: TABLE; Schema: public; Owner: tecnm_admin
--

CREATE TABLE public.auditlog_2026_h2 (
    id bigint DEFAULT nextval('public.auditlog_id_seq'::regclass) NOT NULL,
    table_name character varying(60) NOT NULL,
    record_id integer,
    operation character varying(15) NOT NULL,
    institutional_user_id integer DEFAULT 1 NOT NULL,
    db_user character varying(60) DEFAULT CURRENT_USER NOT NULL,
    operation_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    old_data jsonb,
    new_data jsonb,
    actor_id character varying(80),
    actor_name character varying(200),
    actor_email character varying(200),
    CONSTRAINT chk_audit_operation CHECK (((operation)::text = ANY (ARRAY[('INSERT'::character varying)::text, ('UPDATE'::character varying)::text, ('DELETE'::character varying)::text])))
);


ALTER TABLE public.auditlog_2026_h2 OWNER TO tecnm_admin;

--
-- Name: auditlog_default; Type: TABLE; Schema: public; Owner: tecnm_admin
--

CREATE TABLE public.auditlog_default (
    id bigint DEFAULT nextval('public.auditlog_id_seq'::regclass) NOT NULL,
    table_name character varying(60) NOT NULL,
    record_id integer,
    operation character varying(15) NOT NULL,
    institutional_user_id integer DEFAULT 1 NOT NULL,
    db_user character varying(60) DEFAULT CURRENT_USER NOT NULL,
    operation_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    old_data jsonb,
    new_data jsonb,
    actor_id character varying(80),
    actor_name character varying(200),
    actor_email character varying(200),
    CONSTRAINT chk_audit_operation CHECK (((operation)::text = ANY (ARRAY[('INSERT'::character varying)::text, ('UPDATE'::character varying)::text, ('DELETE'::character varying)::text])))
);


ALTER TABLE public.auditlog_default OWNER TO tecnm_admin;

--
-- Name: author; Type: TABLE; Schema: public; Owner: tecnm_admin
--

CREATE TABLE public.author (
    id integer NOT NULL,
    name character varying(100) NOT NULL,
    lastname character varying(100) NOT NULL,
    idusercreate integer DEFAULT 1 NOT NULL,
    datecreate timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    iduserupdate integer,
    dateupdate timestamp without time zone,
    iduserdelete integer,
    datedelete timestamp without time zone,
    idstatus bit(1) DEFAULT '1'::"bit" NOT NULL
);


ALTER TABLE public.author OWNER TO tecnm_admin;

--
-- Name: author_id_seq; Type: SEQUENCE; Schema: public; Owner: tecnm_admin
--

CREATE SEQUENCE public.author_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.author_id_seq OWNER TO tecnm_admin;

--
-- Name: author_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: tecnm_admin
--

ALTER SEQUENCE public.author_id_seq OWNED BY public.author.id;


--
-- Name: book; Type: TABLE; Schema: public; Owner: tecnm_admin
--

CREATE TABLE public.book (
    id integer NOT NULL,
    title character varying(255) NOT NULL,
    note text,
    author character varying(255),
    folio character varying(50) NOT NULL,
    isbn character varying(13),
    dewey character varying(50) NOT NULL,
    cutter character varying(50) NOT NULL,
    status_id integer NOT NULL,
    shelf_id integer NOT NULL,
    idusercreate integer DEFAULT 1 NOT NULL,
    datecreate timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    iduserupdate integer,
    dateupdate timestamp without time zone,
    iduserdelete integer,
    datedelete timestamp without time zone,
    idstatus bit(1) DEFAULT '1'::"bit" NOT NULL
);


ALTER TABLE public.book OWNER TO tecnm_admin;

--
-- Name: book_author; Type: TABLE; Schema: public; Owner: tecnm_admin
--

CREATE TABLE public.book_author (
    id integer NOT NULL,
    book_id integer NOT NULL,
    author_id integer NOT NULL,
    idusercreate integer DEFAULT 1 NOT NULL,
    datecreate timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    iduserupdate integer,
    dateupdate timestamp without time zone,
    iduserdelete integer,
    datedelete timestamp without time zone,
    idstatus bit(1) DEFAULT '1'::"bit" NOT NULL
);


ALTER TABLE public.book_author OWNER TO tecnm_admin;

--
-- Name: book_author_id_seq; Type: SEQUENCE; Schema: public; Owner: tecnm_admin
--

CREATE SEQUENCE public.book_author_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.book_author_id_seq OWNER TO tecnm_admin;

--
-- Name: book_author_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: tecnm_admin
--

ALTER SEQUENCE public.book_author_id_seq OWNED BY public.book_author.id;


--
-- Name: book_id_seq; Type: SEQUENCE; Schema: public; Owner: tecnm_admin
--

CREATE SEQUENCE public.book_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.book_id_seq OWNER TO tecnm_admin;

--
-- Name: book_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: tecnm_admin
--

ALTER SEQUENCE public.book_id_seq OWNED BY public.book.id;


--
-- Name: book_topic; Type: TABLE; Schema: public; Owner: tecnm_admin
--

CREATE TABLE public.book_topic (
    id integer NOT NULL,
    book_id integer NOT NULL,
    topic_id integer NOT NULL,
    idusercreate integer DEFAULT 1 NOT NULL,
    datecreate timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    iduserupdate integer,
    dateupdate timestamp without time zone,
    iduserdelete integer,
    datedelete timestamp without time zone,
    idstatus bit(1) DEFAULT '1'::"bit" NOT NULL
);


ALTER TABLE public.book_topic OWNER TO tecnm_admin;

--
-- Name: book_topic_id_seq; Type: SEQUENCE; Schema: public; Owner: tecnm_admin
--

CREATE SEQUENCE public.book_topic_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.book_topic_id_seq OWNER TO tecnm_admin;

--
-- Name: book_topic_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: tecnm_admin
--

ALTER SEQUENCE public.book_topic_id_seq OWNED BY public.book_topic.id;


--
-- Name: bookstatus; Type: TABLE; Schema: public; Owner: tecnm_admin
--

CREATE TABLE public.bookstatus (
    id integer NOT NULL,
    name character varying(50) NOT NULL,
    idusercreate integer DEFAULT 1 NOT NULL,
    datecreate timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    iduserupdate integer,
    dateupdate timestamp without time zone,
    iduserdelete integer,
    datedelete timestamp without time zone,
    idstatus bit(1) DEFAULT '1'::"bit" NOT NULL
);


ALTER TABLE public.bookstatus OWNER TO tecnm_admin;

--
-- Name: bookstatus_id_seq; Type: SEQUENCE; Schema: public; Owner: tecnm_admin
--

CREATE SEQUENCE public.bookstatus_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.bookstatus_id_seq OWNER TO tecnm_admin;

--
-- Name: bookstatus_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: tecnm_admin
--

ALTER SEQUENCE public.bookstatus_id_seq OWNED BY public.bookstatus.id;


--
-- Name: loan; Type: TABLE; Schema: public; Owner: tecnm_admin
--

CREATE TABLE public.loan (
    id integer NOT NULL,
    loan_folio character varying(20),
    book_id integer NOT NULL,
    external_user_id uuid NOT NULL,
    startdate date DEFAULT CURRENT_DATE NOT NULL,
    duedate date NOT NULL,
    returndate date,
    responsible character varying(150) NOT NULL,
    idusercreate integer DEFAULT 1 NOT NULL,
    datecreate timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    iduserupdate integer,
    dateupdate timestamp without time zone,
    iduserdelete integer,
    datedelete timestamp without time zone,
    idstatus bit(1) DEFAULT '1'::"bit" NOT NULL
);


ALTER TABLE public.loan OWNER TO tecnm_admin;

--
-- Name: loan_id_seq; Type: SEQUENCE; Schema: public; Owner: tecnm_admin
--

CREATE SEQUENCE public.loan_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.loan_id_seq OWNER TO tecnm_admin;

--
-- Name: loan_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: tecnm_admin
--

ALTER SEQUENCE public.loan_id_seq OWNED BY public.loan.id;


--
-- Name: major; Type: TABLE; Schema: public; Owner: tecnm_admin
--

CREATE TABLE public.major (
    id integer NOT NULL,
    name character varying(100) NOT NULL,
    idusercreate integer DEFAULT 1 NOT NULL,
    datecreate timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    iduserupdate integer,
    dateupdate timestamp without time zone,
    iduserdelete integer,
    datedelete timestamp without time zone,
    idstatus bit(1) DEFAULT '1'::"bit" NOT NULL
);


ALTER TABLE public.major OWNER TO tecnm_admin;

--
-- Name: major_id_seq; Type: SEQUENCE; Schema: public; Owner: tecnm_admin
--

CREATE SEQUENCE public.major_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.major_id_seq OWNER TO tecnm_admin;

--
-- Name: major_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: tecnm_admin
--

ALTER SEQUENCE public.major_id_seq OWNED BY public.major.id;


--
-- Name: role; Type: TABLE; Schema: public; Owner: tecnm_admin
--

CREATE TABLE public.role (
    id integer NOT NULL,
    name character varying(50) NOT NULL,
    description character varying(255),
    idusercreate integer DEFAULT 1 NOT NULL,
    datecreate timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    iduserupdate integer,
    dateupdate timestamp without time zone,
    iduserdelete integer,
    datedelete timestamp without time zone,
    idstatus bit(1) DEFAULT '1'::"bit" NOT NULL
);


ALTER TABLE public.role OWNER TO tecnm_admin;

--
-- Name: role_id_seq; Type: SEQUENCE; Schema: public; Owner: tecnm_admin
--

CREATE SEQUENCE public.role_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.role_id_seq OWNER TO tecnm_admin;

--
-- Name: role_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: tecnm_admin
--

ALTER SEQUENCE public.role_id_seq OWNED BY public.role.id;


--
-- Name: service; Type: TABLE; Schema: public; Owner: tecnm_admin
--

CREATE TABLE public.service (
    id integer NOT NULL,
    name character varying(100) NOT NULL,
    description character varying(255),
    idusercreate integer DEFAULT 1 NOT NULL,
    datecreate timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    iduserupdate integer,
    dateupdate timestamp without time zone,
    iduserdelete integer,
    datedelete timestamp without time zone,
    idstatus bit(1) DEFAULT '1'::"bit" NOT NULL
);


ALTER TABLE public.service OWNER TO tecnm_admin;

--
-- Name: service_id_seq; Type: SEQUENCE; Schema: public; Owner: tecnm_admin
--

CREATE SEQUENCE public.service_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.service_id_seq OWNER TO tecnm_admin;

--
-- Name: service_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: tecnm_admin
--

ALTER SEQUENCE public.service_id_seq OWNED BY public.service.id;


--
-- Name: shelf; Type: TABLE; Schema: public; Owner: tecnm_admin
--

CREATE TABLE public.shelf (
    id integer NOT NULL,
    name character varying(100) NOT NULL,
    estante_number integer NOT NULL,
    column_number integer NOT NULL,
    level_number integer NOT NULL,
    idusercreate integer DEFAULT 1 NOT NULL,
    datecreate timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    iduserupdate integer,
    dateupdate timestamp without time zone,
    iduserdelete integer,
    datedelete timestamp without time zone,
    idstatus bit(1) DEFAULT '1'::"bit" NOT NULL
);


ALTER TABLE public.shelf OWNER TO tecnm_admin;

--
-- Name: shelf_id_seq; Type: SEQUENCE; Schema: public; Owner: tecnm_admin
--

CREATE SEQUENCE public.shelf_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.shelf_id_seq OWNER TO tecnm_admin;

--
-- Name: shelf_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: tecnm_admin
--

ALTER SEQUENCE public.shelf_id_seq OWNED BY public.shelf.id;


--
-- Name: topic; Type: TABLE; Schema: public; Owner: tecnm_admin
--

CREATE TABLE public.topic (
    id integer NOT NULL,
    name character varying(100) NOT NULL,
    idusercreate integer DEFAULT 1 NOT NULL,
    datecreate timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    iduserupdate integer,
    dateupdate timestamp without time zone,
    iduserdelete integer,
    datedelete timestamp without time zone,
    idstatus bit(1) DEFAULT '1'::"bit" NOT NULL
);


ALTER TABLE public.topic OWNER TO tecnm_admin;

--
-- Name: topic_id_seq; Type: SEQUENCE; Schema: public; Owner: tecnm_admin
--

CREATE SEQUENCE public.topic_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.topic_id_seq OWNER TO tecnm_admin;

--
-- Name: topic_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: tecnm_admin
--

ALTER SEQUENCE public.topic_id_seq OWNED BY public.topic.id;


--
-- Name: user_access; Type: TABLE; Schema: public; Owner: tecnm_admin
--

CREATE TABLE public.user_access (
    id integer NOT NULL,
    email character varying(150) NOT NULL,
    role_id integer DEFAULT 3 NOT NULL,
    idusercreate integer DEFAULT 1 NOT NULL,
    datecreate timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    iduserupdate integer,
    dateupdate timestamp without time zone,
    iduserdelete integer,
    datedelete timestamp without time zone,
    idstatus bit(1) DEFAULT '1'::"bit" NOT NULL
);


ALTER TABLE public.user_access OWNER TO tecnm_admin;

--
-- Name: user_access_id_seq; Type: SEQUENCE; Schema: public; Owner: tecnm_admin
--

CREATE SEQUENCE public.user_access_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.user_access_id_seq OWNER TO tecnm_admin;

--
-- Name: user_access_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: tecnm_admin
--

ALTER SEQUENCE public.user_access_id_seq OWNED BY public.user_access.id;


--
-- Name: visit; Type: TABLE; Schema: public; Owner: tecnm_admin
--

CREATE TABLE public.visit (
    id integer NOT NULL,
    visitor_name character varying(150) NOT NULL,
    visitor_type character varying(20) DEFAULT 'Alumno'::character varying NOT NULL,
    gender character varying(20) NOT NULL,
    major_id integer,
    librarian_external_id uuid,
    service_id integer NOT NULL,
    entrydate timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    shift character varying(20) DEFAULT 'Matutino'::character varying NOT NULL,
    notes text,
    idusercreate integer DEFAULT 1 NOT NULL,
    datecreate timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    iduserupdate integer,
    dateupdate timestamp without time zone,
    iduserdelete integer,
    datedelete timestamp without time zone,
    idstatus bit(1) DEFAULT '1'::"bit" NOT NULL,
    CONSTRAINT chk_visit_gender CHECK (((gender)::text = ANY (ARRAY[('Masculino'::character varying)::text, ('Femenino'::character varying)::text]))),
    CONSTRAINT chk_visit_major_by_type CHECK (((((visitor_type)::text = 'Alumno'::text) AND (major_id IS NOT NULL)) OR (((visitor_type)::text = ANY (ARRAY[('Docente'::character varying)::text, ('Administrativo'::character varying)::text, ('Otro'::character varying)::text])) AND (major_id IS NULL)))),
    CONSTRAINT chk_visit_shift CHECK (((shift)::text = ANY (ARRAY[('Matutino'::character varying)::text, ('Vespertino'::character varying)::text]))),
    CONSTRAINT chk_visit_visitor_type CHECK (((visitor_type)::text = ANY (ARRAY[('Alumno'::character varying)::text, ('Docente'::character varying)::text, ('Administrativo'::character varying)::text, ('Otro'::character varying)::text])))
);


ALTER TABLE public.visit OWNER TO tecnm_admin;

--
-- Name: visit_id_seq; Type: SEQUENCE; Schema: public; Owner: tecnm_admin
--

CREATE SEQUENCE public.visit_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.visit_id_seq OWNER TO tecnm_admin;

--
-- Name: visit_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: tecnm_admin
--

ALTER SEQUENCE public.visit_id_seq OWNED BY public.visit.id;


--
-- Name: vw_active_loans_detail; Type: VIEW; Schema: public; Owner: tecnm_admin
--

CREATE VIEW public.vw_active_loans_detail AS
 SELECT l.id AS loan_id,
    l.loan_folio,
    bk.folio,
    bk.title AS book_title,
    l.external_user_id,
    l.startdate,
    l.duedate,
    l.returndate,
    l.responsible,
        CASE
            WHEN (l.returndate IS NOT NULL) THEN 'Devuelto'::text
            WHEN (l.duedate < CURRENT_DATE) THEN 'Vencido'::text
            WHEN (l.duedate = CURRENT_DATE) THEN 'Vence Hoy'::text
            ELSE 'En Tiempo'::text
        END AS loan_status
   FROM (public.loan l
     JOIN public.book bk ON ((bk.id = l.book_id)))
  WHERE (l.idstatus = '1'::"bit");


ALTER VIEW public.vw_active_loans_detail OWNER TO tecnm_admin;

--
-- Name: vw_attendance_summary_by_type; Type: VIEW; Schema: public; Owner: tecnm_admin
--

CREATE VIEW public.vw_attendance_summary_by_type AS
 SELECT date(v.entrydate) AS visit_date,
    v.visitor_type AS borrower_type,
    v.gender,
    v.shift,
    COALESCE(m.name, 'No aplica'::character varying) AS major,
    s.name AS service_name,
    count(v.id) AS total_visits
   FROM ((public.visit v
     LEFT JOIN public.major m ON ((m.id = v.major_id)))
     JOIN public.service s ON ((s.id = v.service_id)))
  WHERE (v.idstatus = '1'::"bit")
  GROUP BY (date(v.entrydate)), v.visitor_type, v.gender, v.shift, COALESCE(m.name, 'No aplica'::character varying), s.name;


ALTER VIEW public.vw_attendance_summary_by_type OWNER TO tecnm_admin;

--
-- Name: vw_inventory_metrics; Type: VIEW; Schema: public; Owner: tecnm_admin
--

CREATE VIEW public.vw_inventory_metrics AS
 SELECT count(*) FILTER (WHERE (idstatus = '1'::"bit")) AS total_books,
    count(*) FILTER (WHERE ((idstatus = '1'::"bit") AND (status_id = 1))) AS available_count,
    count(*) FILTER (WHERE ((idstatus = '1'::"bit") AND (status_id = 2))) AS borrowed_count,
    count(*) FILTER (WHERE ((idstatus = '1'::"bit") AND (status_id = 3))) AS repair_count,
    count(*) FILTER (WHERE ((idstatus = '1'::"bit") AND (status_id = 4))) AS discard_count,
    count(*) FILTER (WHERE ((idstatus = '1'::"bit") AND (status_id = 5))) AS catalog_count
   FROM public.book;


ALTER VIEW public.vw_inventory_metrics OWNER TO tecnm_admin;

--
-- Name: auditlog_2026_h1; Type: TABLE ATTACH; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.auditlog ATTACH PARTITION public.auditlog_2026_h1 FOR VALUES FROM ('2026-01-01 00:00:00') TO ('2026-07-01 00:00:00');


--
-- Name: auditlog_2026_h2; Type: TABLE ATTACH; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.auditlog ATTACH PARTITION public.auditlog_2026_h2 FOR VALUES FROM ('2026-07-01 00:00:00') TO ('2027-01-01 00:00:00');


--
-- Name: auditlog_default; Type: TABLE ATTACH; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.auditlog ATTACH PARTITION public.auditlog_default DEFAULT;


--
-- Name: auditlog id; Type: DEFAULT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.auditlog ALTER COLUMN id SET DEFAULT nextval('public.auditlog_id_seq'::regclass);


--
-- Name: author id; Type: DEFAULT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.author ALTER COLUMN id SET DEFAULT nextval('public.author_id_seq'::regclass);


--
-- Name: book id; Type: DEFAULT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.book ALTER COLUMN id SET DEFAULT nextval('public.book_id_seq'::regclass);


--
-- Name: book_author id; Type: DEFAULT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.book_author ALTER COLUMN id SET DEFAULT nextval('public.book_author_id_seq'::regclass);


--
-- Name: book_topic id; Type: DEFAULT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.book_topic ALTER COLUMN id SET DEFAULT nextval('public.book_topic_id_seq'::regclass);


--
-- Name: bookstatus id; Type: DEFAULT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.bookstatus ALTER COLUMN id SET DEFAULT nextval('public.bookstatus_id_seq'::regclass);


--
-- Name: loan id; Type: DEFAULT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.loan ALTER COLUMN id SET DEFAULT nextval('public.loan_id_seq'::regclass);


--
-- Name: major id; Type: DEFAULT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.major ALTER COLUMN id SET DEFAULT nextval('public.major_id_seq'::regclass);


--
-- Name: role id; Type: DEFAULT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.role ALTER COLUMN id SET DEFAULT nextval('public.role_id_seq'::regclass);


--
-- Name: service id; Type: DEFAULT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.service ALTER COLUMN id SET DEFAULT nextval('public.service_id_seq'::regclass);


--
-- Name: shelf id; Type: DEFAULT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.shelf ALTER COLUMN id SET DEFAULT nextval('public.shelf_id_seq'::regclass);


--
-- Name: topic id; Type: DEFAULT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.topic ALTER COLUMN id SET DEFAULT nextval('public.topic_id_seq'::regclass);


--
-- Name: user_access id; Type: DEFAULT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.user_access ALTER COLUMN id SET DEFAULT nextval('public.user_access_id_seq'::regclass);


--
-- Name: visit id; Type: DEFAULT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.visit ALTER COLUMN id SET DEFAULT nextval('public.visit_id_seq'::regclass);


--
-- Data for Name: auditlog_2026_h1; Type: TABLE DATA; Schema: public; Owner: tecnm_admin
--

COPY public.auditlog_2026_h1 (id, table_name, record_id, operation, institutional_user_id, db_user, operation_date, old_data, new_data, actor_id, actor_name, actor_email) FROM stdin;
\.


--
-- Data for Name: auditlog_2026_h2; Type: TABLE DATA; Schema: public; Owner: tecnm_admin
--

COPY public.auditlog_2026_h2 (id, table_name, record_id, operation, institutional_user_id, db_user, operation_date, old_data, new_data, actor_id, actor_name, actor_email) FROM stdin;
1	user_access	3	INSERT	1	tecnm_admin	2026-12-09 12:27:19.869655	\N	{"id": 3, "email": "i21050357@monclova.tecnm.mx", "role_id": 2, "idstatus": "1", "datecreate": "2026-12-09T18:27:19.728773", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
2	book	156	UPDATE	1	tecnm_admin	2026-12-09 12:31:39.875917	{"id": 156, "isbn": null, "note": null, "dewey": "005.73", "folio": "1766", "title": "Estructura de Datos Algoritmicos", "author": "Luis Joyanes Aguilar", "cutter": "J88E Ej.3", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 156, "isbn": null, "note": null, "dewey": "005.73", "folio": "1766", "title": "Estructura de Datos Algoritmicos", "author": "Luis Joyanes Aguilar", "cutter": "J88E Ej.3", "idstatus": "1", "shelf_id": 1, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": "2026-12-09T18:31:39.675058", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
3	loan	1	INSERT	1	tecnm_admin	2026-12-09 12:31:39.875917	\N	{"id": 1, "book_id": 156, "duedate": "2026-12-14", "idstatus": "1", "startdate": "2026-12-09", "datecreate": "2026-12-09T18:31:39.675058", "datedelete": null, "dateupdate": null, "loan_folio": "PR-2026-0001", "returndate": null, "responsible": "Lic. Martha Elena Vázquez Torres", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null, "external_user_id": "734822df-c0c4-4307-bb32-285da47db83d"}	\N	\N	\N
4	book	156	UPDATE	1	tecnm_admin	2026-12-09 12:32:38.580387	{"id": 156, "isbn": null, "note": null, "dewey": "005.73", "folio": "1766", "title": "Estructura de Datos Algoritmicos", "author": "Luis Joyanes Aguilar", "cutter": "J88E Ej.3", "idstatus": "1", "shelf_id": 1, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": "2026-12-09T18:31:39.675058", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 156, "isbn": null, "note": null, "dewey": "005.73", "folio": "1766", "title": "Estructura de Datos Algoritmicos", "author": "Luis Joyanes Aguilar", "cutter": "J88E Ej.3", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": "2026-12-09T18:32:38.571037", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
5	loan	1	UPDATE	1	tecnm_admin	2026-12-09 12:32:38.580387	{"id": 1, "book_id": 156, "duedate": "2026-12-14", "idstatus": "1", "startdate": "2026-12-09", "datecreate": "2026-12-09T18:31:39.675058", "datedelete": null, "dateupdate": null, "loan_folio": "PR-2026-0001", "returndate": null, "responsible": "Lic. Martha Elena Vázquez Torres", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null, "external_user_id": "734822df-c0c4-4307-bb32-285da47db83d"}	{"id": 1, "book_id": 156, "duedate": "2026-12-14", "idstatus": "1", "startdate": "2026-12-09", "datecreate": "2026-12-09T18:31:39.675058", "datedelete": null, "dateupdate": "2026-12-09T18:32:38.571037", "loan_folio": "PR-2026-0001", "returndate": "2026-12-09", "responsible": "Lic. Martha Elena Vázquez Torres", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null, "external_user_id": "734822df-c0c4-4307-bb32-285da47db83d"}	\N	\N	\N
6	book	157	UPDATE	1	tecnm_admin	2026-12-09 12:33:43.694276	{"id": 157, "isbn": null, "note": null, "dewey": "005.73", "folio": "1535", "title": "Estructura de datos con CyC++", "author": "Yedidyah L.", "cutter": "L285E", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 157, "isbn": null, "note": null, "dewey": "005.73", "folio": "1535", "title": "Estructura de datos con CyC++", "author": "Yedidyah L.", "cutter": "L285E", "idstatus": "1", "shelf_id": 1, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": "2026-12-09T18:33:43.641516", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
7	loan	2	INSERT	1	tecnm_admin	2026-12-09 12:33:43.694276	\N	{"id": 2, "book_id": 157, "duedate": "2026-12-14", "idstatus": "1", "startdate": "2026-12-09", "datecreate": "2026-12-09T18:33:43.641516", "datedelete": null, "dateupdate": null, "loan_folio": "PR-2026-0002", "returndate": null, "responsible": "Lic. Martha Elena Vázquez Torres", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null, "external_user_id": "734822df-c0c4-4307-bb32-285da47db83d"}	\N	\N	\N
8	user_access	2	UPDATE	1	tecnm_admin	2026-12-09 12:55:54.050922	{"id": 2, "email": "i23050353@monclova.tecnm.mx", "role_id": 2, "idstatus": "1", "datecreate": "2026-12-09T12:02:11.70089", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 2, "email": "i23050353@monclova.tecnm.mx", "role_id": 1, "idstatus": "1", "datecreate": "2026-12-09T12:02:11.70089", "datedelete": null, "dateupdate": "2026-12-09T18:55:54.027375", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
9	user_access	2	UPDATE	1	tecnm_admin	2026-12-09 12:55:56.015322	{"id": 2, "email": "i23050353@monclova.tecnm.mx", "role_id": 1, "idstatus": "1", "datecreate": "2026-12-09T12:02:11.70089", "datedelete": null, "dateupdate": "2026-12-09T18:55:54.027375", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 2, "email": "i23050353@monclova.tecnm.mx", "role_id": 3, "idstatus": "1", "datecreate": "2026-12-09T12:02:11.70089", "datedelete": null, "dateupdate": "2026-12-09T18:55:56.010523", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
10	user_access	2	UPDATE	1	tecnm_admin	2026-12-09 12:59:09.721333	{"id": 2, "email": "i23050353@monclova.tecnm.mx", "role_id": 3, "idstatus": "1", "datecreate": "2026-12-09T12:02:11.70089", "datedelete": null, "dateupdate": "2026-12-09T18:55:56.010523", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 2, "email": "i23050353@monclova.tecnm.mx", "role_id": 2, "idstatus": "1", "datecreate": "2026-12-09T12:02:11.70089", "datedelete": null, "dateupdate": "2026-12-09T18:59:09.717155", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
11	user_access	2	UPDATE	1	tecnm_admin	2026-12-09 12:59:40.39381	{"id": 2, "email": "i23050353@monclova.tecnm.mx", "role_id": 2, "idstatus": "1", "datecreate": "2026-12-09T12:02:11.70089", "datedelete": null, "dateupdate": "2026-12-09T18:59:09.717155", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 2, "email": "i23050353@monclova.tecnm.mx", "role_id": 1, "idstatus": "1", "datecreate": "2026-12-09T12:02:11.70089", "datedelete": null, "dateupdate": "2026-12-09T18:59:40.388934", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
12	user_access	2	UPDATE	1	tecnm_admin	2026-12-09 13:04:24.884601	{"id": 2, "email": "i23050353@monclova.tecnm.mx", "role_id": 1, "idstatus": "1", "datecreate": "2026-12-09T12:02:11.70089", "datedelete": null, "dateupdate": "2026-12-09T18:59:40.388934", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 2, "email": "i23050353@monclova.tecnm.mx", "role_id": 3, "idstatus": "1", "datecreate": "2026-12-09T12:02:11.70089", "datedelete": null, "dateupdate": "2026-12-09T19:04:24.873112", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
13	user_access	2	UPDATE	1	tecnm_admin	2026-12-09 13:04:25.547313	{"id": 2, "email": "i23050353@monclova.tecnm.mx", "role_id": 3, "idstatus": "1", "datecreate": "2026-12-09T12:02:11.70089", "datedelete": null, "dateupdate": "2026-12-09T19:04:24.873112", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 2, "email": "i23050353@monclova.tecnm.mx", "role_id": 2, "idstatus": "1", "datecreate": "2026-12-09T12:02:11.70089", "datedelete": null, "dateupdate": "2026-12-09T19:04:25.542686", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
14	book	147	UPDATE	1	tecnm_admin	2026-12-09 13:13:59.805578	{"id": 147, "isbn": null, "note": null, "dewey": "153.9", "folio": "3547", "title": "La Inteligencia Emocional", "author": "Vergara", "cutter": "G625I", "idstatus": "1", "shelf_id": 5, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 147, "isbn": null, "note": null, "dewey": "153.9", "folio": "3547", "title": "La Inteligencia Emocional", "author": "Vergara", "cutter": "G625I", "idstatus": "1", "shelf_id": 5, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": "2026-12-09T19:13:59.745499", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
15	loan	3	INSERT	1	tecnm_admin	2026-12-09 13:13:59.805578	\N	{"id": 3, "book_id": 147, "duedate": "2026-12-14", "idstatus": "1", "startdate": "2026-12-09", "datecreate": "2026-12-09T19:13:59.745499", "datedelete": null, "dateupdate": null, "loan_folio": "PR-2026-0003", "returndate": null, "responsible": "Lic. Martha Elena Vázquez Torres", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null, "external_user_id": "e5473a07-fe11-4190-a329-cdb50d91db40"}	\N	\N	\N
16	visit	1	DELETE	1	tecnm_admin	2026-12-09 13:27:13.165892	{"id": 1, "notes": "Consulta de bibliografía para proyecto de Sistemas Operativos", "shift": "Matutino", "gender": "Masculino", "idstatus": "1", "major_id": 1, "entrydate": "2026-12-07T12:02:11.707127", "datecreate": "2026-12-09T12:02:11.707127", "datedelete": null, "dateupdate": null, "service_id": 1, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null, "visitor_name": "Carlos Alberto Mendoza Rivas", "visitor_type": "Alumno", "librarian_external_id": null}	\N	\N	\N	\N
17	visit	2	DELETE	1	tecnm_admin	2026-12-09 13:27:13.165892	{"id": 2, "notes": "Acceso a base de datos digital IEEE", "shift": "Matutino", "gender": "Femenino", "idstatus": "1", "major_id": 1, "entrydate": "2026-12-08T12:02:11.707127", "datecreate": "2026-12-09T12:02:11.707127", "datedelete": null, "dateupdate": null, "service_id": 2, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null, "visitor_name": "Ana Sofía Garza Villalobos", "visitor_type": "Alumno", "librarian_external_id": null}	\N	\N	\N	\N
18	visit	3	DELETE	1	tecnm_admin	2026-12-09 13:27:13.165892	{"id": 3, "notes": "Reunión de equipo para proyecto integrador", "shift": "Vespertino", "gender": "Masculino", "idstatus": "1", "major_id": 6, "entrydate": "2026-12-09T08:02:11.707127", "datecreate": "2026-12-09T12:02:11.707127", "datedelete": null, "dateupdate": null, "service_id": 3, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null, "visitor_name": "Luis Fernando Treviño Peña", "visitor_type": "Alumno", "librarian_external_id": null}	\N	\N	\N	\N
19	visit	4	DELETE	1	tecnm_admin	2026-12-09 13:27:13.165892	{"id": 4, "notes": "Clase de Bases de Datos en sala audiovisual", "shift": "Matutino", "gender": "Masculino", "idstatus": "1", "major_id": null, "entrydate": "2026-12-09T11:02:11.707127", "datecreate": "2026-12-09T12:02:11.707127", "datedelete": null, "dateupdate": null, "service_id": 4, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null, "visitor_name": "Ing. Roberto Hernández Dávila", "visitor_type": "Docente", "librarian_external_id": null}	\N	\N	\N	\N
20	visit	1	INSERT	1	tecnm_admin	2026-12-09 13:33:25.307528	\N	{"id": 1, "notes": "Préstamo", "shift": "Matutino", "gender": "Femenino", "idstatus": "1", "major_id": 1, "entrydate": "2026-12-09T13:33:25.257485", "datecreate": "2026-12-09T19:33:25.257506", "datedelete": null, "dateupdate": null, "service_id": 2, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null, "visitor_name": "Odeth Ayellén Peña Gómez", "visitor_type": "Alumno", "librarian_external_id": "a7248a37-d0ab-457f-836b-e1dd039a3996"}	\N	\N	\N
21	book	141	UPDATE	1	tecnm_admin	2026-12-09 13:45:17.431055	{"id": 141, "isbn": null, "note": null, "dewey": "333.7932", "folio": "1932", "title": "Lecciones de Electricidad", "author": "J. Ney / G. Louis", "cutter": "N568L", "idstatus": "1", "shelf_id": 6, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 141, "isbn": null, "note": null, "dewey": "333.7932", "folio": "1932", "title": "Lecciones de Electricidad", "author": "J. Ney / G. Louis", "cutter": "N568L", "idstatus": "1", "shelf_id": 6, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
22	book	142	UPDATE	1	tecnm_admin	2026-12-09 13:45:17.431055	{"id": 142, "isbn": null, "note": null, "dewey": "005.133", "folio": "4346", "title": "Programación TRANSACT", "author": "Manuel Torres", "cutter": "T636s", "idstatus": "1", "shelf_id": 1, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 142, "isbn": null, "note": null, "dewey": "005.133", "folio": "4346", "title": "Programación TRANSACT", "author": "Manuel Torres", "cutter": "T636s", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
23	book	143	UPDATE	1	tecnm_admin	2026-12-09 13:45:17.431055	{"id": 143, "isbn": null, "note": null, "dewey": "005.74", "folio": "5005", "title": "Aprenda Programación Microsoft SQL", "author": "Rebeca M. Riordan", "cutter": "R56", "idstatus": "1", "shelf_id": 1, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 143, "isbn": null, "note": null, "dewey": "005.74", "folio": "5005", "title": "Aprenda Programación Microsoft SQL", "author": "Rebeca M. Riordan", "cutter": "R56", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
24	book	144	UPDATE	1	tecnm_admin	2026-12-09 13:45:17.431055	{"id": 144, "isbn": null, "note": null, "dewey": "621.902", "folio": "4343", "title": "Tecnología de las Máquinas Herramientas", "author": "Steve F. Krar / Arthur. Gill / Peter Smid", "cutter": "K898t 2009", "idstatus": "1", "shelf_id": 6, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 144, "isbn": null, "note": null, "dewey": "621.902", "folio": "4343", "title": "Tecnología de las Máquinas Herramientas", "author": "Steve F. Krar / Arthur. Gill / Peter Smid", "cutter": "K898t 2009", "idstatus": "1", "shelf_id": 6, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
25	book	145	UPDATE	1	tecnm_admin	2026-12-09 13:45:17.431055	{"id": 145, "isbn": null, "note": null, "dewey": "005.133", "folio": "4075", "title": "C++ Como Programar", "author": "Daitel", "cutter": "D324e Ej.1", "idstatus": "1", "shelf_id": 1, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 145, "isbn": null, "note": null, "dewey": "005.133", "folio": "4075", "title": "C++ Como Programar", "author": "Daitel", "cutter": "D324e Ej.1", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
26	book	146	UPDATE	1	tecnm_admin	2026-12-09 13:45:17.431055	{"id": 146, "isbn": null, "note": null, "dewey": "830.39", "folio": "1611", "title": "Ruta Interior", "author": "Hermann Hesse", "cutter": "H586r", "idstatus": "1", "shelf_id": 5, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 146, "isbn": null, "note": null, "dewey": "830.39", "folio": "1611", "title": "Ruta Interior", "author": "Hermann Hesse", "cutter": "H586r", "idstatus": "1", "shelf_id": 5, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
27	book	148	UPDATE	1	tecnm_admin	2026-12-09 13:45:17.431055	{"id": 148, "isbn": null, "note": null, "dewey": "005.13", "folio": "1799", "title": "Programacion en algoritmos", "author": "Luis Joyanes Aguilar", "cutter": "E96XJ", "idstatus": "1", "shelf_id": 1, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 148, "isbn": null, "note": null, "dewey": "005.13", "folio": "1799", "title": "Programacion en algoritmos", "author": "Luis Joyanes Aguilar", "cutter": "E96XJ", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
28	book	149	UPDATE	1	tecnm_admin	2026-12-09 13:45:17.431055	{"id": 149, "isbn": null, "note": null, "dewey": "005.73", "folio": "4812", "title": "Estructuras de datos Básicas", "author": "Silvia Guardiati", "cutter": "G914e", "idstatus": "1", "shelf_id": 1, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 149, "isbn": null, "note": null, "dewey": "005.73", "folio": "4812", "title": "Estructuras de datos Básicas", "author": "Silvia Guardiati", "cutter": "G914e", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
29	book	150	UPDATE	1	tecnm_admin	2026-12-09 13:45:17.431055	{"id": 150, "isbn": null, "note": null, "dewey": "005.73", "folio": "1765", "title": "Estructuras de datos", "author": "Luis Joyanes Aguilar", "cutter": "J88E", "idstatus": "1", "shelf_id": 1, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 150, "isbn": null, "note": null, "dewey": "005.73", "folio": "1765", "title": "Estructuras de datos", "author": "Luis Joyanes Aguilar", "cutter": "J88E", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
30	book	151	UPDATE	1	tecnm_admin	2026-12-09 13:45:17.431055	{"id": 151, "isbn": null, "note": null, "dewey": "005.73", "folio": "4686", "title": "Estructuras de datos a objetos algoritmos", "author": "Silvia Guardiati", "cutter": "G914e", "idstatus": "1", "shelf_id": 1, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 151, "isbn": null, "note": null, "dewey": "005.73", "folio": "4686", "title": "Estructuras de datos a objetos algoritmos", "author": "Silvia Guardiati", "cutter": "G914e", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
31	book	152	UPDATE	1	tecnm_admin	2026-12-09 13:45:17.431055	{"id": 152, "isbn": null, "note": null, "dewey": "005.73", "folio": "263", "title": "Estructuras de datos con CYC++", "author": "Luis Joyanes Aguilar", "cutter": "L585e", "idstatus": "1", "shelf_id": 1, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 152, "isbn": null, "note": null, "dewey": "005.73", "folio": "263", "title": "Estructuras de datos con CYC++", "author": "Luis Joyanes Aguilar", "cutter": "L585e", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
32	book	153	UPDATE	1	tecnm_admin	2026-12-09 13:45:17.431055	{"id": 153, "isbn": null, "note": null, "dewey": "005.73", "folio": "1764", "title": "Estructura de datos", "author": "Luis Joyanes Aguilar", "cutter": "J88E", "idstatus": "1", "shelf_id": 1, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 153, "isbn": null, "note": null, "dewey": "005.73", "folio": "1764", "title": "Estructura de datos", "author": "Luis Joyanes Aguilar", "cutter": "J88E", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
33	book	154	UPDATE	1	tecnm_admin	2026-12-09 13:45:17.431055	{"id": 154, "isbn": null, "note": null, "dewey": "005.13", "folio": "3542", "title": "El Lenguaje de programación", "author": "Kernichan / Ritchie", "cutter": "K399L", "idstatus": "1", "shelf_id": 1, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 154, "isbn": null, "note": null, "dewey": "005.13", "folio": "3542", "title": "El Lenguaje de programación", "author": "Kernichan / Ritchie", "cutter": "K399L", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
34	book	155	UPDATE	1	tecnm_admin	2026-12-09 13:45:17.431055	{"id": 155, "isbn": null, "note": null, "dewey": "005.73", "folio": "1536", "title": "Estructura de datos con CyC++", "author": "Yedidyah L.", "cutter": "L265E", "idstatus": "1", "shelf_id": 1, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 155, "isbn": null, "note": null, "dewey": "005.73", "folio": "1536", "title": "Estructura de datos con CyC++", "author": "Yedidyah L.", "cutter": "L265E", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
35	book	158	UPDATE	1	tecnm_admin	2026-12-09 13:45:17.431055	{"id": 158, "isbn": null, "note": null, "dewey": "005.3", "folio": "4536", "title": "Programacion con C metodologia", "author": "Luis Joyanes Aguilar", "cutter": "J88p", "idstatus": "1", "shelf_id": 1, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 158, "isbn": null, "note": null, "dewey": "005.3", "folio": "4536", "title": "Programacion con C metodologia", "author": "Luis Joyanes Aguilar", "cutter": "J88p", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
36	book	159	UPDATE	1	tecnm_admin	2026-12-09 13:45:17.431055	{"id": 159, "isbn": null, "note": null, "dewey": "005.73", "folio": "1767", "title": "Estructura de datos algorítmicos", "author": "Luis Joyanes Aguilar", "cutter": "J88E Ej.4", "idstatus": "1", "shelf_id": 1, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 159, "isbn": null, "note": null, "dewey": "005.73", "folio": "1767", "title": "Estructura de datos algorítmicos", "author": "Luis Joyanes Aguilar", "cutter": "J88E Ej.4", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
37	book	160	UPDATE	1	tecnm_admin	2026-12-09 13:45:17.431055	{"id": 160, "isbn": null, "note": null, "dewey": "005.73", "folio": "1534", "title": "Estructura de datos con CyC++", "author": "Yedidyah L.", "cutter": "L285E", "idstatus": "1", "shelf_id": 1, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 160, "isbn": null, "note": null, "dewey": "005.73", "folio": "1534", "title": "Estructura de datos con CyC++", "author": "Yedidyah L.", "cutter": "L285E", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
38	book	161	UPDATE	1	tecnm_admin	2026-12-09 13:45:17.431055	{"id": 161, "isbn": null, "note": null, "dewey": "005.133", "folio": "1269", "title": "Estructura de Datos con Pascal", "author": "Aron M. Tenen baum", "cutter": "T292e", "idstatus": "1", "shelf_id": 1, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 161, "isbn": null, "note": null, "dewey": "005.133", "folio": "1269", "title": "Estructura de Datos con Pascal", "author": "Aron M. Tenen baum", "cutter": "T292e", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
39	book	162	UPDATE	1	tecnm_admin	2026-12-09 13:45:17.431055	{"id": 162, "isbn": null, "note": null, "dewey": "810.6", "folio": "3002", "title": "Libros Condensados", "author": null, "cutter": "L6979", "idstatus": "1", "shelf_id": 5, "status_id": 2, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 162, "isbn": null, "note": null, "dewey": "810.6", "folio": "3002", "title": "Libros Condensados", "author": null, "cutter": "L6979", "idstatus": "1", "shelf_id": 5, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
40	user_access	4	INSERT	1	tecnm_admin	2026-12-09 17:48:04.419539	\N	{"id": 4, "email": "e25050036@monclova.tecnm.mx", "role_id": 2, "idstatus": "1", "datecreate": "2026-12-09T23:48:04.291084", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
41	book	163	INSERT	1	tecnm_admin	2026-12-09 17:51:51.672874	\N	{"id": 163, "isbn": "9786070913648", "note": "10ma edición editorial Porrua • ISBN: 978-60-70913-64-8", "dewey": "883", "folio": "5006", "title": "La Odisea", "author": "Homero", "cutter": "H766", "idstatus": "1", "shelf_id": 61, "status_id": 1, "datecreate": "2026-12-09T23:51:51.623234", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
42	book_topic	163	INSERT	1	tecnm_admin	2026-12-09 17:51:51.697163	\N	{"id": 163, "book_id": 163, "idstatus": "1", "topic_id": 5, "datecreate": "2026-12-09T23:51:51.683769", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	\N	\N	\N
44	book	164	INSERT	1	tecnm_admin	2026-12-09 18:09:48.884612	\N	{"id": 164, "isbn": "9780829770544", "note": "nueva reina valera 1960 • ISBN: 978-08-29770-54-4", "dewey": "B582", "folio": "5007", "title": "La biblia", "author": "Reina valera", "cutter": "22056", "idstatus": "1", "shelf_id": 34, "status_id": 1, "datecreate": "2026-12-10T00:09:48.797653", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	8f8b2afd-594b-49ba-b3a9-1991e521eeb7	PE�A GOMEZ ELIKE OBED	e25050036@monclova.tecnm.mx
45	book_topic	164	INSERT	1	tecnm_admin	2026-12-09 18:09:48.923865	\N	{"id": 164, "book_id": 164, "idstatus": "1", "topic_id": 5, "datecreate": "2026-12-10T00:09:48.91078", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	8f8b2afd-594b-49ba-b3a9-1991e521eeb7	PE�A GOMEZ ELIKE OBED	e25050036@monclova.tecnm.mx
46	book	148	UPDATE	1	tecnm_admin	2026-12-09 18:31:52.353674	{"id": 148, "isbn": null, "note": null, "dewey": "005.13", "folio": "1799", "title": "Programacion en algoritmos", "author": "Luis Joyanes Aguilar", "cutter": "E96XJ", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 148, "isbn": null, "note": "Acervo institucional TecNM Monclova • Motivo de baja: Extraviado", "dewey": "005.13", "folio": "1799", "title": "Programacion en algoritmos", "author": "Luis Joyanes Aguilar", "cutter": "E96XJ", "idstatus": "1", "shelf_id": 1, "status_id": 4, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": "2026-12-10T00:31:52.331859", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	a7248a37-d0ab-457f-836b-e1dd039a3996	PEÑA GOMEZ ODETH AYELLEN	i23050353@monclova.tecnm.mx
47	book	154	UPDATE	1	tecnm_admin	2026-12-09 18:33:44.176262	{"id": 154, "isbn": null, "note": null, "dewey": "005.13", "folio": "3542", "title": "El Lenguaje de programación", "author": "Kernichan / Ritchie", "cutter": "K399L", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 154, "isbn": null, "note": "Acervo institucional TecNM Monclova • Motivo de baja: Extraviado", "dewey": "005.13", "folio": "3542", "title": "El Lenguaje de programación", "author": "Kernichan / Ritchie", "cutter": "K399L", "idstatus": "1", "shelf_id": 1, "status_id": 4, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": "2026-12-10T00:33:44.175266", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	a7248a37-d0ab-457f-836b-e1dd039a3996	PEÑA GOMEZ ODETH AYELLEN	i23050353@monclova.tecnm.mx
48	book	145	UPDATE	1	tecnm_admin	2026-12-09 18:33:54.217905	{"id": 145, "isbn": null, "note": null, "dewey": "005.133", "folio": "4075", "title": "C++ Como Programar", "author": "Daitel", "cutter": "D324e Ej.1", "idstatus": "1", "shelf_id": 1, "status_id": 1, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": null, "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	{"id": 145, "isbn": null, "note": "Acervo institucional TecNM Monclova • Motivo de baja: Extraviado", "dewey": "005.133", "folio": "4075", "title": "C++ Como Programar", "author": "Daitel", "cutter": "D324e Ej.1", "idstatus": "1", "shelf_id": 1, "status_id": 4, "datecreate": "2026-12-09T12:02:11.685692", "datedelete": null, "dateupdate": "2026-12-10T00:33:54.214639", "idusercreate": 1, "iduserdelete": null, "iduserupdate": null}	a7248a37-d0ab-457f-836b-e1dd039a3996	PEÑA GOMEZ ODETH AYELLEN	i23050353@monclova.tecnm.mx
\.


--
-- Data for Name: auditlog_default; Type: TABLE DATA; Schema: public; Owner: tecnm_admin
--

COPY public.auditlog_default (id, table_name, record_id, operation, institutional_user_id, db_user, operation_date, old_data, new_data, actor_id, actor_name, actor_email) FROM stdin;
\.


--
-- Data for Name: author; Type: TABLE DATA; Schema: public; Owner: tecnm_admin
--

COPY public.author (id, name, lastname, idusercreate, datecreate, iduserupdate, dateupdate, iduserdelete, datedelete, idstatus) FROM stdin;
1	Alberto Trueba Urbina. Jorge Trueba	Barrera.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
2	Ana María Alvarado	Larios.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
3	Anaya	Editores.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
4	Aron M. Tenen	baum	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
5	Barsa International Publishers,	inc.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
6	Bryan	Pfaffenberger.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
7	Carlos Flores	Revuelta	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
8	Carlos Javier	Sanz	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
9	Coordinación Subsectorial de	Normas.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
10	Cultural, S.	A.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
11	Daitel	Institucional	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
12	Dan Gookin. Wally Wang. Chris Van	Buren.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
13	Douglas M.	Considine	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
14	Ediciones	ALF.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
15	Ediciones	Delma.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
16	Ediciones Fiscales	ISEF.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
17	Editores	Anaya	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
18	Editores	HORCASITAS.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
19	Editorial	Berbera	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
20	Editorial	Porrúa	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
21	Editorial	Trillas.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
22	Encyclopaedia Britannica Publishers,	inc.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
23	Enríquez	Harper	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
24	Gustavo Gasca	Bretón.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
25	Héctor G.	Tejera.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
26	Hermann	Hesse	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
27	Humberto	Musacchio	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
28	Interpac.	Institucional	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
29	Intituto Mexicano de Contadores	Publicos.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
30	J. Ney / G.	Louis	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
31	José de Jesús Gonzáles	Serna.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
32	José Rogelio	Alvarez	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
33	Kernichan /	Ritchie	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
34	Larousse	Institucional	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
35	Lazcano Garza	Editores.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
36	Limusa	Institucional	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
37	Luis Joyanes	Aguilar	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
38	Manuel	Torres	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
39	Miguel	Carbonell.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
40	Nazario S. Ortiz Garza. Lic. Francisco Lopez	Serrano.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
41	Peter	Dyson	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
42	Promexa	Institucional	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
43	Raúl	Brañes.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
44	Rebeca M.	Riordan	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
45	Ruth Harf, Delia Azzerboni, Sandra Sánchez y Néstor	Zorzoli	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
46	SEP	Institucional	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
47	Silvia	Guardiati	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
48	SISTA	Institucional	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
49	Soto	Álvarez.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
50	Steve F. Krar / Arthur. Gill / Peter	Smid	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
51	V. Daniel	Hunt	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
52	Vergara	Institucional	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
53	Yedidyah	L.	1	2026-12-09 12:02:11.687073	\N	\N	\N	\N	1
\.


--
-- Data for Name: book; Type: TABLE DATA; Schema: public; Owner: tecnm_admin
--

COPY public.book (id, title, note, author, folio, isbn, dewey, cutter, status_id, shelf_id, idusercreate, datecreate, iduserupdate, dateupdate, iduserdelete, datedelete, idstatus) FROM stdin;
1	Diccionario de Informática	\N	Cultural, S. A.	69	\N	C004	D545	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
2	Enciclopedia Universal Diana	\N	\N	5000	\N	C030	E56	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
3	Diccionario ilustrado de Computación para Inexpertos	\N	Dan Gookin. Wally Wang. Chris Van Buren.	74	\N	C004	G659	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
4	Diccionario Enciclopédico de Informática	Volumen 1	Héctor G. Tejera.	1460	\N	C004	T253d V.1	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
5	Diccionario Enciclopédico de Informática	Volumen 2	Héctor G. Tejera.	1461	\N	C004	T253dV.2	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
6	Diccionario para Usuarios de Computadoras	\N	Bryan Pfaffenberger.	71	\N	C004	P523d	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
7	Diccionarios de redes	\N	Peter Dyson	72	\N	C004.6	D994d	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
8	Diccionarios de redes	\N	Peter Dyson	73	\N	C004.6	D994d	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
9	Diccionario de la computación e internet	\N	Editorial Trillas.	76	\N	C004.678	D545	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
10	Hispánica	\N	Encyclopaedia Britannica Publishers, inc.	3	\N	C036	B862 V.1	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
11	Hispánica	\N	Encyclopaedia Britannica Publishers, inc.	4	\N	C036	B862 V.2	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
12	Hispánica	\N	Encyclopaedia Britannica Publishers, inc.	5	\N	C036	B862 V.3	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
13	Hispánica	\N	Encyclopaedia Britannica Publishers, inc.	6	\N	C036	B862 V.4	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
14	Hispánica	\N	Encyclopaedia Britannica Publishers, inc.	7	\N	C036	B862 V.5	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
15	Hispánica	\N	Encyclopaedia Britannica Publishers, inc.	8	\N	C036	B862 V.6	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
16	Hispánica	\N	Encyclopaedia Britannica Publishers, inc.	9	\N	C036	B862 V.7	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
17	Hispánica	\N	Encyclopaedia Britannica Publishers, inc.	10	\N	C036	B862 V.8	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
18	Hispánica	\N	Encyclopaedia Britannica Publishers, inc.	11	\N	C036	B862 V.9	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
19	Hispánica	\N	Encyclopaedia Britannica Publishers, inc.	12	\N	C036	B862 V.10	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
20	Hispánica	\N	Encyclopaedia Britannica Publishers, inc.	13	\N	C036	B862 V.11	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
21	Hispánica	\N	Encyclopaedia Britannica Publishers, inc.	14	\N	C036	B862 V.12	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
22	Hispánica	\N	Encyclopaedia Britannica Publishers, inc.	15	\N	C036	B862 V.13	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
23	Hispánica	\N	Encyclopaedia Britannica Publishers, inc.	16	\N	C036	B862 V.14	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
24	Hispánica Millennium	\N	Barsa International Publishers, inc.	20	\N	C036	H673 2000 V.1	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
25	Hispánica Millennium	\N	Barsa International Publishers, inc.	21	\N	C036	H673 2000 V.2	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
26	Hispánica Millennium	\N	Barsa International Publishers, inc.	22	\N	C036	H673 2000 V.3	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
27	Hispánica Millennium	\N	Barsa International Publishers, inc.	23	\N	C036	H673 2000 V.4	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
28	Hispánica Millennium	\N	Barsa International Publishers, inc.	24	\N	C036	H673 2000 V.5	1	7	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
29	Hispánica Millennium	\N	Barsa International Publishers, inc.	25	\N	C036	H673 2000 V.6	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
30	Hispánica Millennium	\N	Barsa International Publishers, inc.	26	\N	C036	H673 2000 V.7	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
31	Hispánica Millennium	\N	Barsa International Publishers, inc.	27	\N	C036	H673 2000 V.8	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
32	Hispánica Millennium	\N	Barsa International Publishers, inc.	28	\N	C036	H673 2000 V.9	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
33	Hispánica Millennium	\N	Barsa International Publishers, inc.	29	\N	C036	H673 2000 V.10	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
34	Hispánica Millennium	\N	Barsa International Publishers, inc.	30	\N	C036	H673 2000 V.11	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
35	Hispánica Millennium	\N	Barsa International Publishers, inc.	31	\N	C036	H673 2000 V.12	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
36	Hispánica Millennium	\N	Barsa International Publishers, inc.	32	\N	C036	H673 2000 V.13	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
37	Hispánica Millennium	\N	Barsa International Publishers, inc.	33	\N	C036	H673 2000 V.14	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
38	Hispánica Micropedia e Índice	\N	Encyclopaedia Britannica Publishers, inc.	1	\N	C036	H673  MICROPEDIA V.1	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
39	Hispánica Micropedia e Índice	\N	Encyclopaedia Britannica Publishers, inc.	2	\N	C036	H673 MICROPEDIA V.2	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
40	Hispánica Micropedia e Índice	\N	Barsa International Publishers, inc.	18	\N	C036	H673  2000  MICROPEDIA	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
41	Hispánica Micropedia e Índice	\N	Barsa International Publishers, inc.	19	\N	C036	H673  2000  MICROPEDIA	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
42	Hispánica Micropedia e Índice	\N	Encyclopaedia Britannica Publishers, inc.	17	\N	C036	H673  DATAPEDIA	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
43	Hispánica Micropedia e Índice	\N	Barsa International Publishers, inc.	34	\N	C036	H673  2000 TEMAPEDIA	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
44	Hispánica Micropedia e Índice	\N	Encyclopaedia Britannica Publishers, inc.	35	\N	C036	H673  TEMAPEDIA	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
45	Hispánica Micropedia e Índice	\N	Barsa International Publishers, inc.	36	\N	C036	H673 2000 DATAPEDIA	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
46	Enciclopedia de México	\N	José Rogelio Alvarez	37	\N	C036	M479 V.1	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
47	Enciclopedia de México	\N	José Rogelio Alvarez	38	\N	C036	M479 V.2	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
48	Enciclopedia de México	\N	José Rogelio Alvarez	39	\N	C036	M479 V.3	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
49	Enciclopedia de México	\N	José Rogelio Alvarez	40	\N	C036	M479 V.4	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
50	Enciclopedia de México	\N	José Rogelio Alvarez	41	\N	C036	M479 V.5	1	8	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
51	Enciclopedia de México	\N	José Rogelio Alvarez	42	\N	C036	M479 V.6	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
52	Enciclopedia de México	\N	José Rogelio Alvarez	43	\N	C036	M479 V.7	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
53	Enciclopedia de México	\N	José Rogelio Alvarez	44	\N	C036	M479 V.8	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
54	Enciclopedia de México	\N	José Rogelio Alvarez	45	\N	C036	M479 V.9	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
55	Enciclopedia de México	\N	José Rogelio Alvarez	46	\N	C036	M479 V.10	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
56	Enciclopedia de México	\N	José Rogelio Alvarez	47	\N	C036	M479 V.11	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
57	Enciclopedia de México	\N	José Rogelio Alvarez	48	\N	C036	M479 V.12	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
58	Enciclopedia de México	\N	José Rogelio Alvarez	49	\N	C036	M479 V.13	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
59	Enciclopedia de México	\N	José Rogelio Alvarez	50	\N	C036	M479 V.14	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
60	Milenios de México	\N	Humberto Musacchio	1375	\N	C036	M642 T.1	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
61	Milenios de México	\N	Humberto Musacchio	1376	\N	C036	M642 T.2	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
62	Milenios de México	\N	Humberto Musacchio	1377	\N	C036	M642 T.3	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
63	Enciclopedia Práctica del Estudiante	\N	Promexa	814	\N	C300	E56	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
64	Diccionario Económico, Contable, Comercial y Financiero	\N	Carlos Javier Sanz	2121	\N	C330.3	S238D Ej. 1	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
65	Diccionario Económico, Contable, Comercial y Financiero	\N	Carlos Javier Sanz	2122	\N	C330.3	S238D Ej. 2	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
66	Diccionario Económico, Contable, Comercial y Financiero	\N	Carlos Javier Sanz	2123	\N	C330.3	S238D Ej. 3	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
67	Enciclopedia de Energía, Tecnología del Carbón	\N	Douglas M. Considine	553	\N	C333.79	E56 V.1	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
68	Enciclopedia de Energía, Tecnología del Petróleo	\N	Douglas M. Considine	554	\N	C333.79	E56 V.2	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
69	Enciclopedia de Energía, Tecnología del Gas Natural	\N	Douglas M. Considine	555	\N	C333.79	E56 V.3	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
70	Enciclopedia de Energía, Tecnología de la Energía Nuclear	\N	Douglas M. Considine	556	\N	C333.79	E56 V.4	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
71	Enciclopedia de Energía Solar, Hidráulica, Geotérmica y Combustibles Químicos	\N	Douglas M. Considine	557	\N	C333.79	E56 V.5	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
72	Enciclopedia de Energía, Tendencias de las Tecnologías Energéticas	\N	Douglas M. Considine	558	\N	C333.79	E56 V.6	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
73	Enciclopedia de Energía, Diccionario de Energía.	\N	V. Daniel Hunt	559	\N	C333.79	E56 V.7	1	9	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
74	La Guía Completas sobre Instalaciones Eléctricas	Segunda Edición.	Limusa	4724	\N	C333.7932	B627g	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
75	Manual del Instalador Electricista	\N	Enríquez Harper	4730	\N	C333.7932	E379	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
76	Las 1000 empresas más importantes de México	\N	\N	1875	\N	C338.7	M479 V.1 2002	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
77	Las 1000 empresas más importantes de México	\N	\N	2928	\N	C338.7	M479 ej.1 v.1 2003	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
78	Mundo  Ejecutivo	\N	\N	740	\N	C338.7	M479 V.1	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
79	Mundo  Ejecutivo	\N	\N	739	\N	C338.7	M479 V.2	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
80	32 Oportunidades de Inversión	Tomo 2	\N	2299	\N	C338.7	M479 2003 EJ.1	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
81	32 Oportunidades de Inversión	\N	\N	1876	\N	C338.7	M479 2002 EJ.2	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
82	Las 1000 empresas más importantes de México	\N	\N	1873	\N	C338.7	M479 2000 V.1	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
83	Las 1000 empresas más importantes de México	\N	\N	1874	\N	C338.7	M479 2000 V.2	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
84	Ley General de Sociedades Mercantiles	\N	SISTA	3552	\N	C338.74	L681 2010 EJ.1	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
85	Prontuario de Introducción al Estudio del Derecho y Nociones de Derecho Civil	3a. Edición	Soto Álvarez.	842	\N	C340.56	S718p	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
86	Constitución Política de los Estados Unidos Mexicanos	Primera Edición	Ediciones Delma.	834	\N	C342.0272	C756 2001 EJ.1	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
87	Constitución Política de los Estados Unidos Mexicanos	Segunda Edición.	Ediciones Delma.	835	\N	C342.0272	C756 2001 EJ.2	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
88	Constitución Política de los Estados Unidos Mexicanos	Tercer Edición.	Ediciones Delma.	836	\N	C342.0272	C756 2001 EJ.3	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
89	Constitución Política de los Estados Unidos Mexicanos	\N	Ediciones Fiscales ISEF.	837	\N	C342.0272	C756	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
90	Constitución Política de los Estados Unidos Mexicanos	\N	Miguel Carbonell.	3563	\N	C342.0272	C756 2009	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
91	Temas Selectos de Derecho  Laboral	\N	Ana María Alvarado Larios.	860	\N	C344.01	A472t	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
92	Temas Selectos de Derecho  Laboral	\N	Ana María Alvarado Larios.	861	\N	C344.01	A472t EJ.2	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
93	Ley del Instituto del Fondo Nacional De la Vivienda para los Trabajadores	\N	Ediciones ALF.	867	\N	C344.063635	L681	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
94	Ley Federal del Trabajo	\N	Anaya Editores.	862	\N	C344.026	L681 EJ.1	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
95	Ley Federal del Trabajo	\N	Anaya Editores.	863	\N	C344.026	L681 EJ.3	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
96	Constitución Política de los Estados Unidos Mexicanos	\N	Editores HORCASITAS.	4885	\N	C342.0727	C756 EJ.2	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
97	Constitución Política de los Estados Unidos Mexicanos	\N	Editores HORCASITAS.	4886	\N	C342.0727	C756 EJ.1	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
98	Ley Federal del Trabajo	\N	Alberto Trueba Urbina. Jorge Trueba Barrera.	865	\N	C344	T8651	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
99	Ley '98 Federal del Derecho del Autor	\N	Ediciones Fiscales ISEF.	925	\N	C348	L681	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
100	Prontuario Fiscal Correlacionado 1999 Cosas Prácticas	\N	Gustavo Gasca Bretón.	746	\N	C348.02	G246p 1999	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
101	Prontuario Fiscal Correlacionado 2000 Estudiantil	\N	Gustavo Gasca Bretón.	820	\N	C348.02	P962 2000	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
102	Prontuario Fiscal Correlacionado 2001 Estudiantil	\N	Gustavo Gasca Bretón.	824	\N	C348.02	P962 2001	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
103	Prontuario Fiscal Correlacionado 2001 Estudiantil	\N	Gustavo Gasca Bretón.	823	\N	C348.02	P962 2001 EJ. 2	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
104	Fisco Agenda 2001	\N	Ediciones Fiscales ISEF.	822	\N	C348.02	F528	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
105	Fisco Agenda 2001	\N	Ediciones Fiscales ISEF.	825	\N	C348.02	F528 EJ.2	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
106	Código Fiscal de la Federación	\N	Editorial Porrúa	858	\N	C348.023	L681	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
107	Agenda Fiscal 2000	\N	Ediciones Fiscales ISEF.	859	\N	C348.023	A265	1	10	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
108	Código Civil	Trigesima Octava Edición	Ediciones Delma.	838	\N	C348.02372	C669	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
109	Código Fiscal de la Federación y su Reglamento	Primera Edición	Ediciones Delma.	852	\N	C348.02372	C669 2001 EJ.1	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
110	Código Fiscal de la Federación y su Reglamento	Primera Edición	Ediciones Delma.	853	\N	C348.02372	C669 2001 EJ.2	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
111	Código Fiscal de la Federación y su Reglamento	Primera Edición	Ediciones Delma.	854	\N	C348.02372	C669 2001 EJ.3	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
112	Código Civil Para el Estado de Coahuila de Zaragoza	\N	Lazcano Garza Editores.	840	\N	C348.0237214	C669	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
113	Código Civil Para el  Distrito Federal	\N	Editorial Porrúa	839	\N	C348.0237253	L681	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
114	Ley  del Impuesto Sobre la Renta y su Reglamento	\N	Ediciones Delma.	855	\N	C348.024	L681  EJ.1	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
115	Ley  del Impuesto Sobre la Renta y su Reglamento	\N	Ediciones Delma.	856	\N	C348.024	L681 EJ.2	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
116	Ley  del Impuesto Sobre la Renta y su Reglamento	\N	Ediciones Delma.	857	\N	C348.024	L681 EJ.3	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
117	Ley del Impuesto Sobre la Renta 2010	\N	Intituto Mexicano de Contadores Publicos.	3555	\N	C348.024	L681 2010 EJ.1	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
118	Manual de Fórmulas Financieras	\N	José de Jesús Gonzáles Serna.	4731	\N	C352.4	G643m	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
119	Manual del Derecho Ambiental Mexicano	\N	Raúl Brañes.	3858	\N	C352.3	B812 EJ.1	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
120	Manual del Derecho Ambiental Mexicano	\N	Raúl Brañes.	3859	\N	C352.3	B812 EJ.2	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
121	Normas de Construcción	\N	Coordinación Subsectorial de Normas.	904	\N	C354.64	D419 T.1	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
122	Normas de Construcción	\N	Coordinación Subsectorial de Normas.	905	\N	C354.64	D419 T.2	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
123	Normas de Construcción	\N	Coordinación Subsectorial de Normas.	906	\N	C354.64	D419 T.3	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
124	Normas de Construcción	\N	Coordinación Subsectorial de Normas.	907	\N	C354.64	D419 T.4	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
125	Normas de Construcción	\N	Coordinación Subsectorial de Normas.	908	\N	C354.64	D419 T.5	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
126	Normas de Construcción	\N	Coordinación Subsectorial de Normas.	909	\N	C354.64	D419 T.6	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
127	Normas de Construcción	\N	Coordinación Subsectorial de Normas.	910	\N	C354.64	D419 T.7	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
128	Normas de Construcción	\N	Coordinación Subsectorial de Normas.	911	\N	C354.64	D419 T.8	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
129	Ley del Seguro Social	\N	Editorial Berbera	849	\N	C368.3822	L681 2001	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
130	Ley del Seguro Social	\N	Editorial Berbera	850	\N	C368.3822	L681 2001 EJ.2	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
131	Ley del Seguro Social	\N	Editorial Berbera	851	\N	C368.3822	L681 2001 EJ.3	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
132	Ley del Seguro Social	\N	Editores Anaya	3510	\N	C368.3822	L681 2009 EJ. 1	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
133	Seguro Social  2010	\N	Ediciones Fiscales ISEF.	3479	\N	C368.3822	L681 2010 EJ.1	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
134	Ley del Seguro Social	\N	Interpac.	3499	\N	C368.3822	N964 2010	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
135	Programa Jóvenes destacados de Coahuila	\N	Nazario S. Ortiz Garza. Lic. Francisco Lopez Serrano.	736	\N	C370.08427214	L8642p	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
136	Palabras Frases y Hechos	\N	Carlos Flores Revuelta	2135	\N	C401.4	F634p EJ.1	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
137	Marco Juridico del Acuerdo Educativo Nacional	\N	SEP	5001	\N	C004.6730	S/C	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
138	Nuevos Escenarios Educativos	\N	Ruth Harf, Delia Azzerboni, Sandra Sánchez y Néstor Zorzoli	5002	\N	C004.6731	S/C	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
139	Diccionario de Sinónimos y Antónimos	\N	Larousse	5003	\N	C004.6732	S/C	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
140	Diccionario Enciclopédico	\N	\N	5004	\N	C004.6733	S/C	1	11	1	2026-12-09 12:02:11.681124	\N	\N	\N	\N	1
157	Estructura de datos con CyC++	\N	Yedidyah L.	1535	\N	005.73	L285E	2	1	1	2026-12-09 12:02:11.685692	\N	2026-12-09 18:33:43.641516	\N	\N	1
156	Estructura de Datos Algoritmicos	\N	Luis Joyanes Aguilar	1766	\N	005.73	J88E Ej.3	1	1	1	2026-12-09 12:02:11.685692	\N	2026-12-09 18:32:38.571037	\N	\N	1
147	La Inteligencia Emocional	\N	Vergara	3547	\N	153.9	G625I	2	5	1	2026-12-09 12:02:11.685692	\N	2026-12-09 19:13:59.745499	\N	\N	1
141	Lecciones de Electricidad	\N	J. Ney / G. Louis	1932	\N	333.7932	N568L	1	6	1	2026-12-09 12:02:11.685692	\N	\N	\N	\N	1
142	Programación TRANSACT	\N	Manuel Torres	4346	\N	005.133	T636s	1	1	1	2026-12-09 12:02:11.685692	\N	\N	\N	\N	1
143	Aprenda Programación Microsoft SQL	\N	Rebeca M. Riordan	5005	\N	005.74	R56	1	1	1	2026-12-09 12:02:11.685692	\N	\N	\N	\N	1
144	Tecnología de las Máquinas Herramientas	\N	Steve F. Krar / Arthur. Gill / Peter Smid	4343	\N	621.902	K898t 2009	1	6	1	2026-12-09 12:02:11.685692	\N	\N	\N	\N	1
146	Ruta Interior	\N	Hermann Hesse	1611	\N	830.39	H586r	1	5	1	2026-12-09 12:02:11.685692	\N	\N	\N	\N	1
149	Estructuras de datos Básicas	\N	Silvia Guardiati	4812	\N	005.73	G914e	1	1	1	2026-12-09 12:02:11.685692	\N	\N	\N	\N	1
150	Estructuras de datos	\N	Luis Joyanes Aguilar	1765	\N	005.73	J88E	1	1	1	2026-12-09 12:02:11.685692	\N	\N	\N	\N	1
151	Estructuras de datos a objetos algoritmos	\N	Silvia Guardiati	4686	\N	005.73	G914e	1	1	1	2026-12-09 12:02:11.685692	\N	\N	\N	\N	1
152	Estructuras de datos con CYC++	\N	Luis Joyanes Aguilar	263	\N	005.73	L585e	1	1	1	2026-12-09 12:02:11.685692	\N	\N	\N	\N	1
153	Estructura de datos	\N	Luis Joyanes Aguilar	1764	\N	005.73	J88E	1	1	1	2026-12-09 12:02:11.685692	\N	\N	\N	\N	1
155	Estructura de datos con CyC++	\N	Yedidyah L.	1536	\N	005.73	L265E	1	1	1	2026-12-09 12:02:11.685692	\N	\N	\N	\N	1
158	Programacion con C metodologia	\N	Luis Joyanes Aguilar	4536	\N	005.3	J88p	1	1	1	2026-12-09 12:02:11.685692	\N	\N	\N	\N	1
159	Estructura de datos algorítmicos	\N	Luis Joyanes Aguilar	1767	\N	005.73	J88E Ej.4	1	1	1	2026-12-09 12:02:11.685692	\N	\N	\N	\N	1
160	Estructura de datos con CyC++	\N	Yedidyah L.	1534	\N	005.73	L285E	1	1	1	2026-12-09 12:02:11.685692	\N	\N	\N	\N	1
161	Estructura de Datos con Pascal	\N	Aron M. Tenen baum	1269	\N	005.133	T292e	1	1	1	2026-12-09 12:02:11.685692	\N	\N	\N	\N	1
162	Libros Condensados	\N	\N	3002	\N	810.6	L6979	1	5	1	2026-12-09 12:02:11.685692	\N	\N	\N	\N	1
154	El Lenguaje de programación	Acervo institucional TecNM Monclova • Motivo de baja: Extraviado	Kernichan / Ritchie	3542	\N	005.13	K399L	4	1	1	2026-12-09 12:02:11.685692	\N	2026-12-10 00:33:44.175266	\N	\N	1
145	C++ Como Programar	Acervo institucional TecNM Monclova • Motivo de baja: Extraviado	Daitel	4075	\N	005.133	D324e Ej.1	4	1	1	2026-12-09 12:02:11.685692	\N	2026-12-10 00:33:54.214639	\N	\N	1
163	La Odisea	10ma edición editorial Porrua • ISBN: 978-60-70913-64-8	Homero	5006	9786070913648	883	H766	1	61	1	2026-12-09 23:51:51.623234	\N	\N	\N	\N	1
164	La biblia	nueva reina valera 1960 • ISBN: 978-08-29770-54-4	Reina valera	5007	9780829770544	B582	22056	1	34	1	2026-12-10 00:09:48.797653	\N	\N	\N	\N	1
148	Programacion en algoritmos	Acervo institucional TecNM Monclova • Motivo de baja: Extraviado	Luis Joyanes Aguilar	1799	\N	005.13	E96XJ	4	1	1	2026-12-09 12:02:11.685692	\N	2026-12-10 00:31:52.331859	\N	\N	1
\.


--
-- Data for Name: book_author; Type: TABLE DATA; Schema: public; Owner: tecnm_admin
--

COPY public.book_author (id, book_id, author_id, idusercreate, datecreate, iduserupdate, dateupdate, iduserdelete, datedelete, idstatus) FROM stdin;
1	98	1	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
2	92	2	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
3	91	2	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
4	95	3	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
5	94	3	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
6	161	4	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
7	45	5	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
8	43	5	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
9	41	5	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
10	40	5	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
11	37	5	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
12	36	5	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
13	35	5	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
14	34	5	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
15	33	5	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
16	32	5	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
17	31	5	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
18	30	5	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
19	29	5	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
20	28	5	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
21	27	5	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
22	26	5	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
23	25	5	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
24	24	5	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
25	6	6	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
26	136	7	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
27	66	8	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
28	65	8	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
29	64	8	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
30	128	9	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
31	127	9	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
32	126	9	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
33	125	9	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
34	124	9	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
35	123	9	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
36	122	9	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
37	121	9	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
38	1	10	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
39	145	11	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
40	3	12	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
41	72	13	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
42	71	13	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
43	70	13	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
44	69	13	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
45	68	13	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
46	67	13	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
47	93	14	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
48	116	15	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
49	115	15	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
50	114	15	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
51	111	15	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
52	110	15	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
53	109	15	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
54	108	15	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
55	88	15	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
56	87	15	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
57	86	15	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
58	133	16	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
59	107	16	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
60	105	16	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
61	104	16	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
62	99	16	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
63	89	16	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
64	132	17	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
65	97	18	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
66	96	18	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
67	131	19	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
68	130	19	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
69	129	19	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
70	113	20	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
71	106	20	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
72	9	21	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
73	44	22	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
74	42	22	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
75	39	22	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
76	38	22	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
77	23	22	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
78	22	22	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
79	21	22	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
80	20	22	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
81	19	22	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
82	18	22	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
83	17	22	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
84	16	22	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
85	15	22	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
86	14	22	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
87	13	22	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
88	12	22	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
89	11	22	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
90	10	22	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
91	75	23	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
92	103	24	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
93	102	24	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
94	101	24	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
95	100	24	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
96	5	25	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
97	4	25	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
98	146	26	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
99	62	27	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
100	61	27	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
101	60	27	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
102	134	28	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
103	117	29	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
104	141	30	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
105	118	31	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
106	59	32	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
107	58	32	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
108	57	32	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
109	56	32	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
110	55	32	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
111	54	32	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
112	53	32	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
113	52	32	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
114	51	32	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
115	50	32	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
116	49	32	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
117	48	32	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
118	47	32	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
119	46	32	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
120	154	33	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
121	139	34	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
122	112	35	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
123	74	36	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
124	159	37	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
125	158	37	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
126	156	37	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
127	153	37	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
128	152	37	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
129	150	37	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
130	148	37	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
131	142	38	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
132	90	39	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
133	135	40	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
134	8	41	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
135	7	41	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
136	63	42	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
137	120	43	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
138	119	43	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
139	143	44	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
140	138	45	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
141	137	46	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
142	151	47	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
143	149	47	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
144	84	48	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
145	85	49	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
146	144	50	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
147	73	51	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
148	147	52	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
149	160	53	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
150	157	53	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
151	155	53	1	2026-12-09 12:02:11.689002	\N	\N	\N	\N	1
\.


--
-- Data for Name: book_topic; Type: TABLE DATA; Schema: public; Owner: tecnm_admin
--

COPY public.book_topic (id, book_id, topic_id, idusercreate, datecreate, iduserupdate, dateupdate, iduserdelete, datedelete, idstatus) FROM stdin;
1	1	1	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
2	2	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
3	3	1	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
4	4	1	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
5	5	1	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
6	6	1	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
7	7	3	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
8	8	3	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
9	9	3	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
10	10	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
11	11	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
12	12	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
13	13	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
14	14	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
15	15	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
16	16	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
17	17	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
18	18	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
19	19	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
20	20	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
21	21	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
22	22	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
23	23	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
24	24	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
25	25	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
26	26	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
27	27	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
28	28	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
29	29	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
30	30	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
31	31	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
32	32	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
33	33	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
34	34	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
35	35	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
36	36	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
37	37	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
38	38	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
39	39	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
40	40	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
41	41	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
42	42	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
43	43	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
44	44	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
45	45	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
46	46	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
47	47	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
48	48	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
49	49	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
50	50	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
51	51	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
52	52	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
53	53	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
54	54	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
55	55	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
56	56	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
57	57	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
58	58	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
59	59	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
60	60	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
61	61	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
62	62	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
63	63	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
64	64	7	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
65	65	7	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
66	66	7	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
67	67	8	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
68	68	8	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
69	69	8	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
70	70	8	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
71	71	8	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
72	72	8	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
73	73	8	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
74	74	8	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
75	75	8	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
76	76	7	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
77	77	7	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
78	78	7	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
79	79	7	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
80	80	7	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
81	81	7	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
82	82	7	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
83	83	7	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
84	84	7	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
85	85	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
86	86	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
87	87	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
88	88	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
89	89	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
90	90	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
91	91	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
92	92	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
93	93	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
94	94	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
95	95	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
96	96	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
97	97	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
98	98	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
99	99	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
100	100	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
101	101	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
102	102	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
103	103	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
104	104	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
105	105	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
106	106	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
107	107	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
108	108	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
109	109	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
110	110	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
111	111	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
112	112	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
113	113	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
114	114	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
115	115	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
116	116	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
117	117	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
118	118	7	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
119	119	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
120	120	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
121	121	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
122	122	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
123	123	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
124	124	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
125	125	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
126	126	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
127	127	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
128	128	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
129	129	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
130	130	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
131	131	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
132	132	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
133	133	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
134	134	6	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
135	135	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
136	136	9	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
137	137	3	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
138	138	3	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
139	139	3	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
140	140	3	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
141	141	8	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
142	142	4	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
143	143	2	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
144	144	10	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
145	145	4	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
146	146	5	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
147	147	11	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
148	148	4	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
149	149	4	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
150	150	4	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
151	151	4	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
152	152	4	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
153	153	4	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
154	154	4	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
155	155	4	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
156	156	4	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
157	157	4	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
158	158	4	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
159	159	4	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
160	160	4	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
161	161	4	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
162	162	5	1	2026-12-09 12:02:11.693177	\N	\N	\N	\N	1
163	163	5	1	2026-12-09 23:51:51.683769	\N	\N	\N	\N	1
164	164	5	1	2026-12-10 00:09:48.91078	\N	\N	\N	\N	1
\.


--
-- Data for Name: bookstatus; Type: TABLE DATA; Schema: public; Owner: tecnm_admin
--

COPY public.bookstatus (id, name, idusercreate, datecreate, iduserupdate, dateupdate, iduserdelete, datedelete, idstatus) FROM stdin;
1	Disponible	1	2026-12-09 12:02:11.666453	\N	\N	\N	\N	1
2	Prestado	1	2026-12-09 12:02:11.666453	\N	\N	\N	\N	1
3	En reparación	1	2026-12-09 12:02:11.666453	\N	\N	\N	\N	1
4	En proceso de baja	1	2026-12-09 12:02:11.666453	\N	\N	\N	\N	1
5	En catálogo	1	2026-12-09 12:02:11.666453	\N	\N	\N	\N	1
\.


--
-- Data for Name: loan; Type: TABLE DATA; Schema: public; Owner: tecnm_admin
--

COPY public.loan (id, loan_folio, book_id, external_user_id, startdate, duedate, returndate, responsible, idusercreate, datecreate, iduserupdate, dateupdate, iduserdelete, datedelete, idstatus) FROM stdin;
1	PR-2026-0001	156	734822df-c0c4-4307-bb32-285da47db83d	2026-12-09	2026-12-14	2026-12-09	Lic. Martha Elena Vázquez Torres	1	2026-12-09 18:31:39.675058	\N	2026-12-09 18:32:38.571037	\N	\N	1
2	PR-2026-0002	157	734822df-c0c4-4307-bb32-285da47db83d	2026-12-09	2026-12-14	\N	Lic. Martha Elena Vázquez Torres	1	2026-12-09 18:33:43.641516	\N	\N	\N	\N	1
3	PR-2026-0003	147	e5473a07-fe11-4190-a329-cdb50d91db40	2026-12-09	2026-12-14	\N	Lic. Martha Elena Vázquez Torres	1	2026-12-09 19:13:59.745499	\N	\N	\N	\N	1
\.


--
-- Data for Name: major; Type: TABLE DATA; Schema: public; Owner: tecnm_admin
--

COPY public.major (id, name, idusercreate, datecreate, iduserupdate, dateupdate, iduserdelete, datedelete, idstatus) FROM stdin;
1	Ing. Informática	1	2026-12-09 12:02:11.70509	\N	\N	\N	\N	1
2	Ing. en Gestión Empresarial	1	2026-12-09 12:02:11.70509	\N	\N	\N	\N	1
3	Ing. Mecánica	1	2026-12-09 12:02:11.70509	\N	\N	\N	\N	1
4	Ing. Mecatrónica	1	2026-12-09 12:02:11.70509	\N	\N	\N	\N	1
5	Ing. en Energías Renovables	1	2026-12-09 12:02:11.70509	\N	\N	\N	\N	1
6	Ing. Industrial	1	2026-12-09 12:02:11.70509	\N	\N	\N	\N	1
7	Ing. Electrónica	1	2026-12-09 12:02:11.70509	\N	\N	\N	\N	1
\.


--
-- Data for Name: role; Type: TABLE DATA; Schema: public; Owner: tecnm_admin
--

COPY public.role (id, name, description, idusercreate, datecreate, iduserupdate, dateupdate, iduserdelete, datedelete, idstatus) FROM stdin;
1	Admin	Gestión total del sistema de biblioteca, catálogos, roles y reportes	1	2026-12-09 12:02:11.698276	\N	\N	\N	\N	1
2	Bibliotecario	Gestión operativa de acervo, préstamos, devoluciones y registro de visitas	1	2026-12-09 12:02:11.698276	\N	\N	\N	\N	1
3	Lector	Consulta de catálogo e historial propio de préstamos y visitas	1	2026-12-09 12:02:11.698276	\N	\N	\N	\N	1
\.


--
-- Data for Name: service; Type: TABLE DATA; Schema: public; Owner: tecnm_admin
--

COPY public.service (id, name, description, idusercreate, datecreate, iduserupdate, dateupdate, iduserdelete, datedelete, idstatus) FROM stdin;
1	Presencial	Consulta o estudio presencial en sala de biblioteca	1	2026-12-09 12:02:11.702794	\N	\N	\N	\N	1
2	Virtual	Uso de biblioteca digital o equipo de cómputo	1	2026-12-09 12:02:11.702794	\N	\N	\N	\N	1
3	Reunión	Uso de espacio para reunión o trabajo en equipo	1	2026-12-09 12:02:11.702794	\N	\N	\N	\N	1
4	Clase	Sesión o clase impartida en instalaciones de biblioteca	1	2026-12-09 12:02:11.702794	\N	\N	\N	\N	1
5	Mantenimiento	Soporte técnico o mantenimiento en instalaciones de biblioteca	1	2026-12-09 12:02:11.702794	\N	\N	\N	\N	1
6	Otra	Otro servicio o motivo de visita a biblioteca	1	2026-12-09 12:02:11.702794	\N	\N	\N	\N	1
\.


--
-- Data for Name: shelf; Type: TABLE DATA; Schema: public; Owner: tecnm_admin
--

COPY public.shelf (id, name, estante_number, column_number, level_number, idusercreate, datecreate, iduserupdate, dateupdate, iduserdelete, datedelete, idstatus) FROM stdin;
1	Estante 1.1.1	1	1	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
2	Estante 1.1.2	1	1	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
3	Estante 1.1.3	1	1	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
4	Estante 1.1.4	1	1	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
5	Estante 1.1.5	1	1	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
6	Estante 1.2.1	1	2	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
7	Estante 1.2.2	1	2	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
8	Estante 1.2.3	1	2	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
9	Estante 1.2.4	1	2	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
10	Estante 1.2.5	1	2	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
11	Estante 1.3.1	1	3	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
12	Estante 1.3.2	1	3	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
13	Estante 1.3.3	1	3	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
14	Estante 1.3.4	1	3	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
15	Estante 1.3.5	1	3	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
16	Estante 2.1.1	2	1	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
17	Estante 2.1.2	2	1	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
18	Estante 2.1.3	2	1	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
19	Estante 2.1.4	2	1	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
20	Estante 2.1.5	2	1	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
21	Estante 2.2.1	2	2	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
22	Estante 2.2.2	2	2	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
23	Estante 2.2.3	2	2	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
24	Estante 2.2.4	2	2	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
25	Estante 2.2.5	2	2	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
26	Estante 2.3.1	2	3	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
27	Estante 2.3.2	2	3	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
28	Estante 2.3.3	2	3	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
29	Estante 2.3.4	2	3	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
30	Estante 2.3.5	2	3	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
31	Estante 3.1.1	3	1	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
32	Estante 3.1.2	3	1	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
33	Estante 3.1.3	3	1	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
34	Estante 3.1.4	3	1	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
35	Estante 3.1.5	3	1	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
36	Estante 3.2.1	3	2	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
37	Estante 3.2.2	3	2	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
38	Estante 3.2.3	3	2	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
39	Estante 3.2.4	3	2	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
40	Estante 3.2.5	3	2	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
41	Estante 3.3.1	3	3	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
42	Estante 3.3.2	3	3	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
43	Estante 3.3.3	3	3	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
44	Estante 3.3.4	3	3	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
45	Estante 3.3.5	3	3	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
46	Estante 4.1.1	4	1	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
47	Estante 4.1.2	4	1	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
48	Estante 4.1.3	4	1	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
49	Estante 4.1.4	4	1	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
50	Estante 4.1.5	4	1	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
51	Estante 4.2.1	4	2	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
52	Estante 4.2.2	4	2	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
53	Estante 4.2.3	4	2	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
54	Estante 4.2.4	4	2	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
55	Estante 4.2.5	4	2	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
56	Estante 4.3.1	4	3	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
57	Estante 4.3.2	4	3	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
58	Estante 4.3.3	4	3	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
59	Estante 4.3.4	4	3	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
60	Estante 4.3.5	4	3	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
61	Estante 5.1.1	5	1	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
62	Estante 5.1.2	5	1	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
63	Estante 5.1.3	5	1	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
64	Estante 5.1.4	5	1	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
65	Estante 5.1.5	5	1	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
66	Estante 5.2.1	5	2	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
67	Estante 5.2.2	5	2	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
68	Estante 5.2.3	5	2	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
69	Estante 5.2.4	5	2	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
70	Estante 5.2.5	5	2	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
71	Estante 5.3.1	5	3	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
72	Estante 5.3.2	5	3	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
73	Estante 5.3.3	5	3	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
74	Estante 5.3.4	5	3	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
75	Estante 5.3.5	5	3	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
76	Estante 6.1.1	6	1	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
77	Estante 6.1.2	6	1	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
78	Estante 6.1.3	6	1	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
79	Estante 6.1.4	6	1	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
80	Estante 6.1.5	6	1	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
81	Estante 6.2.1	6	2	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
82	Estante 6.2.2	6	2	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
83	Estante 6.2.3	6	2	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
84	Estante 6.2.4	6	2	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
85	Estante 6.2.5	6	2	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
86	Estante 6.3.1	6	3	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
87	Estante 6.3.2	6	3	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
88	Estante 6.3.3	6	3	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
89	Estante 6.3.4	6	3	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
90	Estante 6.3.5	6	3	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
91	Estante 7.1.1	7	1	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
92	Estante 7.1.2	7	1	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
93	Estante 7.1.3	7	1	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
94	Estante 7.1.4	7	1	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
95	Estante 7.1.5	7	1	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
96	Estante 7.2.1	7	2	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
97	Estante 7.2.2	7	2	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
98	Estante 7.2.3	7	2	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
99	Estante 7.2.4	7	2	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
100	Estante 7.2.5	7	2	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
101	Estante 7.3.1	7	3	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
102	Estante 7.3.2	7	3	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
103	Estante 7.3.3	7	3	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
104	Estante 7.3.4	7	3	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
105	Estante 7.3.5	7	3	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
106	Estante 8.1.1	8	1	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
107	Estante 8.1.2	8	1	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
108	Estante 8.1.3	8	1	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
109	Estante 8.1.4	8	1	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
110	Estante 8.1.5	8	1	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
111	Estante 8.2.1	8	2	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
112	Estante 8.2.2	8	2	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
113	Estante 8.2.3	8	2	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
114	Estante 8.2.4	8	2	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
115	Estante 8.2.5	8	2	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
116	Estante 8.3.1	8	3	1	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
117	Estante 8.3.2	8	3	2	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
118	Estante 8.3.3	8	3	3	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
119	Estante 8.3.4	8	3	4	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
120	Estante 8.3.5	8	3	5	1	2026-12-09 12:02:11.670769	\N	\N	\N	\N	1
\.


--
-- Data for Name: topic; Type: TABLE DATA; Schema: public; Owner: tecnm_admin
--

COPY public.topic (id, name, idusercreate, datecreate, iduserupdate, dateupdate, iduserdelete, datedelete, idstatus) FROM stdin;
1	Ingeniería de Software	1	2026-12-09 12:02:11.676715	\N	\N	\N	\N	1
2	Bases de Datos	1	2026-12-09 12:02:11.676715	\N	\N	\N	\N	1
3	Redes de Computadoras	1	2026-12-09 12:02:11.676715	\N	\N	\N	\N	1
4	Algoritmos y Estructuras de Datos	1	2026-12-09 12:02:11.676715	\N	\N	\N	\N	1
5	Literatura	1	2026-12-09 12:02:11.676715	\N	\N	\N	\N	1
6	Derecho y Legislación	1	2026-12-09 12:02:11.676715	\N	\N	\N	\N	1
7	Economía y Finanzas	1	2026-12-09 12:02:11.676715	\N	\N	\N	\N	1
8	Energía y Electricidad	1	2026-12-09 12:02:11.676715	\N	\N	\N	\N	1
9	Enciclopedias y Diccionarios	1	2026-12-09 12:02:11.676715	\N	\N	\N	\N	1
10	Ingeniería Mecánica y Manufactura	1	2026-12-09 12:02:11.676715	\N	\N	\N	\N	1
11	Psicología y Desarrollo	1	2026-12-09 12:02:11.676715	\N	\N	\N	\N	1
\.


--
-- Data for Name: user_access; Type: TABLE DATA; Schema: public; Owner: tecnm_admin
--

COPY public.user_access (id, email, role_id, idusercreate, datecreate, iduserupdate, dateupdate, iduserdelete, datedelete, idstatus) FROM stdin;
1	i23050333@monclova.tecnm.mx	1	1	2026-12-09 12:02:11.70089	\N	\N	\N	\N	1
3	i21050357@monclova.tecnm.mx	2	1	2026-12-09 18:27:19.728773	\N	\N	\N	\N	1
2	i23050353@monclova.tecnm.mx	2	1	2026-12-09 12:02:11.70089	\N	2026-12-09 19:04:25.542686	\N	\N	1
4	e25050036@monclova.tecnm.mx	2	1	2026-12-09 23:48:04.291084	\N	\N	\N	\N	1
\.


--
-- Data for Name: visit; Type: TABLE DATA; Schema: public; Owner: tecnm_admin
--

COPY public.visit (id, visitor_name, visitor_type, gender, major_id, librarian_external_id, service_id, entrydate, shift, notes, idusercreate, datecreate, iduserupdate, dateupdate, iduserdelete, datedelete, idstatus) FROM stdin;
1	Odeth Ayellén Peña Gómez	Alumno	Femenino	1	a7248a37-d0ab-457f-836b-e1dd039a3996	2	2026-12-09 13:33:25.257485	Matutino	Préstamo	1	2026-12-09 19:33:25.257506	\N	\N	\N	\N	1
\.


--
-- Name: auditlog_id_seq; Type: SEQUENCE SET; Schema: public; Owner: tecnm_admin
--

SELECT pg_catalog.setval('public.auditlog_id_seq', 48, true);


--
-- Name: author_id_seq; Type: SEQUENCE SET; Schema: public; Owner: tecnm_admin
--

SELECT pg_catalog.setval('public.author_id_seq', 53, true);


--
-- Name: book_author_id_seq; Type: SEQUENCE SET; Schema: public; Owner: tecnm_admin
--

SELECT pg_catalog.setval('public.book_author_id_seq', 151, true);


--
-- Name: book_id_seq; Type: SEQUENCE SET; Schema: public; Owner: tecnm_admin
--

SELECT pg_catalog.setval('public.book_id_seq', 164, true);


--
-- Name: book_topic_id_seq; Type: SEQUENCE SET; Schema: public; Owner: tecnm_admin
--

SELECT pg_catalog.setval('public.book_topic_id_seq', 164, true);


--
-- Name: bookstatus_id_seq; Type: SEQUENCE SET; Schema: public; Owner: tecnm_admin
--

SELECT pg_catalog.setval('public.bookstatus_id_seq', 5, true);


--
-- Name: loan_id_seq; Type: SEQUENCE SET; Schema: public; Owner: tecnm_admin
--

SELECT pg_catalog.setval('public.loan_id_seq', 3, true);


--
-- Name: major_id_seq; Type: SEQUENCE SET; Schema: public; Owner: tecnm_admin
--

SELECT pg_catalog.setval('public.major_id_seq', 7, true);


--
-- Name: role_id_seq; Type: SEQUENCE SET; Schema: public; Owner: tecnm_admin
--

SELECT pg_catalog.setval('public.role_id_seq', 3, true);


--
-- Name: service_id_seq; Type: SEQUENCE SET; Schema: public; Owner: tecnm_admin
--

SELECT pg_catalog.setval('public.service_id_seq', 6, true);


--
-- Name: shelf_id_seq; Type: SEQUENCE SET; Schema: public; Owner: tecnm_admin
--

SELECT pg_catalog.setval('public.shelf_id_seq', 120, true);


--
-- Name: topic_id_seq; Type: SEQUENCE SET; Schema: public; Owner: tecnm_admin
--

SELECT pg_catalog.setval('public.topic_id_seq', 12, true);


--
-- Name: user_access_id_seq; Type: SEQUENCE SET; Schema: public; Owner: tecnm_admin
--

SELECT pg_catalog.setval('public.user_access_id_seq', 4, true);


--
-- Name: visit_id_seq; Type: SEQUENCE SET; Schema: public; Owner: tecnm_admin
--

SELECT pg_catalog.setval('public.visit_id_seq', 1, true);


--
-- Name: auditlog auditlog_pkey; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.auditlog
    ADD CONSTRAINT auditlog_pkey PRIMARY KEY (id, operation_date);


--
-- Name: auditlog_2026_h1 auditlog_2026_h1_pkey; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.auditlog_2026_h1
    ADD CONSTRAINT auditlog_2026_h1_pkey PRIMARY KEY (id, operation_date);


--
-- Name: auditlog_2026_h2 auditlog_2026_h2_pkey; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.auditlog_2026_h2
    ADD CONSTRAINT auditlog_2026_h2_pkey PRIMARY KEY (id, operation_date);


--
-- Name: auditlog_default auditlog_default_pkey; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.auditlog_default
    ADD CONSTRAINT auditlog_default_pkey PRIMARY KEY (id, operation_date);


--
-- Name: author author_pkey; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.author
    ADD CONSTRAINT author_pkey PRIMARY KEY (id);


--
-- Name: book_author book_author_pkey; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.book_author
    ADD CONSTRAINT book_author_pkey PRIMARY KEY (id);


--
-- Name: book book_folio_key; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.book
    ADD CONSTRAINT book_folio_key UNIQUE (folio);


--
-- Name: book book_pkey; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.book
    ADD CONSTRAINT book_pkey PRIMARY KEY (id);


--
-- Name: book_topic book_topic_pkey; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.book_topic
    ADD CONSTRAINT book_topic_pkey PRIMARY KEY (id);


--
-- Name: bookstatus bookstatus_pkey; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.bookstatus
    ADD CONSTRAINT bookstatus_pkey PRIMARY KEY (id);


--
-- Name: loan loan_loan_folio_key; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.loan
    ADD CONSTRAINT loan_loan_folio_key UNIQUE (loan_folio);


--
-- Name: loan loan_pkey; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.loan
    ADD CONSTRAINT loan_pkey PRIMARY KEY (id);


--
-- Name: major major_name_key; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.major
    ADD CONSTRAINT major_name_key UNIQUE (name);


--
-- Name: major major_pkey; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.major
    ADD CONSTRAINT major_pkey PRIMARY KEY (id);


--
-- Name: role role_name_key; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.role
    ADD CONSTRAINT role_name_key UNIQUE (name);


--
-- Name: role role_pkey; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.role
    ADD CONSTRAINT role_pkey PRIMARY KEY (id);


--
-- Name: service service_name_key; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.service
    ADD CONSTRAINT service_name_key UNIQUE (name);


--
-- Name: service service_pkey; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.service
    ADD CONSTRAINT service_pkey PRIMARY KEY (id);


--
-- Name: shelf shelf_pkey; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.shelf
    ADD CONSTRAINT shelf_pkey PRIMARY KEY (id);


--
-- Name: topic topic_pkey; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.topic
    ADD CONSTRAINT topic_pkey PRIMARY KEY (id);


--
-- Name: book_author uq_book_author; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.book_author
    ADD CONSTRAINT uq_book_author UNIQUE (book_id, author_id);


--
-- Name: book_topic uq_book_topic; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.book_topic
    ADD CONSTRAINT uq_book_topic UNIQUE (book_id, topic_id);


--
-- Name: shelf uq_shelf_location; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.shelf
    ADD CONSTRAINT uq_shelf_location UNIQUE (estante_number, column_number, level_number);


--
-- Name: user_access user_access_email_key; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.user_access
    ADD CONSTRAINT user_access_email_key UNIQUE (email);


--
-- Name: user_access user_access_pkey; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.user_access
    ADD CONSTRAINT user_access_pkey PRIMARY KEY (id);


--
-- Name: visit visit_pkey; Type: CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.visit
    ADD CONSTRAINT visit_pkey PRIMARY KEY (id);


--
-- Name: idx_auditlog_table_date; Type: INDEX; Schema: public; Owner: tecnm_admin
--

CREATE INDEX idx_auditlog_table_date ON ONLY public.auditlog USING btree (table_name, operation_date DESC);


--
-- Name: auditlog_2026_h1_table_name_operation_date_idx; Type: INDEX; Schema: public; Owner: tecnm_admin
--

CREATE INDEX auditlog_2026_h1_table_name_operation_date_idx ON public.auditlog_2026_h1 USING btree (table_name, operation_date DESC);


--
-- Name: auditlog_2026_h2_table_name_operation_date_idx; Type: INDEX; Schema: public; Owner: tecnm_admin
--

CREATE INDEX auditlog_2026_h2_table_name_operation_date_idx ON public.auditlog_2026_h2 USING btree (table_name, operation_date DESC);


--
-- Name: auditlog_default_table_name_operation_date_idx; Type: INDEX; Schema: public; Owner: tecnm_admin
--

CREATE INDEX auditlog_default_table_name_operation_date_idx ON public.auditlog_default USING btree (table_name, operation_date DESC);


--
-- Name: idx_visit_service_entry; Type: INDEX; Schema: public; Owner: tecnm_admin
--

CREATE INDEX idx_visit_service_entry ON public.visit USING btree (service_id, entrydate);


--
-- Name: idx_visit_type_entry; Type: INDEX; Schema: public; Owner: tecnm_admin
--

CREATE INDEX idx_visit_type_entry ON public.visit USING btree (visitor_type, entrydate);


--
-- Name: auditlog_2026_h1_pkey; Type: INDEX ATTACH; Schema: public; Owner: tecnm_admin
--

ALTER INDEX public.auditlog_pkey ATTACH PARTITION public.auditlog_2026_h1_pkey;


--
-- Name: auditlog_2026_h1_table_name_operation_date_idx; Type: INDEX ATTACH; Schema: public; Owner: tecnm_admin
--

ALTER INDEX public.idx_auditlog_table_date ATTACH PARTITION public.auditlog_2026_h1_table_name_operation_date_idx;


--
-- Name: auditlog_2026_h2_pkey; Type: INDEX ATTACH; Schema: public; Owner: tecnm_admin
--

ALTER INDEX public.auditlog_pkey ATTACH PARTITION public.auditlog_2026_h2_pkey;


--
-- Name: auditlog_2026_h2_table_name_operation_date_idx; Type: INDEX ATTACH; Schema: public; Owner: tecnm_admin
--

ALTER INDEX public.idx_auditlog_table_date ATTACH PARTITION public.auditlog_2026_h2_table_name_operation_date_idx;


--
-- Name: auditlog_default_pkey; Type: INDEX ATTACH; Schema: public; Owner: tecnm_admin
--

ALTER INDEX public.auditlog_pkey ATTACH PARTITION public.auditlog_default_pkey;


--
-- Name: auditlog_default_table_name_operation_date_idx; Type: INDEX ATTACH; Schema: public; Owner: tecnm_admin
--

ALTER INDEX public.idx_auditlog_table_date ATTACH PARTITION public.auditlog_default_table_name_operation_date_idx;


--
-- Name: author trg_audit_author; Type: TRIGGER; Schema: public; Owner: tecnm_admin
--

CREATE TRIGGER trg_audit_author AFTER INSERT OR DELETE OR UPDATE ON public.author FOR EACH ROW EXECUTE FUNCTION public.fn_register_audit_log();


--
-- Name: book trg_audit_book; Type: TRIGGER; Schema: public; Owner: tecnm_admin
--

CREATE TRIGGER trg_audit_book AFTER INSERT OR DELETE OR UPDATE ON public.book FOR EACH ROW EXECUTE FUNCTION public.fn_register_audit_log();


--
-- Name: book_author trg_audit_book_author; Type: TRIGGER; Schema: public; Owner: tecnm_admin
--

CREATE TRIGGER trg_audit_book_author AFTER INSERT OR DELETE OR UPDATE ON public.book_author FOR EACH ROW EXECUTE FUNCTION public.fn_register_audit_log();


--
-- Name: book_topic trg_audit_book_topic; Type: TRIGGER; Schema: public; Owner: tecnm_admin
--

CREATE TRIGGER trg_audit_book_topic AFTER INSERT OR DELETE OR UPDATE ON public.book_topic FOR EACH ROW EXECUTE FUNCTION public.fn_register_audit_log();


--
-- Name: bookstatus trg_audit_bookstatus; Type: TRIGGER; Schema: public; Owner: tecnm_admin
--

CREATE TRIGGER trg_audit_bookstatus AFTER INSERT OR DELETE OR UPDATE ON public.bookstatus FOR EACH ROW EXECUTE FUNCTION public.fn_register_audit_log();


--
-- Name: loan trg_audit_loan; Type: TRIGGER; Schema: public; Owner: tecnm_admin
--

CREATE TRIGGER trg_audit_loan AFTER INSERT OR DELETE OR UPDATE ON public.loan FOR EACH ROW EXECUTE FUNCTION public.fn_register_audit_log();


--
-- Name: major trg_audit_major; Type: TRIGGER; Schema: public; Owner: tecnm_admin
--

CREATE TRIGGER trg_audit_major AFTER INSERT OR DELETE OR UPDATE ON public.major FOR EACH ROW EXECUTE FUNCTION public.fn_register_audit_log();


--
-- Name: role trg_audit_role; Type: TRIGGER; Schema: public; Owner: tecnm_admin
--

CREATE TRIGGER trg_audit_role AFTER INSERT OR DELETE OR UPDATE ON public.role FOR EACH ROW EXECUTE FUNCTION public.fn_register_audit_log();


--
-- Name: service trg_audit_service; Type: TRIGGER; Schema: public; Owner: tecnm_admin
--

CREATE TRIGGER trg_audit_service AFTER INSERT OR DELETE OR UPDATE ON public.service FOR EACH ROW EXECUTE FUNCTION public.fn_register_audit_log();


--
-- Name: shelf trg_audit_shelf; Type: TRIGGER; Schema: public; Owner: tecnm_admin
--

CREATE TRIGGER trg_audit_shelf AFTER INSERT OR DELETE OR UPDATE ON public.shelf FOR EACH ROW EXECUTE FUNCTION public.fn_register_audit_log();


--
-- Name: topic trg_audit_topic; Type: TRIGGER; Schema: public; Owner: tecnm_admin
--

CREATE TRIGGER trg_audit_topic AFTER INSERT OR DELETE OR UPDATE ON public.topic FOR EACH ROW EXECUTE FUNCTION public.fn_register_audit_log();


--
-- Name: user_access trg_audit_user_access; Type: TRIGGER; Schema: public; Owner: tecnm_admin
--

CREATE TRIGGER trg_audit_user_access AFTER INSERT OR DELETE OR UPDATE ON public.user_access FOR EACH ROW EXECUTE FUNCTION public.fn_register_audit_log();


--
-- Name: visit trg_audit_visit; Type: TRIGGER; Schema: public; Owner: tecnm_admin
--

CREATE TRIGGER trg_audit_visit AFTER INSERT OR DELETE OR UPDATE ON public.visit FOR EACH ROW EXECUTE FUNCTION public.fn_register_audit_log();


--
-- Name: book_author fk_ba_author; Type: FK CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.book_author
    ADD CONSTRAINT fk_ba_author FOREIGN KEY (author_id) REFERENCES public.author(id) ON DELETE CASCADE;


--
-- Name: book_author fk_ba_book; Type: FK CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.book_author
    ADD CONSTRAINT fk_ba_book FOREIGN KEY (book_id) REFERENCES public.book(id) ON DELETE CASCADE;


--
-- Name: book fk_book_shelf; Type: FK CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.book
    ADD CONSTRAINT fk_book_shelf FOREIGN KEY (shelf_id) REFERENCES public.shelf(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: book fk_book_status; Type: FK CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.book
    ADD CONSTRAINT fk_book_status FOREIGN KEY (status_id) REFERENCES public.bookstatus(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: book_topic fk_bt_book; Type: FK CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.book_topic
    ADD CONSTRAINT fk_bt_book FOREIGN KEY (book_id) REFERENCES public.book(id) ON DELETE CASCADE;


--
-- Name: book_topic fk_bt_topic; Type: FK CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.book_topic
    ADD CONSTRAINT fk_bt_topic FOREIGN KEY (topic_id) REFERENCES public.topic(id) ON DELETE CASCADE;


--
-- Name: loan fk_loan_book; Type: FK CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.loan
    ADD CONSTRAINT fk_loan_book FOREIGN KEY (book_id) REFERENCES public.book(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: user_access fk_user_access_role; Type: FK CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.user_access
    ADD CONSTRAINT fk_user_access_role FOREIGN KEY (role_id) REFERENCES public.role(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: visit fk_visit_major; Type: FK CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.visit
    ADD CONSTRAINT fk_visit_major FOREIGN KEY (major_id) REFERENCES public.major(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: visit fk_visit_service; Type: FK CONSTRAINT; Schema: public; Owner: tecnm_admin
--

ALTER TABLE ONLY public.visit
    ADD CONSTRAINT fk_visit_service FOREIGN KEY (service_id) REFERENCES public.service(id) ON UPDATE CASCADE ON DELETE RESTRICT;


--
-- Name: SCHEMA public; Type: ACL; Schema: -; Owner: tecnm_admin
--

REVOKE USAGE ON SCHEMA public FROM PUBLIC;


--
-- PostgreSQL database dump complete
--

