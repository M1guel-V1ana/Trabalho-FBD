from sqlalchemy import text
from database import engine


def listar_nao_conformidades():
    sql = text("""
        SELECT
            nc.id_conformidade,
            nc.descricao,
            nc.gravidade,
            nc.data,
            nc.situacao,
            nc.id_vistoria,
            nc.id_criterio,
            c.descricao AS criterio
        FROM nao_conformidade nc
        LEFT JOIN criterio c
            ON c.id_criterio = nc.id_criterio
        ORDER BY nc.data DESC, nc.id_conformidade DESC
    """)

    with engine.connect() as conexao:
        resultado = conexao.execute(sql)
        return [dict(linha) for linha in resultado.mappings().all()]


def listar_avaliacoes_nao_conformes():
    sql = text("""
        SELECT
            a.id_vistoria,
            a.id_criterio,
            c.descricao AS criterio,
            v.data_e_hora_agendada,
            ups.nome AS unidade,
            a.observacao
        FROM avalia a
        INNER JOIN criterio c
            ON c.id_criterio = a.id_criterio
        INNER JOIN vistoria v
            ON v.id_vistoria = a.id_vistoria
        INNER JOIN unidade_de_prestacao_de_servico ups
            ON ups.id_unidade = v.id_unidade
        WHERE a.resultado = 'Não Conforme'
          AND v.status = 'Realizada'
        ORDER BY v.data_e_hora_agendada DESC
    """)

    with engine.connect() as conexao:
        resultado = conexao.execute(sql)
        return [dict(linha) for linha in resultado.mappings().all()]


def cadastrar_nao_conformidade(dados):
    sql = text("""
        INSERT INTO nao_conformidade (
            descricao,
            gravidade,
            data,
            situacao,
            id_vistoria,
            id_criterio
        )
        VALUES (
            :descricao,
            :gravidade,
            :data,
            'Aberta',
            :id_vistoria,
            :id_criterio
        )
        RETURNING id_conformidade
    """)

    with engine.begin() as conexao:
        resultado = conexao.execute(sql, dados)
        return resultado.scalar_one()


def atualizar_situacao(id_conformidade, situacao):
    sql = text("""
        UPDATE nao_conformidade
        SET situacao = :situacao
        WHERE id_conformidade = :id_conformidade
    """)

    with engine.begin() as conexao:
        resultado = conexao.execute(sql, {
            "id_conformidade": id_conformidade,
            "situacao": situacao
        })

        return resultado.rowcount > 0