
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
        erros.append(
            "Vistorias do tipo Por Denúncia exigem uma denúncia vinculada."
        )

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


def verificar_conflito(id_fiscal, data_agendada, id_vistoria=None):
    return vistoria_repository.verificar_conflito_horario(
        id_fiscal,
        data_agendada,
        id_vistoria
    )


def cadastrar_vistoria(dados):
    erros = validar_agendamento(dados)

    if erros:
        return False, erros

    try:
        data_agendada = datetime.fromisoformat(
            dados["data_e_hora_agendada"]
        )

        id_fiscal = int(dados["id_fiscal"])

        conflito = verificar_conflito(
            id_fiscal,
            data_agendada
        )

        if conflito:
            return False, [
                "Este fiscal já possui uma vistoria agendada nesse horário."
            ]

        id_denuncia = (
            int(dados["id_denuncia"])
            if dados.get("id_denuncia")
            else None
        )

        id_vistoria = vistoria_repository.cadastrar_vistoria(
            {
                "data_e_hora_agendada": data_agendada,
                "tipo": dados["tipo"],
                "status": dados["status"],
                "id_fiscal": id_fiscal,
                "id_unidade": int(dados["id_unidade"])
            },
            id_denuncia
        )

        return True, id_vistoria

    except Exception as erro:
        return False, [str(erro)]


def buscar_vistoria(id_vistoria):
    return vistoria_repository.buscar_vistoria(id_vistoria)


def reagendar_vistoria(id_vistoria, dados):
    vistoria_atual = buscar_vistoria(id_vistoria)

    if not vistoria_atual:
        return False, ["Vistoria não encontrada."]

    if vistoria_atual["status"] != "Agendada":
        return False, [
            "Somente vistorias com status Agendada podem ser reagendadas."
        ]

    erros = validar_agendamento(dados)

    if erros:
        return False, erros

    try:
        data_agendada = datetime.fromisoformat(
            dados["data_e_hora_agendada"]
        )

        id_fiscal = int(dados["id_fiscal"])

        conflito = verificar_conflito(
            id_fiscal,
            data_agendada,
            id_vistoria
        )

        if conflito:
            return False, [
                "Este fiscal já possui uma vistoria agendada nesse horário."
            ]

        id_denuncia = (
            int(dados["id_denuncia"])
            if dados.get("id_denuncia")
            else None
        )

        vistoria_repository.reagendar_vistoria(
            id_vistoria,
            {
                "data_e_hora_agendada": data_agendada,
                "tipo": dados["tipo"],
                "status": dados["status"],
                "id_fiscal": id_fiscal,
                "id_unidade": int(dados["id_unidade"])
            },
            id_denuncia
        )

        return True, id_vistoria

    except Exception as erro:
        return False, [str(erro)]


def cancelar_vistoria(id_vistoria):
    vistoria = buscar_vistoria(id_vistoria)

    if not vistoria:
        return False, "Vistoria não encontrada."

    if vistoria["status"] != "Agendada":
        return False, "Somente vistorias agendadas podem ser canceladas."

    try:
        sucesso = vistoria_repository.cancelar_vistoria(id_vistoria)

        if sucesso:
            return True, "Vistoria cancelada com sucesso!"

        return False, "Não foi possível cancelar a vistoria."

    except Exception as erro:
        return False, str(erro)


def listar_vistorias():
    return vistoria_repository.listar_vistorias()


def listar_vistorias_pendentes_avaliacao():
    return vistoria_repository.listar_vistorias_pendentes_avaliacao()


def listar_criterios_vistoria(id_vistoria):
    vistoria = buscar_vistoria(id_vistoria)

    if not vistoria:
        return None, ["Vistoria não encontrada."]

    if vistoria["status"] != "Agendada":
        return None, [
            "Somente vistorias agendadas podem receber avaliações."
        ]

    criterios = vistoria_repository.listar_criterios_vistoria(id_vistoria)

    if not criterios:
        return None, [
            "Não existem critérios ativos para a categoria desta unidade."
        ]

    return criterios, []


def registrar_avaliacoes(id_vistoria, dados):
    vistoria = buscar_vistoria(id_vistoria)

    if not vistoria:
        return False, ["Vistoria não encontrada."]

    if vistoria["status"] != "Agendada":
        return False, [
            "Somente vistorias agendadas podem receber avaliações."
        ]

    criterios, erros = listar_criterios_vistoria(id_vistoria)

    if erros:
        return False, erros

    avaliacoes = []

    for criterio in criterios:
        id_criterio = str(criterio["id_criterio"])
        resultado = dados.get(f"resultado_{id_criterio}", "").strip()
        observacao = dados.get(f"observacao_{id_criterio}", "").strip()

        if resultado not in [
            "Conforme",
            "Não Conforme",
            "Não Aplicável"
        ]:
            erros.append(
                f"Selecione um resultado para o critério: {criterio['descricao']}."
            )
            continue

        if resultado == "Não Conforme" and not observacao:
            erros.append(
                f"Informe uma observação para o critério: {criterio['descricao']}."
            )

        avaliacoes.append({
            "id_criterio": criterio["id_criterio"],
            "resultado": resultado,
            "observacao": observacao
        })

    if erros:
        return False, erros

    try:
        sucesso = vistoria_repository.registrar_avaliacoes(
            id_vistoria,
            avaliacoes
        )

        if sucesso:
            return True, "Avaliações registradas e vistoria concluída com sucesso!"

        return False, ["Não foi possível concluir a vistoria."]

    except Exception as erro:
        return False, [str(erro)]
