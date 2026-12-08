--
-- PostgreSQL database dump
--

\restrict At6fgx7O3PlgmNiog1CjKtlloCvhreSCyfzLVuHzNwkYZdcGS6PpSwi2pvGcBtp

-- Dumped from database version 16.15 (Ubuntu 16.15-0ubuntu0.24.04.1)
-- Dumped by pg_dump version 16.15 (Ubuntu 16.15-0ubuntu0.24.04.1)

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: atualizar_pontuacao_final_vistoria(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.atualizar_pontuacao_final_vistoria() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE v_id INTEGER;
BEGIN
    v_id := COALESCE(NEW.id_vistoria, OLD.id_vistoria);
    UPDATE public.vistoria v
    SET pontuacao_final = (
        SELECT CASE WHEN SUM(c.peso) FILTER (WHERE a.resultado IN ('Conforme','Não Conforme')) IS NULL OR
                         SUM(c.peso) FILTER (WHERE a.resultado IN ('Conforme','Não Conforme'))=0
                    THEN NULL
                    ELSE ROUND(100.0 * SUM(c.peso) FILTER (WHERE a.resultado='Conforme') /
                         SUM(c.peso) FILTER (WHERE a.resultado IN ('Conforme','Não Conforme')), 2)
               END
        FROM public.avalia a JOIN public.criterio c ON c.id_criterio=a.id_criterio
        WHERE a.id_vistoria=v_id
    )
    WHERE v.id_vistoria=v_id;
    RETURN NULL;
END;
$$;


ALTER FUNCTION public.atualizar_pontuacao_final_vistoria() OWNER TO postgres;

--
-- Name: calcular_pontuacao_avaliacao(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.calcular_pontuacao_avaliacao() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE p NUMERIC(8,2);
BEGIN
    IF NEW.resultado IS NULL THEN
        NEW.pontuacao := NULL;
    ELSIF NEW.resultado='Não Aplicável' THEN
        NEW.pontuacao := NULL;
    ELSE
        SELECT peso INTO p FROM public.criterio WHERE id_criterio=NEW.id_criterio;
        IF NEW.resultado='Conforme' THEN NEW.pontuacao := p;
        ELSIF NEW.resultado='Não Conforme' THEN NEW.pontuacao := 0;
        END IF;
    END IF;
    NEW.data_hora_avaliacao := COALESCE(NEW.data_hora_avaliacao, CURRENT_TIMESTAMP);
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.calcular_pontuacao_avaliacao() OWNER TO postgres;

--
-- Name: exigir_base_normativa_criterio(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.exigir_base_normativa_criterio() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.base_normativa IS NULL OR btrim(NEW.base_normativa) = '' THEN
        RAISE EXCEPTION 'Informe a base normativa do criterio.';
    END IF;
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.exigir_base_normativa_criterio() OWNER TO postgres;

--
-- Name: impedir_remocao_ultima_denuncia(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.impedir_remocao_ultima_denuncia() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM vistoria
        WHERE id_vistoria = OLD.id_vistoria
          AND tipo = 'Por Denúncia'
    )
    AND (
        SELECT COUNT(*)
        FROM vistoria_denuncia
        WHERE id_vistoria = OLD.id_vistoria
    ) <= 1 THEN

        RAISE EXCEPTION
            'Não é possível remover a última denúncia de uma vistoria do tipo Por Denúncia.';
    END IF;

    RETURN OLD;
END;
$$;


ALTER FUNCTION public.impedir_remocao_ultima_denuncia() OWNER TO postgres;

--
-- Name: proteger_criterio_utilizado(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.proteger_criterio_utilizado() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM public.avalia a WHERE a.id_criterio = OLD.id_criterio) THEN
        RAISE EXCEPTION 'O criterio % ja foi utilizado em avaliacao. Inative-o em vez de exclui-lo.', OLD.id_criterio;
    END IF;
    RETURN OLD;
END;
$$;


ALTER FUNCTION public.proteger_criterio_utilizado() OWNER TO postgres;

--
-- Name: validar_categoria_avaliacao(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.validar_categoria_avaliacao() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE categoria_unidade INTEGER; categoria_criterio INTEGER;
BEGIN
    SELECT o.id_categoria INTO categoria_unidade
    FROM public.vistoria v
    JOIN public.unidade_de_prestacao_de_servico u ON u.id_unidade=v.id_unidade
    JOIN public.orgao_responsavel o ON o.id_orgao=u.id_orgao
    WHERE v.id_vistoria=NEW.id_vistoria;
    SELECT id_categoria INTO categoria_criterio
    FROM public.criterio WHERE id_criterio=NEW.id_criterio;
    IF categoria_unidade IS NOT NULL AND categoria_criterio IS DISTINCT FROM categoria_unidade THEN
        RAISE EXCEPTION 'O criterio selecionado nao pertence a categoria de servico da unidade vistoriada.';
    END IF;
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.validar_categoria_avaliacao() OWNER TO postgres;

--
-- Name: validar_fechamento_vistoria(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.validar_fechamento_vistoria() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.status='Realizada' AND OLD.status IS DISTINCT FROM NEW.status THEN
        IF NOT EXISTS (SELECT 1 FROM public.avalia WHERE id_vistoria=NEW.id_vistoria) THEN
            RAISE EXCEPTION 'Nao e possivel concluir vistoria sem criterios avaliados.';
        END IF;
        IF EXISTS (SELECT 1 FROM public.avalia WHERE id_vistoria=NEW.id_vistoria AND resultado IS NULL) THEN
            RAISE EXCEPTION 'Preencha o resultado de todos os criterios antes de concluir a vistoria.';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.validar_fechamento_vistoria() OWNER TO postgres;

--
-- Name: validar_nao_conformidade(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.validar_nao_conformidade() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.id_vistoria IS NULL OR NEW.id_criterio IS NULL THEN
        RAISE EXCEPTION 'Toda nova nao conformidade deve apontar para a vistoria e o criterio que falhou.';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.avalia a WHERE a.id_vistoria=NEW.id_vistoria AND a.id_criterio=NEW.id_criterio AND a.resultado='Não Conforme') THEN
        RAISE EXCEPTION 'A nao conformidade deve estar vinculada a uma avaliacao marcada como Nao Conforme.';
    END IF;
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.validar_nao_conformidade() OWNER TO postgres;

--
-- Name: validar_notificacao_com_nao_conformidade(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.validar_notificacao_com_nao_conformidade() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE n_id INTEGER;
BEGIN
    n_id := COALESCE(NEW.id_notificacao, OLD.id_notificacao);
    IF EXISTS (SELECT 1 FROM public.notificacao WHERE id_notificacao=n_id)
       AND NOT EXISTS (SELECT 1 FROM public.contempla WHERE id_notificacao=n_id) THEN
        RAISE EXCEPTION 'A notificacao % precisa contemplar ao menos uma nao conformidade.', n_id;
    END IF;
    RETURN NULL;
END;
$$;


ALTER FUNCTION public.validar_notificacao_com_nao_conformidade() OWNER TO postgres;

--
-- Name: validar_orgao_notificacao_conformidade(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.validar_orgao_notificacao_conformidade() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM public.notificacao n
        JOIN public.nao_conformidade nc ON nc.id_conformidade=NEW.id_conformidade
        JOIN public.vistoria v ON v.id_vistoria=nc.id_vistoria
        JOIN public.unidade_de_prestacao_de_servico u ON u.id_unidade=v.id_unidade
        WHERE n.id_notificacao=NEW.id_notificacao
          AND (n.id_orgao IS NULL OR u.id_orgao IS NULL OR n.id_orgao=u.id_orgao)
    ) THEN
        -- Dados historicos sem vinculo completo nao sao regravados; novas associacoes
        -- exigem que, quando ambos os orgaos estejam definidos, sejam iguais.
        IF EXISTS (SELECT 1 FROM public.notificacao WHERE id_notificacao=NEW.id_notificacao AND id_orgao IS NOT NULL)
           AND EXISTS (SELECT 1 FROM public.nao_conformidade WHERE id_conformidade=NEW.id_conformidade AND id_vistoria IS NOT NULL) THEN
            RAISE EXCEPTION 'O orgao da notificacao deve ser o orgao responsavel pela unidade vistoriada.';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.validar_orgao_notificacao_conformidade() OWNER TO postgres;

--
-- Name: validar_vistoria_agendada(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.validar_vistoria_agendada() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    orgao_fiscal INTEGER;
    orgao_unidade INTEGER;
    nova_agenda BOOLEAN := FALSE;
BEGIN
    IF NEW.status = 'Agendada' THEN

        -- Identifica se é um novo agendamento
        IF TG_OP = 'INSERT' THEN
            nova_agenda := TRUE;
        ELSE
            nova_agenda := (
                OLD.status IS DISTINCT FROM NEW.status
                OR OLD.data_e_hora_agendada IS DISTINCT FROM NEW.data_e_hora_agendada
            );
        END IF;

        -- Só exige data futura quando cria ou altera o agendamento
        IF nova_agenda
           AND NEW.data_e_hora_agendada <= CURRENT_TIMESTAMP THEN
            RAISE EXCEPTION
                'Nao e permitido agendar vistoria em data/horario passado.';
        END IF;

        -- Toda vistoria agendada precisa de unidade
        IF NEW.id_unidade IS NULL THEN
            RAISE EXCEPTION
                'Toda nova vistoria agendada deve possuir unidade.';
        END IF;

        -- Fiscal precisa estar ativo
        IF NOT EXISTS (
            SELECT 1
            FROM public.fiscal f
            WHERE f.id_usuario = NEW.id_fiscal
              AND f.situacao = 'Ativo'
        ) THEN
            RAISE EXCEPTION
                'A vistoria deve ser atribuida a um fiscal ativo.';
        END IF;

        -- Verifica o órgão responsável pela unidade
        SELECT u.id_orgao
        INTO orgao_unidade
        FROM public.unidade_de_prestacao_de_servico u
        WHERE u.id_unidade = NEW.id_unidade;

        IF orgao_unidade IS NOT NULL THEN

            SELECT o.id_orgao
            INTO orgao_fiscal
            FROM public.orgao_responsavel o
            WHERE o.id_fiscal = NEW.id_fiscal
              AND o.id_orgao = orgao_unidade;

            IF orgao_fiscal IS NULL THEN
                RAISE EXCEPTION
                    'O fiscal informado nao esta vinculado ao orgao responsavel pela unidade.';
            END IF;

        END IF;

    END IF;

    RETURN NEW;
END;
$$;


ALTER FUNCTION public.validar_vistoria_agendada() OWNER TO postgres;

--
-- Name: validar_vistoria_com_denuncia(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.validar_vistoria_com_denuncia() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE v_id INTEGER; v_tipo TEXT;
BEGIN
    IF TG_TABLE_NAME='vistoria' THEN
        v_id := COALESCE(NEW.id_vistoria, OLD.id_vistoria);
    ELSE
        v_id := COALESCE(NEW.id_vistoria, OLD.id_vistoria);
    END IF;
    SELECT tipo INTO v_tipo FROM public.vistoria WHERE id_vistoria=v_id;
    IF v_tipo='Por Denúncia' AND NOT EXISTS (SELECT 1 FROM public.vistoria_denuncia WHERE id_vistoria=v_id) THEN
        RAISE EXCEPTION 'Vistoria % do tipo Por Denuncia precisa ter ao menos uma denuncia vinculada.', v_id;
    END IF;
    RETURN NULL;
END;
$$;


ALTER FUNCTION public.validar_vistoria_com_denuncia() OWNER TO postgres;

--
-- Name: verificar_data_vistoria(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.verificar_data_vistoria() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.status = 'Agendada'
       AND NEW.data_e_hora_agendada < CURRENT_TIMESTAMP THEN

        RAISE EXCEPTION
            'Não é permitido agendar vistoria em uma data ou horário passado.';
    END IF;

    RETURN NEW;
END;
$$;


ALTER FUNCTION public.verificar_data_vistoria() OWNER TO postgres;

--
-- Name: verificar_fiscal_ativo(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.verificar_fiscal_ativo() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM fiscal
        WHERE id_usuario = NEW.id_fiscal
          AND situacao = 'Ativo'
    ) THEN
        RAISE EXCEPTION
            'Não é permitido agendar vistoria com fiscal inativo ou inexistente.';
    END IF;

    RETURN NEW;
END;
$$;


ALTER FUNCTION public.verificar_fiscal_ativo() OWNER TO postgres;

--
-- Name: verificar_unidade_vistoria(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.verificar_unidade_vistoria() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.id_unidade IS NULL THEN
        RAISE EXCEPTION
            'Toda nova vistoria deve estar vinculada a uma unidade.';
    END IF;

    RETURN NEW;
END;
$$;


ALTER FUNCTION public.verificar_unidade_vistoria() OWNER TO postgres;

--
-- Name: verificar_vistoria_avaliacao(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.verificar_vistoria_avaliacao() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM vistoria
        WHERE id_vistoria = NEW.id_vistoria
          AND status = 'Agendada'
    ) THEN
        RAISE EXCEPTION
            'Só é permitido registrar avaliações em vistorias agendadas.';
    END IF;

    RETURN NEW;
END;
$$;


ALTER FUNCTION public.verificar_vistoria_avaliacao() OWNER TO postgres;

--
-- Name: verificar_vistoria_por_denuncia(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.verificar_vistoria_por_denuncia() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.tipo = 'Por Denúncia'
       AND NOT EXISTS (
           SELECT 1
           FROM vistoria_denuncia
           WHERE id_vistoria = NEW.id_vistoria
       ) THEN

        RAISE EXCEPTION
            'Vistorias do tipo Por Denúncia precisam ter uma denúncia vinculada.';
    END IF;

    RETURN NEW;
END;
$$;


ALTER FUNCTION public.verificar_vistoria_por_denuncia() OWNER TO postgres;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: acao_corretiva; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.acao_corretiva (
    id_acao integer NOT NULL,
    descricao text NOT NULL,
    responsavel character varying(150) NOT NULL,
    data_inicio date NOT NULL,
    data_conclusao date NOT NULL,
    situacao character varying(30) NOT NULL,
    CONSTRAINT acao_corretiva_check CHECK ((data_conclusao >= data_inicio))
);


ALTER TABLE public.acao_corretiva OWNER TO postgres;

--
-- Name: andamento_da_denuncia; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.andamento_da_denuncia (
    id_andamento integer NOT NULL,
    status character varying(30) NOT NULL,
    data date NOT NULL,
    descricao text NOT NULL
);


ALTER TABLE public.andamento_da_denuncia OWNER TO postgres;

--
-- Name: apoio_a_denuncia; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.apoio_a_denuncia (
    data date NOT NULL,
    descricao text NOT NULL,
    fiscalizacao boolean NOT NULL,
    vistoria boolean NOT NULL,
    id_apoio integer NOT NULL
);


ALTER TABLE public.apoio_a_denuncia OWNER TO postgres;

--
-- Name: avalia; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.avalia (
    id_criterio integer NOT NULL,
    id_vistoria integer NOT NULL,
    resultado character varying(20),
    observacao text,
    data_hora_avaliacao timestamp without time zone,
    pontuacao numeric(8,2),
    CONSTRAINT chk_avalia_observacao CHECK ((((resultado)::text <> 'Não Conforme'::text) OR ((observacao IS NOT NULL) AND (TRIM(BOTH FROM observacao) <> ''::text)) OR (resultado IS NULL))),
    CONSTRAINT chk_avalia_pontuacao CHECK ((((pontuacao >= (0)::numeric) AND (pontuacao <= (100)::numeric)) OR (pontuacao IS NULL))),
    CONSTRAINT chk_avalia_resultado CHECK ((((resultado)::text = ANY ((ARRAY['Conforme'::character varying, 'Não Conforme'::character varying, 'Não Aplicável'::character varying])::text[])) OR (resultado IS NULL)))
);


ALTER TABLE public.avalia OWNER TO postgres;

--
-- Name: avaliacao_de_atendimento; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.avaliacao_de_atendimento (
    id_avaliacao integer NOT NULL,
    nota integer NOT NULL,
    descricao text NOT NULL,
    data date NOT NULL,
    reabertura_solicitada boolean DEFAULT false NOT NULL,
    motivo_da_reabertura text,
    CONSTRAINT avaliacao_de_atendimento_check CHECK (((NOT reabertura_solicitada) OR (motivo_da_reabertura IS NOT NULL))),
    CONSTRAINT avaliacao_de_atendimento_nota_check CHECK (((nota >= 0) AND (nota <= 10)))
);


ALTER TABLE public.avaliacao_de_atendimento OWNER TO postgres;

--
-- Name: categoria_de_servico; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.categoria_de_servico (
    id_categoria integer NOT NULL,
    nome character varying(150) NOT NULL,
    descricao text NOT NULL,
    orgao_responsavel character varying(150) NOT NULL,
    situacao character varying(30) NOT NULL,
    id_unidade integer NOT NULL,
    id_prazo integer NOT NULL,
    id_denuncia integer NOT NULL
);


ALTER TABLE public.categoria_de_servico OWNER TO postgres;

--
-- Name: cidadao; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.cidadao (
    data_de_nascimento date NOT NULL,
    logradouro character varying(255) NOT NULL,
    numero character varying(20) NOT NULL,
    bairro character varying(100) NOT NULL,
    cidade character varying(100) NOT NULL,
    uf character(2) NOT NULL,
    cep character(8) NOT NULL,
    id_usuario integer NOT NULL
);


ALTER TABLE public.cidadao OWNER TO postgres;

--
-- Name: contempla; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.contempla (
    id_notificacao integer NOT NULL,
    id_conformidade integer NOT NULL
);


ALTER TABLE public.contempla OWNER TO postgres;

--
-- Name: criterio; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.criterio (
    id_criterio integer NOT NULL,
    descricao text NOT NULL,
    peso numeric(8,2) NOT NULL,
    situacao character varying(30) NOT NULL,
    id_categoria integer NOT NULL,
    base_normativa text,
    CONSTRAINT chk_criterio_peso_1_5_inteiro CHECK ((((peso >= (1)::numeric) AND (peso <= (5)::numeric)) AND (peso = trunc(peso)))),
    CONSTRAINT chk_criterio_situacao CHECK (((situacao)::text = ANY ((ARRAY['Ativo'::character varying, 'Inativo'::character varying])::text[]))),
    CONSTRAINT criterio_peso_check CHECK ((peso > (0)::numeric))
);


ALTER TABLE public.criterio OWNER TO postgres;

--
-- Name: criterio_id_criterio_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

ALTER TABLE public.criterio ALTER COLUMN id_criterio ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.criterio_id_criterio_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: denuncia; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.denuncia (
    id_denuncia integer NOT NULL,
    protocolo character varying(40) NOT NULL,
    titulo character varying(150) NOT NULL,
    descricao text NOT NULL,
    data_e_hora timestamp without time zone NOT NULL,
    local character varying(255) NOT NULL,
    status character varying(30) NOT NULL,
    id_andamento integer NOT NULL,
    id_avaliacao integer NOT NULL
);


ALTER TABLE public.denuncia OWNER TO postgres;

--
-- Name: e_submetida_a; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.e_submetida_a (
    id_denuncia integer NOT NULL,
    id_triagem integer NOT NULL
);


ALTER TABLE public.e_submetida_a OWNER TO postgres;

--
-- Name: emite; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.emite (
    id_fiscal integer NOT NULL,
    id_notificacao integer NOT NULL
);


ALTER TABLE public.emite OWNER TO postgres;

--
-- Name: evidencia; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.evidencia (
    id_evidencia integer NOT NULL,
    nome character varying(255) NOT NULL,
    tipo_do_arquivo character varying(100) NOT NULL,
    tamanho bigint NOT NULL,
    descricao text NOT NULL,
    data date NOT NULL,
    CONSTRAINT evidencia_tamanho_check CHECK ((tamanho >= 0))
);


ALTER TABLE public.evidencia OWNER TO postgres;

--
-- Name: fiscal; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.fiscal (
    matricula character varying(30) NOT NULL,
    cargo character varying(100) NOT NULL,
    situacao character varying(30) NOT NULL,
    id_usuario integer NOT NULL,
    CONSTRAINT chk_fiscal_situacao CHECK (((situacao)::text = ANY ((ARRAY['Ativo'::character varying, 'Inativo'::character varying])::text[])))
);


ALTER TABLE public.fiscal OWNER TO postgres;

--
-- Name: gestor; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.gestor (
    matricula character varying(30) NOT NULL,
    orgao_de_lotacao character varying(150) NOT NULL,
    cargo character varying(100) NOT NULL,
    situacao character varying(30) NOT NULL,
    id_usuario integer NOT NULL
);


ALTER TABLE public.gestor OWNER TO postgres;

--
-- Name: nao_conformidade; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.nao_conformidade (
    id_conformidade integer NOT NULL,
    descricao text NOT NULL,
    gravidade character varying(30) NOT NULL,
    data date NOT NULL,
    situacao character varying(30) NOT NULL,
    id_vistoria integer,
    id_criterio integer,
    CONSTRAINT chk_nao_conformidade_gravidade CHECK (((gravidade)::text = ANY ((ARRAY['Leve'::character varying, 'Moderada'::character varying, 'Grave'::character varying, 'Gravíssima'::character varying])::text[]))),
    CONSTRAINT chk_nao_conformidade_situacao CHECK (((situacao)::text = ANY ((ARRAY['Aberta'::character varying, 'Em Correção'::character varying, 'Corrigida'::character varying])::text[])))
);


ALTER TABLE public.nao_conformidade OWNER TO postgres;

--
-- Name: nao_conformidade_id_conformidade_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.nao_conformidade_id_conformidade_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.nao_conformidade_id_conformidade_seq OWNER TO postgres;

--
-- Name: nao_conformidade_id_conformidade_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.nao_conformidade_id_conformidade_seq OWNED BY public.nao_conformidade.id_conformidade;


--
-- Name: notificacao; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.notificacao (
    id_notificacao integer NOT NULL,
    data date NOT NULL,
    prazo integer NOT NULL,
    descricao text NOT NULL,
    status character varying(30) NOT NULL,
    id_acao integer NOT NULL,
    id_sancao integer NOT NULL,
    id_orgao integer,
    CONSTRAINT notificacao_prazo_check CHECK ((prazo > 0))
);


ALTER TABLE public.notificacao OWNER TO postgres;

--
-- Name: notificacao_id_notificacao_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.notificacao_id_notificacao_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.notificacao_id_notificacao_seq OWNER TO postgres;

--
-- Name: notificacao_id_notificacao_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.notificacao_id_notificacao_seq OWNED BY public.notificacao.id_notificacao;


--
-- Name: orgao_responsavel; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.orgao_responsavel (
    id_orgao integer NOT NULL,
    sigla character varying(30) NOT NULL,
    cnpj character(14) NOT NULL,
    tipo character varying(50) NOT NULL,
    e_mail character varying(255) NOT NULL,
    telefone character varying(20) NOT NULL,
    logradouro character varying(255) NOT NULL,
    cep character(8) NOT NULL,
    uf character(2) NOT NULL,
    numero character varying(20) NOT NULL,
    cidade character varying(100) NOT NULL,
    bairro character varying(100) NOT NULL,
    id_categoria integer NOT NULL,
    id_fiscal integer NOT NULL,
    id_triagem integer NOT NULL,
    id_notificacao integer NOT NULL
);


ALTER TABLE public.orgao_responsavel OWNER TO postgres;

--
-- Name: possui; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.possui (
    id_denuncia integer NOT NULL,
    id_evidencia integer NOT NULL
);


ALTER TABLE public.possui OWNER TO postgres;

--
-- Name: prazo_de_correcao; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.prazo_de_correcao (
    id_prazo integer NOT NULL,
    gravidade character varying(30) NOT NULL,
    prazo integer NOT NULL,
    data_inicial date NOT NULL,
    situacao character varying(30) NOT NULL,
    CONSTRAINT prazo_de_correcao_prazo_check CHECK ((prazo > 0))
);


ALTER TABLE public.prazo_de_correcao OWNER TO postgres;

--
-- Name: realiza_apoio; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.realiza_apoio (
    id_usuario integer NOT NULL,
    id_apoio integer NOT NULL
);


ALTER TABLE public.realiza_apoio OWNER TO postgres;

--
-- Name: realiza_triagem; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.realiza_triagem (
    id_fiscal integer NOT NULL,
    id_triagem integer NOT NULL
);


ALTER TABLE public.realiza_triagem OWNER TO postgres;

--
-- Name: registra; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.registra (
    id_usuario integer NOT NULL,
    id_denuncia integer NOT NULL
);


ALTER TABLE public.registra OWNER TO postgres;

--
-- Name: resultado; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.resultado (
    resultado text NOT NULL,
    observacoes text NOT NULL,
    data_da_avaliacao date NOT NULL,
    id_conformidade integer NOT NULL
);


ALTER TABLE public.resultado OWNER TO postgres;

--
-- Name: sancao; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.sancao (
    id_sancao integer NOT NULL,
    tipo character varying(50) NOT NULL,
    valor_multa numeric(12,2) NOT NULL,
    data date NOT NULL,
    fundamentacao_legal text NOT NULL,
    situacao character varying(30) NOT NULL,
    CONSTRAINT sancao_valor_multa_check CHECK ((valor_multa >= (0)::numeric))
);


ALTER TABLE public.sancao OWNER TO postgres;

--
-- Name: triagem; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.triagem (
    id_triagem integer NOT NULL,
    prioridade character varying(30) NOT NULL,
    data date NOT NULL,
    justificativa text NOT NULL
);


ALTER TABLE public.triagem OWNER TO postgres;

--
-- Name: unidade_de_prestacao_de_servico; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.unidade_de_prestacao_de_servico (
    id_unidade integer NOT NULL,
    nome character varying(150) NOT NULL,
    logradouro character varying(255) NOT NULL,
    cep character(8) NOT NULL,
    uf character(2) NOT NULL,
    numero character varying(20) NOT NULL,
    bairro character varying(100) NOT NULL,
    cidade character varying(100) NOT NULL,
    latitude numeric(9,6) NOT NULL,
    longitude numeric(9,6) NOT NULL,
    horario_de_operacao character varying(150) NOT NULL,
    situacao character varying(30) NOT NULL,
    id_orgao integer,
    CONSTRAINT unidade_de_prestacao_de_servico_latitude_check CHECK (((latitude >= ('-90'::integer)::numeric) AND (latitude <= (90)::numeric))),
    CONSTRAINT unidade_de_prestacao_de_servico_longitude_check CHECK (((longitude >= ('-180'::integer)::numeric) AND (longitude <= (180)::numeric)))
);


ALTER TABLE public.unidade_de_prestacao_de_servico OWNER TO postgres;

--
-- Name: usuario; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.usuario (
    id_usuario integer NOT NULL,
    nome_completo character varying(150) NOT NULL,
    cpf character(11) NOT NULL,
    e_mail character varying(255) NOT NULL,
    telefone character varying(20) NOT NULL
);


ALTER TABLE public.usuario OWNER TO postgres;

--
-- Name: vistoria; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.vistoria (
    id_vistoria integer NOT NULL,
    data_e_hora_agendada timestamp without time zone NOT NULL,
    tipo character varying(50) NOT NULL,
    status character varying(30) NOT NULL,
    id_fiscal integer NOT NULL,
    id_unidade integer,
    pontuacao_final numeric(5,2),
    CONSTRAINT chk_vistoria_pontuacao_final CHECK ((((pontuacao_final >= (0)::numeric) AND (pontuacao_final <= (100)::numeric)) OR (pontuacao_final IS NULL))),
    CONSTRAINT chk_vistoria_status CHECK (((status)::text = ANY ((ARRAY['Agendada'::character varying, 'Realizada'::character varying, 'Cancelada'::character varying])::text[]))),
    CONSTRAINT chk_vistoria_tipo CHECK (((tipo)::text = ANY ((ARRAY['Rotina'::character varying, 'Por Denúncia'::character varying, 'Retorno'::character varying])::text[])))
);


ALTER TABLE public.vistoria OWNER TO postgres;

--
-- Name: vistoria_denuncia; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.vistoria_denuncia (
    id_vistoria integer NOT NULL,
    id_denuncia integer NOT NULL
);


ALTER TABLE public.vistoria_denuncia OWNER TO postgres;

--
-- Name: vistoria_id_vistoria_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

ALTER TABLE public.vistoria ALTER COLUMN id_vistoria ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME public.vistoria_id_vistoria_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: nao_conformidade id_conformidade; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.nao_conformidade ALTER COLUMN id_conformidade SET DEFAULT nextval('public.nao_conformidade_id_conformidade_seq'::regclass);


--
-- Name: notificacao id_notificacao; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.notificacao ALTER COLUMN id_notificacao SET DEFAULT nextval('public.notificacao_id_notificacao_seq'::regclass);


--
-- Data for Name: acao_corretiva; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.acao_corretiva (id_acao, descricao, responsavel, data_inicio, data_conclusao, situacao) FROM stdin;
1	Reparar iluminação	Equipe de manutenção	2026-11-15	2026-11-20	Concluída
2	Restabelecer acesso	Equipe técnica	2026-11-21	2026-11-30	Em andamento
\.


--
-- Data for Name: andamento_da_denuncia; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.andamento_da_denuncia (id_andamento, status, data, descricao) FROM stdin;
1	Concluída	2026-11-20	Reparo realizado
2	Em andamento	2026-11-22	Notificação emitida
3	Aberta	2026-11-27	Aguardando triagem
\.


--
-- Data for Name: apoio_a_denuncia; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.apoio_a_denuncia (data, descricao, fiscalizacao, vistoria, id_apoio) FROM stdin;
2026-11-10	Solicitação de fiscalização	t	f	1
2026-11-11	Solicitação de vistoria	f	t	2
\.


--
-- Data for Name: avalia; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.avalia (id_criterio, id_vistoria, resultado, observacao, data_hora_avaliacao, pontuacao) FROM stdin;
2	3	\N	\N	\N	\N
3	3	\N	\N	\N	\N
2	2	Não Conforme	Acessibilidade comprometida: acesso obstruído.	2026-12-03 17:17:02.382426	0.00
1	1	Não Conforme	Luminárias inoperantes identificadas durante a vistoria.	2026-12-03 17:17:02.382426	0.00
1	6	Conforme	\N	2026-12-06 01:37:47.218114	3.00
3	6	Conforme	\N	2026-12-06 01:37:47.218114	1.00
1	7	Conforme	melhorias	2026-12-06 03:23:33.383735	3.00
3	7	Conforme	teste	2026-12-06 03:23:33.383735	1.00
1	8	Não Conforme	não sei	2026-12-06 03:28:32.204821	0.00
3	8	Não Conforme	teste	2026-12-06 03:28:32.204821	0.00
\.


--
-- Data for Name: avaliacao_de_atendimento; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.avaliacao_de_atendimento (id_avaliacao, nota, descricao, data, reabertura_solicitada, motivo_da_reabertura) FROM stdin;
1	9	Problema resolvido	2026-11-21	f	\N
2	3	Problema persiste	2026-11-23	t	Acesso ainda obstruído
\.


--
-- Data for Name: categoria_de_servico; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.categoria_de_servico (id_categoria, nome, descricao, orgao_responsavel, situacao, id_unidade, id_prazo, id_denuncia) FROM stdin;
1	Infraestrutura	Manutenção predial	Secretaria A	Ativa	1	1	1
2	Acessibilidade	Acesso ao serviço	Secretaria B	Ativa	2	2	2
\.


--
-- Data for Name: cidadao; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.cidadao (data_de_nascimento, logradouro, numero, bairro, cidade, uf, cep, id_usuario) FROM stdin;
1999-03-10	Rua A	10	Centro	Quixadá	CE	63900000	1
1995-06-12	Rua B	20	Centro	Quixadá	CE	63900000	4
2000-07-15	Rua C	30	Centro	Quixadá	CE	63900000	5
\.


--
-- Data for Name: contempla; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.contempla (id_notificacao, id_conformidade) FROM stdin;
1	1
2	2
5	1
6	4
\.


--
-- Data for Name: criterio; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.criterio (id_criterio, descricao, peso, situacao, id_categoria, base_normativa) FROM stdin;
3	Sinalização	1.00	Ativo	1	Resolução CONTRAN nº 973/2022 - Regulamento de Sinalização Viária e Manual Brasileiro de Sinalização de Trânsito
2	Acessibilidade com gado	4.00	Ativo	2	ABNT NBR 9050:2020 - Versão Corrigida:2021 - Acessibilidade
1	Iluminação adequada	4.00	Ativo	1	ABNT NBR 5101:2024 - Iluminação viária
\.


--
-- Data for Name: denuncia; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.denuncia (id_denuncia, protocolo, titulo, descricao, data_e_hora, local, status, id_andamento, id_avaliacao) FROM stdin;
1	DEN-001	Iluminação deficiente	Luminárias apagadas	2026-11-10 08:00:00	Unidade A	Concluída	1	1
2	DEN-002	Acesso obstruído	Rampa bloqueada	2026-11-11 09:00:00	Unidade B	Em andamento	2	2
3	DEN-003	Falta de sinalização	Placas ausentes	2026-11-27 10:00:00	Unidade A	Aberta	3	2
\.


--
-- Data for Name: e_submetida_a; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.e_submetida_a (id_denuncia, id_triagem) FROM stdin;
1	1
2	2
\.


--
-- Data for Name: emite; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.emite (id_fiscal, id_notificacao) FROM stdin;
2	1
2	2
\.


--
-- Data for Name: evidencia; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.evidencia (id_evidencia, nome, tipo_do_arquivo, tamanho, descricao, data) FROM stdin;
1	foto_luz.jpg	image/jpeg	120000	Foto fictícia	2026-11-10
2	foto_rampa.jpg	image/jpeg	160000	Foto fictícia	2026-11-11
3	relato.txt	text/plain	500	Relato fictício	2026-11-27
\.


--
-- Data for Name: fiscal; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.fiscal (matricula, cargo, situacao, id_usuario) FROM stdin;
F001	Fiscal de serviços	Ativo	2
F002	Fiscal de serviços	Ativo	6
\.


--
-- Data for Name: gestor; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.gestor (matricula, orgao_de_lotacao, cargo, situacao, id_usuario) FROM stdin;
G001	Secretaria fictícia	Gestor	Ativo	3
\.


--
-- Data for Name: nao_conformidade; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.nao_conformidade (id_conformidade, descricao, gravidade, data, situacao, id_vistoria, id_criterio) FROM stdin;
2	Rampa obstruída	Grave	2026-11-21	Aberta	2	2
1	Luminárias inoperantes	Moderada	2026-11-15	Aberta	1	1
3	Problema com o gado	Grave	2026-12-03	Corrigida	2	2
4	problema com o semaforo	Moderada	2026-12-03	Aberta	8	3
\.


--
-- Data for Name: notificacao; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.notificacao (id_notificacao, data, prazo, descricao, status, id_acao, id_sancao, id_orgao) FROM stdin;
1	2026-11-16	10	Notificação de iluminação	Emitida	1	1	1
2	2026-11-22	14	Notificação de acessibilidade	Emitida	2	2	2
5	2026-12-06	10	notificação de teste	Entregue	1	1	1
6	2026-12-02	5	semaforo	Entregue	1	2	1
\.


--
-- Data for Name: orgao_responsavel; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.orgao_responsavel (id_orgao, sigla, cnpj, tipo, e_mail, telefone, logradouro, cep, uf, numero, cidade, bairro, id_categoria, id_fiscal, id_triagem, id_notificacao) FROM stdin;
2	SB	00000000000002	Municipal	sb@example.invalid	68999999999	Rua B	63900000	CE	200	Quixadá	Centro	2	2	2	2
1	SA	00000000000001	Municipal	sa@example.invalid	68999999999	Rua A	63900000	CE	100	Quixadá	Centro	1	6	1	1
\.


--
-- Data for Name: possui; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.possui (id_denuncia, id_evidencia) FROM stdin;
1	1
2	2
3	3
\.


--
-- Data for Name: prazo_de_correcao; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.prazo_de_correcao (id_prazo, gravidade, prazo, data_inicial, situacao) FROM stdin;
1	Média	10	2026-11-16	Concluído
2	Alta	5	2026-11-22	Em aberto
\.


--
-- Data for Name: realiza_apoio; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.realiza_apoio (id_usuario, id_apoio) FROM stdin;
4	1
5	1
1	2
\.


--
-- Data for Name: realiza_triagem; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.realiza_triagem (id_fiscal, id_triagem) FROM stdin;
2	1
2	2
\.


--
-- Data for Name: registra; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.registra (id_usuario, id_denuncia) FROM stdin;
1	1
4	2
5	3
\.


--
-- Data for Name: resultado; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.resultado (resultado, observacoes, data_da_avaliacao, id_conformidade) FROM stdin;
Conforme após correção	Iluminação restabelecida	2026-11-20	1
Não conforme	Aguardando nova vistoria	2026-11-22	2
\.


--
-- Data for Name: sancao; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.sancao (id_sancao, tipo, valor_multa, data, fundamentacao_legal, situacao) FROM stdin;
1	Multa	250.00	2026-11-16	Fundamento fictício para demonstração	Aplicada
2	Advertência	200.00	2026-11-22	Fundamento fictício para demonstração	Emitida
\.


--
-- Data for Name: triagem; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.triagem (id_triagem, prioridade, data, justificativa) FROM stdin;
1	Média	2026-11-12	Iluminação parcial
2	Alta	2026-11-13	Impacto na acessibilidade
\.


--
-- Data for Name: unidade_de_prestacao_de_servico; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.unidade_de_prestacao_de_servico (id_unidade, nome, logradouro, cep, uf, numero, bairro, cidade, latitude, longitude, horario_de_operacao, situacao, id_orgao) FROM stdin;
1	Unidade A	Rua A	63900000	CE	100	Centro	Quixadá	-4.970000	-39.010000	08:00-17:00	Ativa	1
2	Unidade B	Rua B	63900000	CE	200	Centro	Quixadá	-4.980000	-39.020000	08:00-17:00	Ativa	2
\.


--
-- Data for Name: usuario; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.usuario (id_usuario, nome_completo, cpf, e_mail, telefone) FROM stdin;
1	Ana Alvarez	00000000001	ana@example.invalid	85900000001
2	Bruno Borges	00000000002	bruno@example.invalid	85900000002
3	Carla Castro	00000000003	carla@example.invalid	85900000003
4	Diego Diespeno	00000000004	diego@example.invalid	85900000004
5	Eva Exarto	00000000005	eva@example.invalid	
6	Carlos Henrique	12345678901	carlos.henrique@fiscaliza.com	88999990006
\.


--
-- Data for Name: vistoria; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.vistoria (id_vistoria, data_e_hora_agendada, tipo, status, id_fiscal, id_unidade, pontuacao_final) FROM stdin;
3	2026-12-01 09:00:00	Retorno	Cancelada	2	\N	\N
2	2026-11-21 09:00:00	Rotina	Realizada	2	2	0.00
1	2026-11-15 09:00:00	Rotina	Realizada	2	1	0.00
4	2026-12-23 23:36:00	Por Denúncia	Cancelada	6	1	\N
5	2026-12-23 15:29:00	Por Denúncia	Cancelada	6	1	\N
6	2026-12-07 00:41:00	Rotina	Realizada	6	1	100.00
7	2026-12-07 03:18:00	Rotina	Realizada	6	1	100.00
8	2026-12-07 03:28:00	Por Denúncia	Realizada	6	1	\N
\.


--
-- Data for Name: vistoria_denuncia; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.vistoria_denuncia (id_vistoria, id_denuncia) FROM stdin;
2	2
2	3
1	1
4	2
5	2
6	3
7	3
8	3
\.


--
-- Name: criterio_id_criterio_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.criterio_id_criterio_seq', 7, true);


--
-- Name: nao_conformidade_id_conformidade_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.nao_conformidade_id_conformidade_seq', 4, true);


--
-- Name: notificacao_id_notificacao_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.notificacao_id_notificacao_seq', 6, true);


--
-- Name: vistoria_id_vistoria_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.vistoria_id_vistoria_seq', 8, true);


--
-- Name: acao_corretiva acao_corretiva_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.acao_corretiva
    ADD CONSTRAINT acao_corretiva_pkey PRIMARY KEY (id_acao);


--
-- Name: andamento_da_denuncia andamento_da_denuncia_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.andamento_da_denuncia
    ADD CONSTRAINT andamento_da_denuncia_pkey PRIMARY KEY (id_andamento);


--
-- Name: apoio_a_denuncia apoio_a_denuncia_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.apoio_a_denuncia
    ADD CONSTRAINT apoio_a_denuncia_pkey PRIMARY KEY (id_apoio);


--
-- Name: avalia avalia_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.avalia
    ADD CONSTRAINT avalia_pkey PRIMARY KEY (id_criterio, id_vistoria);


--
-- Name: avaliacao_de_atendimento avaliacao_de_atendimento_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.avaliacao_de_atendimento
    ADD CONSTRAINT avaliacao_de_atendimento_pkey PRIMARY KEY (id_avaliacao);


--
-- Name: categoria_de_servico categoria_de_servico_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.categoria_de_servico
    ADD CONSTRAINT categoria_de_servico_pkey PRIMARY KEY (id_categoria);


--
-- Name: notificacao chk_notificacao_prazo_positivo; Type: CHECK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE public.notificacao
    ADD CONSTRAINT chk_notificacao_prazo_positivo CHECK ((prazo > 0)) NOT VALID;


--
-- Name: cidadao cidadao_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.cidadao
    ADD CONSTRAINT cidadao_pkey PRIMARY KEY (id_usuario);


--
-- Name: contempla contempla_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.contempla
    ADD CONSTRAINT contempla_pkey PRIMARY KEY (id_notificacao, id_conformidade);


--
-- Name: criterio criterio_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.criterio
    ADD CONSTRAINT criterio_pkey PRIMARY KEY (id_criterio);


--
-- Name: denuncia denuncia_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.denuncia
    ADD CONSTRAINT denuncia_pkey PRIMARY KEY (id_denuncia);


--
-- Name: denuncia denuncia_protocolo_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.denuncia
    ADD CONSTRAINT denuncia_protocolo_key UNIQUE (protocolo);


--
-- Name: e_submetida_a e_submetida_a_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.e_submetida_a
    ADD CONSTRAINT e_submetida_a_pkey PRIMARY KEY (id_denuncia, id_triagem);


--
-- Name: emite emite_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.emite
    ADD CONSTRAINT emite_pkey PRIMARY KEY (id_fiscal, id_notificacao);


--
-- Name: evidencia evidencia_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.evidencia
    ADD CONSTRAINT evidencia_pkey PRIMARY KEY (id_evidencia);


--
-- Name: fiscal fiscal_matricula_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.fiscal
    ADD CONSTRAINT fiscal_matricula_key UNIQUE (matricula);


--
-- Name: fiscal fiscal_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.fiscal
    ADD CONSTRAINT fiscal_pkey PRIMARY KEY (id_usuario);


--
-- Name: gestor gestor_matricula_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.gestor
    ADD CONSTRAINT gestor_matricula_key UNIQUE (matricula);


--
-- Name: gestor gestor_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.gestor
    ADD CONSTRAINT gestor_pkey PRIMARY KEY (id_usuario);


--
-- Name: nao_conformidade nao_conformidade_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.nao_conformidade
    ADD CONSTRAINT nao_conformidade_pkey PRIMARY KEY (id_conformidade);


--
-- Name: notificacao notificacao_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.notificacao
    ADD CONSTRAINT notificacao_pkey PRIMARY KEY (id_notificacao);


--
-- Name: orgao_responsavel orgao_responsavel_cnpj_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orgao_responsavel
    ADD CONSTRAINT orgao_responsavel_cnpj_key UNIQUE (cnpj);


--
-- Name: orgao_responsavel orgao_responsavel_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orgao_responsavel
    ADD CONSTRAINT orgao_responsavel_pkey PRIMARY KEY (id_orgao);


--
-- Name: vistoria_denuncia pk_vistoria_denuncia; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.vistoria_denuncia
    ADD CONSTRAINT pk_vistoria_denuncia PRIMARY KEY (id_vistoria, id_denuncia);


--
-- Name: possui possui_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.possui
    ADD CONSTRAINT possui_pkey PRIMARY KEY (id_denuncia, id_evidencia);


--
-- Name: prazo_de_correcao prazo_de_correcao_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.prazo_de_correcao
    ADD CONSTRAINT prazo_de_correcao_pkey PRIMARY KEY (id_prazo);


--
-- Name: realiza_apoio realiza_apoio_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.realiza_apoio
    ADD CONSTRAINT realiza_apoio_pkey PRIMARY KEY (id_usuario, id_apoio);


--
-- Name: realiza_triagem realiza_triagem_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.realiza_triagem
    ADD CONSTRAINT realiza_triagem_pkey PRIMARY KEY (id_fiscal, id_triagem);


--
-- Name: registra registra_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.registra
    ADD CONSTRAINT registra_pkey PRIMARY KEY (id_usuario, id_denuncia);


--
-- Name: resultado resultado_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.resultado
    ADD CONSTRAINT resultado_pkey PRIMARY KEY (id_conformidade);


--
-- Name: sancao sancao_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.sancao
    ADD CONSTRAINT sancao_pkey PRIMARY KEY (id_sancao);


--
-- Name: triagem triagem_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.triagem
    ADD CONSTRAINT triagem_pkey PRIMARY KEY (id_triagem);


--
-- Name: unidade_de_prestacao_de_servico unidade_de_prestacao_de_servico_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.unidade_de_prestacao_de_servico
    ADD CONSTRAINT unidade_de_prestacao_de_servico_pkey PRIMARY KEY (id_unidade);


--
-- Name: usuario usuario_cpf_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.usuario
    ADD CONSTRAINT usuario_cpf_key UNIQUE (cpf);


--
-- Name: usuario usuario_e_mail_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.usuario
    ADD CONSTRAINT usuario_e_mail_key UNIQUE (e_mail);


--
-- Name: usuario usuario_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.usuario
    ADD CONSTRAINT usuario_pkey PRIMARY KEY (id_usuario);


--
-- Name: vistoria vistoria_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.vistoria
    ADD CONSTRAINT vistoria_pkey PRIMARY KEY (id_vistoria);


--
-- Name: uq_criterio_categoria_descricao; Type: INDEX; Schema: public; Owner: postgres
--

CREATE UNIQUE INDEX uq_criterio_categoria_descricao ON public.criterio USING btree (id_categoria, lower(btrim(descricao)));


--
-- Name: uq_vistoria_fiscal_horario; Type: INDEX; Schema: public; Owner: postgres
--

CREATE UNIQUE INDEX uq_vistoria_fiscal_horario ON public.vistoria USING btree (id_fiscal, data_e_hora_agendada) WHERE ((status)::text = 'Agendada'::text);


--
-- Name: avalia trg_atualizar_pontuacao_final; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER trg_atualizar_pontuacao_final AFTER INSERT OR DELETE OR UPDATE ON public.avalia FOR EACH ROW EXECUTE FUNCTION public.atualizar_pontuacao_final_vistoria();


--
-- Name: avalia trg_calcular_pontuacao_avaliacao; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER trg_calcular_pontuacao_avaliacao BEFORE INSERT OR UPDATE OF resultado, id_criterio ON public.avalia FOR EACH ROW EXECUTE FUNCTION public.calcular_pontuacao_avaliacao();


--
-- Name: criterio trg_exigir_base_normativa_criterio; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER trg_exigir_base_normativa_criterio BEFORE INSERT OR UPDATE OF base_normativa ON public.criterio FOR EACH ROW EXECUTE FUNCTION public.exigir_base_normativa_criterio();


--
-- Name: vistoria_denuncia trg_impedir_remocao_ultima_denuncia; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER trg_impedir_remocao_ultima_denuncia BEFORE DELETE ON public.vistoria_denuncia FOR EACH ROW EXECUTE FUNCTION public.impedir_remocao_ultima_denuncia();


--
-- Name: criterio trg_proteger_criterio_utilizado; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER trg_proteger_criterio_utilizado BEFORE DELETE ON public.criterio FOR EACH ROW EXECUTE FUNCTION public.proteger_criterio_utilizado();


--
-- Name: avalia trg_validar_categoria_avaliacao; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER trg_validar_categoria_avaliacao BEFORE INSERT OR UPDATE OF id_criterio, id_vistoria ON public.avalia FOR EACH ROW EXECUTE FUNCTION public.validar_categoria_avaliacao();


--
-- Name: contempla trg_validar_contempla_notificacao; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE CONSTRAINT TRIGGER trg_validar_contempla_notificacao AFTER INSERT OR DELETE OR UPDATE ON public.contempla DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.validar_notificacao_com_nao_conformidade();


--
-- Name: vistoria_denuncia trg_validar_denuncia_associacao; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE CONSTRAINT TRIGGER trg_validar_denuncia_associacao AFTER INSERT OR DELETE OR UPDATE ON public.vistoria_denuncia DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.validar_vistoria_com_denuncia();


--
-- Name: vistoria trg_validar_denuncia_vistoria; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE CONSTRAINT TRIGGER trg_validar_denuncia_vistoria AFTER INSERT OR UPDATE OF tipo ON public.vistoria DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.validar_vistoria_com_denuncia();


--
-- Name: vistoria trg_validar_fechamento_vistoria; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER trg_validar_fechamento_vistoria BEFORE UPDATE OF status ON public.vistoria FOR EACH ROW EXECUTE FUNCTION public.validar_fechamento_vistoria();


--
-- Name: nao_conformidade trg_validar_nao_conformidade; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER trg_validar_nao_conformidade BEFORE INSERT OR UPDATE OF id_vistoria, id_criterio ON public.nao_conformidade FOR EACH ROW EXECUTE FUNCTION public.validar_nao_conformidade();


--
-- Name: notificacao trg_validar_notificacao_contempla; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE CONSTRAINT TRIGGER trg_validar_notificacao_contempla AFTER INSERT OR UPDATE ON public.notificacao DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.validar_notificacao_com_nao_conformidade();


--
-- Name: contempla trg_validar_orgao_notificacao_conformidade; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER trg_validar_orgao_notificacao_conformidade BEFORE INSERT OR UPDATE ON public.contempla FOR EACH ROW EXECUTE FUNCTION public.validar_orgao_notificacao_conformidade();


--
-- Name: vistoria trg_validar_vistoria_agendada; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER trg_validar_vistoria_agendada BEFORE INSERT OR UPDATE OF id_fiscal, id_unidade, data_e_hora_agendada, status ON public.vistoria FOR EACH ROW EXECUTE FUNCTION public.validar_vistoria_agendada();


--
-- Name: avalia trg_verificar_vistoria_avaliacao; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER trg_verificar_vistoria_avaliacao BEFORE INSERT OR UPDATE OF id_vistoria ON public.avalia FOR EACH ROW EXECUTE FUNCTION public.verificar_vistoria_avaliacao();


--
-- Name: avalia avalia_id_criterio_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.avalia
    ADD CONSTRAINT avalia_id_criterio_fkey FOREIGN KEY (id_criterio) REFERENCES public.criterio(id_criterio);


--
-- Name: avalia avalia_id_vistoria_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.avalia
    ADD CONSTRAINT avalia_id_vistoria_fkey FOREIGN KEY (id_vistoria) REFERENCES public.vistoria(id_vistoria);


--
-- Name: categoria_de_servico categoria_de_servico_id_denuncia_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.categoria_de_servico
    ADD CONSTRAINT categoria_de_servico_id_denuncia_fkey FOREIGN KEY (id_denuncia) REFERENCES public.denuncia(id_denuncia);


--
-- Name: categoria_de_servico categoria_de_servico_id_prazo_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.categoria_de_servico
    ADD CONSTRAINT categoria_de_servico_id_prazo_fkey FOREIGN KEY (id_prazo) REFERENCES public.prazo_de_correcao(id_prazo);


--
-- Name: categoria_de_servico categoria_de_servico_id_unidade_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.categoria_de_servico
    ADD CONSTRAINT categoria_de_servico_id_unidade_fkey FOREIGN KEY (id_unidade) REFERENCES public.unidade_de_prestacao_de_servico(id_unidade);


--
-- Name: cidadao cidadao_id_usuario_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.cidadao
    ADD CONSTRAINT cidadao_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES public.usuario(id_usuario);


--
-- Name: contempla contempla_id_conformidade_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.contempla
    ADD CONSTRAINT contempla_id_conformidade_fkey FOREIGN KEY (id_conformidade) REFERENCES public.nao_conformidade(id_conformidade);


--
-- Name: contempla contempla_id_notificacao_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.contempla
    ADD CONSTRAINT contempla_id_notificacao_fkey FOREIGN KEY (id_notificacao) REFERENCES public.notificacao(id_notificacao);


--
-- Name: denuncia denuncia_id_andamento_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.denuncia
    ADD CONSTRAINT denuncia_id_andamento_fkey FOREIGN KEY (id_andamento) REFERENCES public.andamento_da_denuncia(id_andamento);


--
-- Name: denuncia denuncia_id_avaliacao_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.denuncia
    ADD CONSTRAINT denuncia_id_avaliacao_fkey FOREIGN KEY (id_avaliacao) REFERENCES public.avaliacao_de_atendimento(id_avaliacao);


--
-- Name: e_submetida_a e_submetida_a_id_denuncia_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.e_submetida_a
    ADD CONSTRAINT e_submetida_a_id_denuncia_fkey FOREIGN KEY (id_denuncia) REFERENCES public.denuncia(id_denuncia);


--
-- Name: e_submetida_a e_submetida_a_id_triagem_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.e_submetida_a
    ADD CONSTRAINT e_submetida_a_id_triagem_fkey FOREIGN KEY (id_triagem) REFERENCES public.triagem(id_triagem);


--
-- Name: emite emite_id_fiscal_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.emite
    ADD CONSTRAINT emite_id_fiscal_fkey FOREIGN KEY (id_fiscal) REFERENCES public.fiscal(id_usuario);


--
-- Name: emite emite_id_notificacao_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.emite
    ADD CONSTRAINT emite_id_notificacao_fkey FOREIGN KEY (id_notificacao) REFERENCES public.notificacao(id_notificacao);


--
-- Name: fiscal fiscal_id_usuario_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.fiscal
    ADD CONSTRAINT fiscal_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES public.usuario(id_usuario);


--
-- Name: criterio fk_criterio_categoria; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.criterio
    ADD CONSTRAINT fk_criterio_categoria FOREIGN KEY (id_categoria) REFERENCES public.categoria_de_servico(id_categoria);


--
-- Name: nao_conformidade fk_nao_conformidade_avalia; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.nao_conformidade
    ADD CONSTRAINT fk_nao_conformidade_avalia FOREIGN KEY (id_criterio, id_vistoria) REFERENCES public.avalia(id_criterio, id_vistoria) NOT VALID;


--
-- Name: notificacao fk_notificacao_orgao; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.notificacao
    ADD CONSTRAINT fk_notificacao_orgao FOREIGN KEY (id_orgao) REFERENCES public.orgao_responsavel(id_orgao) NOT VALID;


--
-- Name: unidade_de_prestacao_de_servico fk_unidade_orgao; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.unidade_de_prestacao_de_servico
    ADD CONSTRAINT fk_unidade_orgao FOREIGN KEY (id_orgao) REFERENCES public.orgao_responsavel(id_orgao);


--
-- Name: vistoria_denuncia fk_vistoria_denuncia_denuncia; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.vistoria_denuncia
    ADD CONSTRAINT fk_vistoria_denuncia_denuncia FOREIGN KEY (id_denuncia) REFERENCES public.denuncia(id_denuncia);


--
-- Name: vistoria_denuncia fk_vistoria_denuncia_vistoria; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.vistoria_denuncia
    ADD CONSTRAINT fk_vistoria_denuncia_vistoria FOREIGN KEY (id_vistoria) REFERENCES public.vistoria(id_vistoria);


--
-- Name: vistoria fk_vistoria_unidade; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.vistoria
    ADD CONSTRAINT fk_vistoria_unidade FOREIGN KEY (id_unidade) REFERENCES public.unidade_de_prestacao_de_servico(id_unidade);


--
-- Name: gestor gestor_id_usuario_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.gestor
    ADD CONSTRAINT gestor_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES public.usuario(id_usuario);


--
-- Name: notificacao notificacao_id_acao_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.notificacao
    ADD CONSTRAINT notificacao_id_acao_fkey FOREIGN KEY (id_acao) REFERENCES public.acao_corretiva(id_acao);


--
-- Name: notificacao notificacao_id_sancao_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.notificacao
    ADD CONSTRAINT notificacao_id_sancao_fkey FOREIGN KEY (id_sancao) REFERENCES public.sancao(id_sancao);


--
-- Name: orgao_responsavel orgao_responsavel_id_categoria_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orgao_responsavel
    ADD CONSTRAINT orgao_responsavel_id_categoria_fkey FOREIGN KEY (id_categoria) REFERENCES public.categoria_de_servico(id_categoria);


--
-- Name: orgao_responsavel orgao_responsavel_id_fiscal_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orgao_responsavel
    ADD CONSTRAINT orgao_responsavel_id_fiscal_fkey FOREIGN KEY (id_fiscal) REFERENCES public.fiscal(id_usuario);


--
-- Name: orgao_responsavel orgao_responsavel_id_notificacao_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orgao_responsavel
    ADD CONSTRAINT orgao_responsavel_id_notificacao_fkey FOREIGN KEY (id_notificacao) REFERENCES public.notificacao(id_notificacao);


--
-- Name: orgao_responsavel orgao_responsavel_id_triagem_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.orgao_responsavel
    ADD CONSTRAINT orgao_responsavel_id_triagem_fkey FOREIGN KEY (id_triagem) REFERENCES public.triagem(id_triagem);


--
-- Name: possui possui_id_denuncia_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.possui
    ADD CONSTRAINT possui_id_denuncia_fkey FOREIGN KEY (id_denuncia) REFERENCES public.denuncia(id_denuncia);


--
-- Name: possui possui_id_evidencia_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.possui
    ADD CONSTRAINT possui_id_evidencia_fkey FOREIGN KEY (id_evidencia) REFERENCES public.evidencia(id_evidencia);


--
-- Name: realiza_apoio realiza_apoio_id_apoio_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.realiza_apoio
    ADD CONSTRAINT realiza_apoio_id_apoio_fkey FOREIGN KEY (id_apoio) REFERENCES public.apoio_a_denuncia(id_apoio);


--
-- Name: realiza_apoio realiza_apoio_id_usuario_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.realiza_apoio
    ADD CONSTRAINT realiza_apoio_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES public.cidadao(id_usuario);


--
-- Name: realiza_triagem realiza_triagem_id_fiscal_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.realiza_triagem
    ADD CONSTRAINT realiza_triagem_id_fiscal_fkey FOREIGN KEY (id_fiscal) REFERENCES public.fiscal(id_usuario);


--
-- Name: realiza_triagem realiza_triagem_id_triagem_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.realiza_triagem
    ADD CONSTRAINT realiza_triagem_id_triagem_fkey FOREIGN KEY (id_triagem) REFERENCES public.triagem(id_triagem);


--
-- Name: registra registra_id_denuncia_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.registra
    ADD CONSTRAINT registra_id_denuncia_fkey FOREIGN KEY (id_denuncia) REFERENCES public.denuncia(id_denuncia);


--
-- Name: registra registra_id_usuario_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.registra
    ADD CONSTRAINT registra_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES public.cidadao(id_usuario);


--
-- Name: resultado resultado_id_conformidade_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.resultado
    ADD CONSTRAINT resultado_id_conformidade_fkey FOREIGN KEY (id_conformidade) REFERENCES public.nao_conformidade(id_conformidade);


--
-- Name: vistoria vistoria_id_fiscal_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.vistoria
    ADD CONSTRAINT vistoria_id_fiscal_fkey FOREIGN KEY (id_fiscal) REFERENCES public.fiscal(id_usuario);


--
-- PostgreSQL database dump complete
--

\unrestrict At6fgx7O3PlgmNiog1CjKtlloCvhreSCyfzLVuHzNwkYZdcGS6PpSwi2pvGcBtp

