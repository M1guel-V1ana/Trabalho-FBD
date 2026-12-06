from datetime import date
from repositories import nao_conformidade_repository


GRAVIDADES = ["Leve", "Moderada", "Grave", "Gravíssima"]

SITUACOES = ["Aberta", "Em Correção", "Corrigida"]


def listar_nao_conformidades():
    return nao_conformidade_repository.listar_nao_conformidades()


def listar_avaliacoes_nao_conformes():
    return nao_conformidade_repository.listar_avaliacoes_nao_conformes()


def cadastrar_nao_conformidade(dados):
    erros = []

    descricao = dados.get("descricao", "").strip()
    gravidade = dados.get("gravidade", "")
    data_registro = dados.get("data", "")
    avaliacao = dados.get("avaliacao", "")

    if not descricao:
        erros.append("A descrição é obrigatória.")

    if gravidade not in GRAVIDADES:
        erros.append("Selecione uma gravidade válida.")

    try:
        data_convertida = date.fromisoformat(data_registro)

        if data_convertida > date.today():
            erros.append("A data não pode ser futura.")

    except (ValueError, TypeError):
        erros.append("Informe uma data válida.")
        data_convertida = None

    try:
        id_vistoria, id_criterio = avaliacao.split("|")
        id_vistoria = int(id_vistoria)
        id_criterio = int(id_criterio)

    except (ValueError, TypeError):
        erros.append("Selecione uma avaliação válida.")

    if erros:
        return False, erros

    dados_validos = {
        "descricao": descricao,
        "gravidade": gravidade,
        "data": data_convertida,
        "id_vistoria": id_vistoria,
        "id_criterio": id_criterio
    }

    try:
        nao_conformidade_repository.cadastrar_nao_conformidade(dados_validos)
        return True, "Não conformidade cadastrada com sucesso."

    except Exception as erro:
        print("ERRO AO CADASTRAR NÃO CONFORMIDADE:", repr(erro))
        return False, ["Não foi possível cadastrar a não conformidade."]


def atualizar_situacao(id_conformidade, situacao):
    if situacao not in SITUACOES:
        return False, "Selecione uma situação válida."

    try:
        atualizado = nao_conformidade_repository.atualizar_situacao(
            id_conformidade,
            situacao
        )

        if not atualizado:
            return False, "Não conformidade não encontrada."

        return True, "Situação atualizada com sucesso."

    except Exception:
        return False, "Não foi possível atualizar a situação."