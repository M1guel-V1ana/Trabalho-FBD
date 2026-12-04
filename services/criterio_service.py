
from repositories import criterio_repository


def listar_criterios(busca="", categoria=None, situacao=None):
    return criterio_repository.listar_todos(
        busca=busca,
        categoria=categoria,
        situacao=situacao
    )


def listar_categorias():
    return criterio_repository.listar_categorias()


def buscar_criterio(id_criterio):
    return criterio_repository.buscar_por_id(id_criterio)


def validar_dados(dados):
    if not dados["descricao"]:
        return "A descrição do critério é obrigatória."

    if not dados["base_normativa"]:
        return "A base normativa é obrigatória."

    if not dados["id_categoria"]:
        return "Selecione uma categoria."

    if not dados["peso"].isdigit():
        return "O peso deve ser um número inteiro."

    peso = int(dados["peso"])

    if peso < 1 or peso > 5:
        return "O peso deve estar entre 1 e 5."

    if dados["situacao"] not in ("Ativo", "Inativo"):
        return "Situação inválida."

    categorias = criterio_repository.listar_categorias()

    if not any(
        c["id_categoria"] == int(dados["id_categoria"])
        for c in categorias
    ):
        return "A categoria selecionada não existe ou está inativa."

    return None


def cadastrar_criterio(dados):
    erro = validar_dados(dados)

    if erro:
        return False, erro

    duplicado = criterio_repository.existe_duplicado(
        descricao=dados["descricao"],
        id_categoria=int(dados["id_categoria"])
    )

    if duplicado:
        return False, "Já existe um critério com essa descrição nesta categoria."

    dados["peso"] = int(dados["peso"])
    dados["id_categoria"] = int(dados["id_categoria"])

    criterio_repository.cadastrar(dados)

    return True, None


def atualizar_criterio(id_criterio, dados):
    criterio = criterio_repository.buscar_por_id(id_criterio)

    if not criterio:
        return False, "Critério não encontrado."

    erro = validar_dados(dados)

    if erro:
        return False, erro

    duplicado = criterio_repository.existe_duplicado(
        descricao=dados["descricao"],
        id_categoria=int(dados["id_categoria"]),
        ignorar_id=id_criterio
    )

    if duplicado:
        return False, "Já existe um critério com essa descrição nesta categoria."

    dados["peso"] = int(dados["peso"])
    dados["id_categoria"] = int(dados["id_categoria"])

    criterio_repository.atualizar(id_criterio, dados)

    return True, None


def inativar_criterio(id_criterio):
    if not criterio_repository.buscar_por_id(id_criterio):
        return False

    return criterio_repository.inativar(id_criterio)


def excluir_criterio(id_criterio):
    if not criterio_repository.buscar_por_id(id_criterio):
        return False, "Critério não encontrado."

    if criterio_repository.esta_utilizado(id_criterio):
        criterio_repository.inativar(id_criterio)
        return False, "O critério já foi utilizado e foi inativado em vez de excluído."

    sucesso = criterio_repository.excluir(id_criterio)

    return sucesso, None
