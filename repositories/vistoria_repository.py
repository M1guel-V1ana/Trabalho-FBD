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


def verificar_conflito_horario(id_fiscal, data_hora):
    sql = """
        SELECT EXISTS (
            SELECT 1
            FROM vistoria
            WHERE id_fiscal = :id_fiscal
              AND data_e_hora_agendada = :data_hora
              AND status = 'Agendada'
        )
    """

    with engine.connect() as conexao:
        resultado = conexao.execute(
            text(sql),
            {
                "id_fiscal": id_fiscal,
                "data_hora": data_hora
            }
        )

        return resultado.scalar()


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