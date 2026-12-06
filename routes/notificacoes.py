
from flask import Blueprint, render_template, request, redirect, url_for, flash
from services import notificacao_service


notificacoes_bp = Blueprint(
    "notificacoes",
    __name__,
    url_prefix="/notificacoes"
)


@notificacoes_bp.route("/")
def listar():
    notificacoes = notificacao_service.listar_notificacoes()

    return render_template(
        "notificacoes/index.html",
        notificacoes=notificacoes,
        status=notificacao_service.STATUS
    )


@notificacoes_bp.route("/nova", methods=["GET", "POST"])
def nova():
    dados_formulario = notificacao_service.listar_dados_formulario()

    if request.method == "POST":
        sucesso, mensagens = notificacao_service.cadastrar_notificacao(
            request.form
        )

        if sucesso:
            flash("Notificação cadastrada com sucesso!", "success")
            return redirect(url_for("notificacoes.listar"))

        for mensagem in mensagens:
            flash(mensagem, "danger")

    return render_template(
        "notificacoes/formulario.html",
        **dados_formulario
    )


@notificacoes_bp.route(
    "/atualizar-status/<int:id_notificacao>",
    methods=["POST"]
)
def atualizar_status(id_notificacao):
    status = request.form.get("status", "")

    sucesso, mensagens = notificacao_service.atualizar_status(
        id_notificacao,
        status
    )

    if sucesso:
        flash("Status da notificação atualizado com sucesso!", "success")
    else:
        for mensagem in mensagens:
            flash(mensagem, "danger")

    return redirect(url_for("notificacoes.listar"))
