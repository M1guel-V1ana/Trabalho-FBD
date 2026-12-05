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