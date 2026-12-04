from datetime import datetime
from repositories import vistoria_repository


def listar_dados_formulario(id_unidade=None):
    return {
        "fiscais": vistoria_repository.listar_fiscais(id_unidade),
        "unidades": vistoria_repository.listar_unidades(),
        "denuncias": vistoria_repository.listar_denuncias()
    }


def validar_agendamento(dados):
    erros = []

    id_unidade = dados.get("id_unidade")
    id_fiscal = dados.get("id_fiscal")
    id_denuncia = dados.get("id_denuncia")
    data_hora = dados.get("data_e_hora_agendada")
    tipo = dados.get("tipo")
    status = dados.get("status")

    if not id_unidade:
        erros.append("Selecione uma unidade.")

    if not id_fiscal:
        erros.append("Selecione um fiscal.")

    if not data_hora:
        erros.append("Informe a data e hora.")

    if not tipo:
        erros.append("Selecione o tipo de vistoria.")

    if not status:
        erros.append("Selecione o status.")

    if tipo == "Por Denúncia" and not id_denuncia:
        erros.append("Vistorias do tipo Por Denúncia exigem uma denúncia vinculada.")

    if data_hora:
        try:
            data_agendada = datetime.fromisoformat(data_hora)

            if data_agendada < datetime.now():
                erros.append("A data da vistoria não pode ser passada.")

        except ValueError:
            erros.append("Data e hora inválidas.")

    if tipo not in ["Rotina", "Por Denúncia", "Retorno"]:
        erros.append("Tipo de vistoria inválido.")

    if status not in ["Agendada", "Realizada", "Cancelada"]:
        erros.append("Status de vistoria inválido.")

    return erros