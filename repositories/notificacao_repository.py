
from sqlalchemy import text
from database import engine


def listar_notificacoes():
    sql = text("""
        SELECT
            n.id_notificacao,
            n.data,
            n.prazo,
            n.descricao,
            n.status,
            n.id_acao,
            n.id_sancao,
            n.id_orgao,
            ac.descricao AS acao,
            s.tipo AS sancao,
            s.valor_multa,
            o.sigla AS orgao,
            STRING_AGG(nc.descricao, ', ') AS nao_conformidades
        FROM notificacao n
        INNER JOIN acao_corretiva ac
            ON ac.id_acao = n.id_acao
        INNER JOIN sancao s
            ON s.id_sancao = n.id_sancao
        LEFT JOIN orgao_responsavel o
            ON o.id_orgao = n.id_orgao
        INNER JOIN contempla c
            ON c.id_notificacao = n.id_notificacao
        INNER JOIN nao_conformidade nc
            ON nc.id_conformidade = c.id_conformidade
        GROUP BY
            n.id_notificacao,
            ac.descricao,
            s.tipo,
            s.valor_multa,
            o.sigla
        ORDER BY n.data DESC, n.id_notificacao DESC
    """)

    with engine.connect() as conexao:
        resultado = conexao.execute(sql)
        return [dict(linha) for linha in resultado.mappings().all()]


def listar_acoes_corretivas():
    sql = text("""
        SELECT id_acao, descricao, responsavel, situacao
        FROM acao_corretiva
        ORDER BY id_acao
    """)

    with engine.connect() as conexao:
        resultado = conexao.execute(sql)
        return [dict(linha) for linha in resultado.mappings().all()]


def listar_sancoes():
    sql = text("""
        SELECT id_sancao, tipo, valor_multa, situacao
        FROM sancao
        ORDER BY id_sancao
    """)

    with engine.connect() as conexao:
        resultado = conexao.execute(sql)
        return [dict(linha) for linha in resultado.mappings().all()]


def listar_orgaos():
    sql = text("""
        SELECT id_orgao, sigla
        FROM orgao_responsavel
        ORDER BY id_orgao
    """)

    with engine.connect() as conexao:
        resultado = conexao.execute(sql)
        return [dict(linha) for linha in resultado.mappings().all()]


def listar_nao_conformidades():
    sql = text("""
        SELECT id_conformidade, descricao, gravidade, situacao
        FROM nao_conformidade
        ORDER BY id_conformidade
    """)

    with engine.connect() as conexao:
        resultado = conexao.execute(sql)
        return [dict(linha) for linha in resultado.mappings().all()]


def cadastrar_notificacao(dados):
    sql_notificacao = text("""
        INSERT INTO notificacao (
            data,
            prazo,
            descricao,
            status,
            id_acao,
            id_sancao,
            id_orgao
        )
        VALUES (
            :data,
            :prazo,
            :descricao,
            'Emitida',
            :id_acao,
            :id_sancao,
            :id_orgao
        )
        RETURNING id_notificacao
    """)

    sql_contempla = text("""
        INSERT INTO contempla (
            id_notificacao,
            id_conformidade
        )
        VALUES (
            :id_notificacao,
            :id_conformidade
        )
    """)

    with engine.begin() as conexao:
        resultado = conexao.execute(sql_notificacao, dados)
        id_notificacao = resultado.scalar_one()

        conexao.execute(
            sql_contempla,
            {
                "id_notificacao": id_notificacao,
                "id_conformidade": dados["id_conformidade"]
            }
        )

        return id_notificacao


def atualizar_status(id_notificacao, status):
    sql = text("""
        UPDATE notificacao
        SET status = :status
        WHERE id_notificacao = :id_notificacao
    """)

    with engine.begin() as conexao:
        resultado = conexao.execute(
            sql,
            {
                "id_notificacao": id_notificacao,
                "status": status
            }
        )

        return resultado.rowcount > 0
