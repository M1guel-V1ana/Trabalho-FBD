
from datetime import date
from repositories import notificacao_repository


STATUS = ["Emitida", "Entregue", "Cancelada"]


def listar_notificacoes():
    return notificacao_repository.listar_notificacoes()


def listar_dados_formulario():
    return {
        "acoes": notificacao_repository.listar_acoes_corretivas(),
        "sancoes": notificacao_repository.listar_sancoes(),
        "orgaos": notificacao_repository.listar_orgaos(),
        "nao_conformidades": notificacao_repository.listar_nao_conformidades()
    }


def cadastrar_notificacao(dados):
    erros = []

    descricao = dados.get("descricao", "").strip()
    data = dados.get("data", "").strip()
    prazo = dados.get("prazo", "").strip()
    id_acao = dados.get("id_acao", "").strip()
    id_sancao = dados.get("id_sancao", "").strip()
    id_orgao = dados.get("id_orgao", "").strip()
    id_conformidade = dados.get("id_conformidade", "").strip()

    if not descricao:
        erros.append("Informe a descrição da notificação.")

    try:
        data = date.fromisoformat(data)
        if data > date.today():
            erros.append("A data da notificação não pode ser futura.")
    except ValueError:
        erros.append("Informe uma data válida.")

    try:
        prazo = int(prazo)
        if prazo <= 0:
            erros.append("O prazo deve ser maior que zero.")
    except ValueError:
        erros.append("Informe um prazo válido.")

    try:
        id_acao = int(id_acao)
        if id_acao <= 0:
            raise ValueError
    except ValueError:
        erros.append("Selecione uma ação corretiva válida.")

    try:
        id_sancao = int(id_sancao)
        if id_sancao <= 0:
            raise ValueError
    except ValueError:
        erros.append("Selecione uma sanção válida.")

    try:
        id_conformidade = int(id_conformidade)
        if id_conformidade <= 0:
            raise ValueError
    except ValueError:
        erros.append("Selecione uma não conformidade válida.")

    if id_orgao:
        try:
            id_orgao = int(id_orgao)
            if id_orgao <= 0:
                raise ValueError
        except ValueError:
            erros.append("Selecione um órgão responsável válido.")
    else:
        id_orgao = None

    if erros:
        return False, erros

    dados_notificacao = {
        "descricao": descricao,
        "data": data,
        "prazo": prazo,
        "id_acao": id_acao,
        "id_sancao": id_sancao,
        "id_orgao": id_orgao,
        "id_conformidade": id_conformidade
    }

    try:
        notificacao_repository.cadastrar_notificacao(dados_notificacao)
        return True, []
    except Exception as erro:
        print("ERRO AO CADASTRAR NOTIFICAÇÃO:", repr(erro))
        return False, ["Não foi possível cadastrar a notificação. Verifique as regras do banco de dados."]


def atualizar_status(id_notificacao, status):
    if status not in STATUS:
        return False, ["Status inválido."]

    try:
        atualizado = notificacao_repository.atualizar_status(
            id_notificacao,
            status
        )

        if not atualizado:
            return False, ["Notificação não encontrada."]

        return True, []

    except Exception as erro:
        print("ERRO AO ATUALIZAR NOTIFICAÇÃO:", repr(erro))
        return False, ["Não foi possível atualizar o status da notificação."]
