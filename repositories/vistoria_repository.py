from sqlalchemy import text
from database import engine


def listar_fiscais(id_unidade=None):
    sql = """
        SELECT
            f.id_usuario,
            f.matricula,
            u.nome_completo,
            o.id_orgao
        FROM fiscal f
        INNER JOIN usuario u
            ON u.id_usuario = f.id_usuario
        INNER JOIN orgao_responsavel o
            ON o.id_fiscal = f.id_usuario
        INNER JOIN unidade_de_prestacao_de_servico ups
            ON ups.id_orgao = o.id_orgao
        WHERE f.situacao = 'Ativo'
    """

    parametros = {}

    if id_unidade:
        sql += " AND ups.id_unidade = :id_unidade"
        parametros["id_unidade"] = id_unidade

    sql += " ORDER BY f.matricula"

    with engine.connect() as conexao:
        resultado = conexao.execute(text(sql), parametros)
        return [dict(linha._mapping) for linha in resultado]


def listar_unidades():
    sql = """
        SELECT
            id_unidade,
            nome,
            id_orgao
        FROM unidade_de_prestacao_de_servico
        ORDER BY nome
    """

    with engine.connect() as conexao:
        resultado = conexao.execute(text(sql))
        return [dict(linha._mapping) for linha in resultado]


def listar_denuncias():
    sql = """
        SELECT
            id_denuncia,
            protocolo,
            titulo,
            status
        FROM denuncia
        ORDER BY id_denuncia DESC
    """

    with engine.connect() as conexao:
        resultado = conexao.execute(text(sql))
        return [dict(linha._mapping) for linha in resultado]


def cadastrar_vistoria(dados, id_denuncia=None):
    sql_vistoria = """
        INSERT INTO vistoria (
            data_e_hora_agendada,
            tipo,
            status,
            id_fiscal,
            id_unidade
        )
        VALUES (
            :data_e_hora_agendada,
            :tipo,
            :status,
            :id_fiscal,
            :id_unidade
        )
        RETURNING id_vistoria
    """

    sql_denuncia = """
        INSERT INTO vistoria_denuncia (
            id_vistoria,
            id_denuncia
        )
        VALUES (
            :id_vistoria,
            :id_denuncia
        )
    """

    with engine.begin() as conexao:
        resultado = conexao.execute(text(sql_vistoria), dados)
        id_vistoria = resultado.scalar()

        if id_denuncia:
            conexao.execute(
                text(sql_denuncia),
                {
                    "id_vistoria": id_vistoria,
                    "id_denuncia": id_denuncia
                }
            )

        return id_vistoria


def verificar_conflito_horario(id_fiscal, data_hora, id_vistoria=None):
    sql = """
        SELECT EXISTS (
            SELECT 1
            FROM vistoria
            WHERE id_fiscal = :id_fiscal
              AND data_e_hora_agendada = :data_hora
              AND status = 'Agendada'
    """

    parametros = {
        "id_fiscal": id_fiscal,
        "data_hora": data_hora
    }

    if id_vistoria is not None:
        sql += " AND id_vistoria != :id_vistoria"
        parametros["id_vistoria"] = id_vistoria

    sql += ")"

    with engine.connect() as conexao:
        resultado = conexao.execute(text(sql), parametros)
        return resultado.scalar()


def buscar_vistoria(id_vistoria):
    sql = """
        SELECT
            v.id_vistoria,
            v.data_e_hora_agendada,
            v.tipo,
            v.status,
            v.id_fiscal,
            v.id_unidade,
            (
                SELECT vd.id_denuncia
                FROM vistoria_denuncia vd
                WHERE vd.id_vistoria = v.id_vistoria
                ORDER BY vd.id_denuncia
                LIMIT 1
            ) AS id_denuncia
        FROM vistoria v
        WHERE v.id_vistoria = :id_vistoria
    """

    with engine.connect() as conexao:
        resultado = conexao.execute(
            text(sql),
            {"id_vistoria": id_vistoria}
        ).mappings().first()

        return dict(resultado) if resultado else None


def reagendar_vistoria(id_vistoria, dados, id_denuncia=None):
    sql_atualizar = """
        UPDATE vistoria
        SET
            data_e_hora_agendada = :data_e_hora_agendada,
            tipo = :tipo,
            status = :status,
            id_fiscal = :id_fiscal,
            id_unidade = :id_unidade
        WHERE id_vistoria = :id_vistoria
    """

    sql_buscar_denuncias = """
        SELECT id_denuncia
        FROM vistoria_denuncia
        WHERE id_vistoria = :id_vistoria
        ORDER BY id_denuncia
    """

    with engine.begin() as conexao:
        conexao.execute(
            text(sql_atualizar),
            {
                **dados,
                "id_vistoria": id_vistoria
            }
        )

        resultado = conexao.execute(
            text(sql_buscar_denuncias),
            {"id_vistoria": id_vistoria}
        )

        denuncias_existentes = [
            linha.id_denuncia for linha in resultado
        ]

        if id_denuncia:
            if id_denuncia in denuncias_existentes:
                conexao.execute(
                    text("""
                        DELETE FROM vistoria_denuncia
                        WHERE id_vistoria = :id_vistoria
                          AND id_denuncia != :id_denuncia
                    """),
                    {
                        "id_vistoria": id_vistoria,
                        "id_denuncia": id_denuncia
                    }
                )

            elif denuncias_existentes:
                conexao.execute(
                    text("""
                        UPDATE vistoria_denuncia
                        SET id_denuncia = :id_denuncia
                        WHERE id_vistoria = :id_vistoria
                          AND id_denuncia = :id_denuncia_antiga
                    """),
                    {
                        "id_vistoria": id_vistoria,
                        "id_denuncia": id_denuncia,
                        "id_denuncia_antiga": denuncias_existentes[0]
                    }
                )

                conexao.execute(
                    text("""
                        DELETE FROM vistoria_denuncia
                        WHERE id_vistoria = :id_vistoria
                          AND id_denuncia != :id_denuncia
                    """),
                    {
                        "id_vistoria": id_vistoria,
                        "id_denuncia": id_denuncia
                    }
                )

            else:
                conexao.execute(
                    text("""
                        INSERT INTO vistoria_denuncia (
                            id_vistoria,
                            id_denuncia
                        )
                        VALUES (
                            :id_vistoria,
                            :id_denuncia
                        )
                    """),
                    {
                        "id_vistoria": id_vistoria,
                        "id_denuncia": id_denuncia
                    }
                )

        elif denuncias_existentes:
            conexao.execute(
                text("""
                    DELETE FROM vistoria_denuncia
                    WHERE id_vistoria = :id_vistoria
                """),
                {"id_vistoria": id_vistoria}
            )


def cancelar_vistoria(id_vistoria):
    sql = """
        UPDATE vistoria
        SET status = 'Cancelada'
        WHERE id_vistoria = :id_vistoria
          AND status = 'Agendada'
    """

    with engine.begin() as conexao:
        resultado = conexao.execute(
            text(sql),
            {"id_vistoria": id_vistoria}
        )

        return resultado.rowcount > 0


def listar_vistorias():
    sql = """
        SELECT
            v.id_vistoria,
            v.data_e_hora_agendada,
            v.tipo,
            v.status,
            ups.nome AS unidade,
            us.nome_completo AS fiscal,
            f.matricula,
            (
                SELECT STRING_AGG(DISTINCT d.protocolo, ', ')
                FROM vistoria_denuncia vd
                INNER JOIN denuncia d
                    ON d.id_denuncia = vd.id_denuncia
                WHERE vd.id_vistoria = v.id_vistoria
            ) AS protocolos
        FROM vistoria v
        INNER JOIN unidade_de_prestacao_de_servico ups
            ON ups.id_unidade = v.id_unidade
        INNER JOIN fiscal f
            ON f.id_usuario = v.id_fiscal
        INNER JOIN usuario us
            ON us.id_usuario = f.id_usuario
        ORDER BY v.data_e_hora_agendada DESC
    """

    with engine.connect() as conexao:
        resultado = conexao.execute(text(sql))
        return [dict(linha._mapping) for linha in resultado]


def listar_vistorias_pendentes_avaliacao():
    sql = """
        SELECT
            v.id_vistoria,
            v.data_e_hora_agendada,
            ups.nome AS unidade,
            us.nome_completo AS fiscal,
            f.matricula
        FROM vistoria v
        INNER JOIN unidade_de_prestacao_de_servico ups
            ON ups.id_unidade = v.id_unidade
        INNER JOIN fiscal f
            ON f.id_usuario = v.id_fiscal
        INNER JOIN usuario us
            ON us.id_usuario = f.id_usuario
        WHERE v.status = 'Agendada'
        ORDER BY v.data_e_hora_agendada
    """

    with engine.connect() as conexao:
        resultado = conexao.execute(text(sql))
        return [dict(linha._mapping) for linha in resultado]


def listar_criterios_vistoria(id_vistoria):
    sql = """
        SELECT
            c.id_criterio,
            c.descricao,
            c.peso,
            c.base_normativa,
            a.resultado,
            a.observacao,
            ups.nome AS unidade
        FROM vistoria v
        INNER JOIN unidade_de_prestacao_de_servico ups
            ON ups.id_unidade = v.id_unidade
        INNER JOIN orgao_responsavel o
            ON o.id_orgao = ups.id_orgao
        INNER JOIN criterio c
            ON c.id_categoria = o.id_categoria
        LEFT JOIN avalia a
            ON a.id_criterio = c.id_criterio
            AND a.id_vistoria = v.id_vistoria
        WHERE v.id_vistoria = :id_vistoria
          AND c.situacao = 'Ativo'
        ORDER BY c.id_criterio
    """

    with engine.connect() as conexao:
        resultado = conexao.execute(
            text(sql),
            {"id_vistoria": id_vistoria}
        )
        return [dict(linha._mapping) for linha in resultado]


def registrar_avaliacoes(id_vistoria, avaliacoes):
    sql = """
        INSERT INTO avalia (
            id_criterio,
            id_vistoria,
            resultado,
            observacao
        )
        VALUES (
            :id_criterio,
            :id_vistoria,
            :resultado,
            :observacao
        )
        ON CONFLICT (id_criterio, id_vistoria)
        DO UPDATE SET
            resultado = EXCLUDED.resultado,
            observacao = EXCLUDED.observacao
    """

    sql_finalizar = """
        UPDATE vistoria
        SET status = 'Realizada'
        WHERE id_vistoria = :id_vistoria
          AND status = 'Agendada'
    """

    with engine.begin() as conexao:
        for avaliacao in avaliacoes:
            conexao.execute(
                text(sql),
                {
                    "id_criterio": avaliacao["id_criterio"],
                    "id_vistoria": id_vistoria,
                    "resultado": avaliacao["resultado"],
                    "observacao": avaliacao["observacao"] or None
                }
            )

        resultado = conexao.execute(
            text(sql_finalizar),
            {"id_vistoria": id_vistoria}
        )

        return resultado.rowcount > 0