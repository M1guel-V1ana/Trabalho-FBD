from flask import Blueprint, render_template, request, redirect, url_for, flash
from services import vistoria_service

vistorias_bp = Blueprint(
    "vistorias",
    __name__,
    url_prefix="/vistorias"
)


@vistorias_bp.route("/")
def listar():
    vistorias = vistoria_service.listar_vistorias()

    return render_template(
        "vistorias/index.html",
        vistorias=vistorias
    )


@vistorias_bp.route("/nova", methods=["GET", "POST"])
def nova():
    if request.method == "POST":
        sucesso, resultado = vistoria_service.cadastrar_vistoria(
            request.form
        )

        if sucesso:
            flash("Vistoria agendada com sucesso!", "success")
            return redirect(url_for("vistorias.listar"))

        dados_formulario = vistoria_service.listar_dados_formulario(
            request.form.get("id_unidade")
        )

        return render_template(
            "vistorias/formulario.html",
            **dados_formulario,
            erros=resultado,
            dados=request.form
        )

    dados_formulario = vistoria_service.listar_dados_formulario()

    return render_template(
        "vistorias/formulario.html",
        **dados_formulario,
        erros=[],
        dados={}
    )


@vistorias_bp.route("/reagendar/<int:id_vistoria>", methods=["GET", "POST"])
def reagendar(id_vistoria):
    if request.method == "POST":
        sucesso, resultado = vistoria_service.reagendar_vistoria(
            id_vistoria,
            request.form
        )

        if sucesso:
            flash("Vistoria reagendada com sucesso!", "success")
            return redirect(url_for("vistorias.listar"))

        dados_formulario = vistoria_service.listar_dados_formulario(
            request.form.get("id_unidade")
        )

        return render_template(
            "vistorias/formulario.html",
            **dados_formulario,
            erros=resultado,
            dados=request.form,
            reagendamento=True,
            id_vistoria=id_vistoria
        )

    dados = vistoria_service.buscar_vistoria(id_vistoria)

    if not dados:
        flash("Vistoria não encontrada.", "danger")
        return redirect(url_for("vistorias.listar"))

    dados_formulario = vistoria_service.listar_dados_formulario(
        dados["id_unidade"]
    )

    return render_template(
        "vistorias/formulario.html",
        **dados_formulario,
        erros=[],
        dados=dados,
        reagendamento=True,
        id_vistoria=id_vistoria
    )


@vistorias_bp.route("/cancelar/<int:id_vistoria>", methods=["POST"])
def cancelar(id_vistoria):
    sucesso, mensagem = vistoria_service.cancelar_vistoria(id_vistoria)

    if sucesso:
        flash(mensagem, "success")
    else:
        flash(mensagem, "danger")

    return redirect(url_for("vistorias.listar"))


@vistorias_bp.route("/avaliacoes")
def listar_avaliacoes():
    vistorias = vistoria_service.listar_vistorias_pendentes_avaliacao()

    return render_template(
        "vistorias/avaliacoes.html",
        vistorias=vistorias
    )


@vistorias_bp.route("/avaliar/<int:id_vistoria>", methods=["GET", "POST"])
def avaliar(id_vistoria):
    dados_avaliacao = {}

    if request.method == "POST":
        dados_avaliacao = request.form.to_dict()

        sucesso, resultado = vistoria_service.registrar_avaliacoes(
            id_vistoria,
            request.form
        )

        if sucesso:
            flash(resultado, "success")
            return redirect(url_for("vistorias.listar"))

        flash(" ".join(resultado), "danger")

    criterios, erros = vistoria_service.listar_criterios_vistoria(
        id_vistoria
    )

    if erros:
        flash(" ".join(erros), "danger")
        return redirect(url_for("vistorias.listar"))

    vistoria = vistoria_service.buscar_vistoria(id_vistoria)

    return render_template(
        "vistorias/avaliar.html",
        vistoria=vistoria,
        criterios=criterios,
        dados_avaliacao=dados_avaliacao
    )