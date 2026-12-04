
from sqlalchemy import text
from database import engine


# CONSULTA BASE: critério + nome da categoria
CONSULTA_BASE = """
    SELECT
        c.id_criterio AS id,
        c.descricao,
        c.peso,
        c.situacao,
        c.id_categoria,
        c.base_normativa,
        cs.nome AS categoria
    FROM criterio c
    INNER JOIN categoria_de_servico cs
        ON cs.id_categoria = c.id_categoria
"""


# LISTAR TODOS OS CRITÉRIOS
def listar_todos(busca="", categoria=None, situacao=None):
    sql = CONSULTA_BASE + """
        WHERE (
            :busca = ''
            OR c.descricao ILIKE :termo
            OR COALESCE(c.base_normativa, '') ILIKE :termo
            OR cs.nome ILIKE :termo
        )
        AND (:categoria IS NULL OR c.id_categoria = :categoria)
        AND (:situacao IS NULL OR c.situacao = :situacao)
        ORDER BY c.id_criterio
    """

    parametros = {
        "busca": busca,
        "termo": f"%{busca}%",
        "categoria": categoria,
        "situacao": situacao
    }

    with engine.connect() as conexao:
        resultado = conexao.execute(text(sql), parametros)
        return [dict(linha._mapping) for linha in resultado]


# BUSCAR UM CRITÉRIO PELO ID
def buscar_por_id(id_criterio):
    sql = CONSULTA_BASE + """
        WHERE c.id_criterio = :id
    """

    with engine.connect() as conexao:
        resultado = conexao.execute(
            text(sql),
            {"id": id_criterio}
        ).mappings().first()

        return dict(resultado) if resultado else None


# LISTAR CATEGORIAS ATIVAS
def listar_categorias():
    sql = """
        SELECT
            id_categoria,
            nome
        FROM categoria_de_servico
        WHERE situacao = 'Ativa'
        ORDER BY nome
    """

    with engine.connect() as conexao:
        resultado = conexao.execute(text(sql))
        return [dict(linha._mapping) for linha in resultado]


# VERIFICAR SE JÁ EXISTE CRITÉRIO COM A MESMA DESCRIÇÃO
def existe_duplicado(descricao, id_categoria, ignorar_id=None):
    sql = """
        SELECT EXISTS (
            SELECT 1
            FROM criterio
            WHERE id_categoria = :id_categoria
              AND LOWER(BTRIM(descricao)) = LOWER(BTRIM(:descricao))
              AND (
                  :ignorar_id IS NULL
                  OR id_criterio <> :ignorar_id
              )
        )
    """

    with engine.connect() as conexao:
        return conexao.execute(
            text(sql),
            {
                "descricao": descricao,
                "id_categoria": id_categoria,
                "ignorar_id": ignorar_id
            }
        ).scalar()


# CADASTRAR CRITÉRIO
def cadastrar(dados):
    sql = """
        INSERT INTO criterio (
            descricao,
            peso,
            situacao,
            id_categoria,
            base_normativa
        )
        VALUES (
            :descricao,
            :peso,
            :situacao,
            :id_categoria,
            :base_normativa
        )
        RETURNING id_criterio
    """

    with engine.begin() as conexao:
        resultado = conexao.execute(text(sql), dados)
        return resultado.scalar_one()


# ATUALIZAR CRITÉRIO
def atualizar(id_criterio, dados):
    sql = """
        UPDATE criterio
        SET
            descricao = :descricao,
            peso = :peso,
            situacao = :situacao,
            id_categoria = :id_categoria,
            base_normativa = :base_normativa
        WHERE id_criterio = :id
    """

    parametros = {
        **dados,
        "id": id_criterio
    }

    with engine.begin() as conexao:
        resultado = conexao.execute(text(sql), parametros)
        return resultado.rowcount > 0


# VERIFICAR SE O CRITÉRIO JÁ FOI UTILIZADO
def esta_utilizado(id_criterio):
    sql = """
        SELECT EXISTS (
            SELECT 1
            FROM avalia
            WHERE id_criterio = :id
        )
    """

    with engine.connect() as conexao:
        return conexao.execute(
            text(sql),
            {"id": id_criterio}
        ).scalar()


# INATIVAR CRITÉRIO
def inativar(id_criterio):
    sql = """
        UPDATE criterio
        SET situacao = 'Inativo'
        WHERE id_criterio = :id
    """

    with engine.begin() as conexao:
        resultado = conexao.execute(
            text(sql),
            {"id": id_criterio}
        )
        return resultado.rowcount > 0


# EXCLUIR CRITÉRIO
def excluir(id_criterio):
    sql = """
        DELETE FROM criterio c
        WHERE c.id_criterio = :id
          AND NOT EXISTS (
              SELECT 1
              FROM avalia a
              WHERE a.id_criterio = c.id_criterio
          )
    """

    with engine.begin() as conexao:
        resultado = conexao.execute(
            text(sql),
            {"id": id_criterio}
        )
        return resultado.rowcount > 0
