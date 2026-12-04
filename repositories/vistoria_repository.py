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