from flask import Blueprint, render_template, request, redirect, url_for, flash
from services import nao_conformidade_service

nao_conformidades_bp = Blueprint(
    "nao_conformidades",
    __name__,
    url_prefix="/nao-conformidades"
)


@nao_conformidades_bp.route("/")
def listar():
    nao_conformidades = nao_conformidade_service.listar_nao_conformidades()

    return render_template(
        "nao_conformidades/index.html",
        nao_conformidades=nao_conformidades
    )


@nao_conformidades_bp.route("/nova", methods=["GET", "POST"])
def nova():
    if request.method == "POST":
        sucesso, resultado = nao_conformidade_service.cadastrar_nao_conformidade(
            request.form
        )

        if sucesso:
            flash(resultado, "success")
            return redirect(url_for("nao_conformidades.listar"))

        flash(" ".join(resultado), "danger")

    avaliacoes = nao_conformidade_service.listar_avaliacoes_nao_conformes()

    return render_template(
        "nao_conformidades/formulario.html",
        avaliacoes=avaliacoes
    )


@nao_conformidades_bp.route("/atualizar-situacao/<int:id_conformidade>", methods=["POST"])
def atualizar_situacao(id_conformidade):
    situacao = request.form.get("situacao")

    sucesso, resultado = nao_conformidade_service.atualizar_situacao(
        id_conformidade,
        situacao
    )

    flash(resultado, "success" if sucesso else "danger")

    return redirect(url_for("nao_conformidades.listar"))