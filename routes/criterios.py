
from flask import Blueprint, render_template, request, redirect, url_for
from services import criterio_service

criterios_bp = Blueprint("criterios", __name__, url_prefix="/criterios")


# LISTAR E FILTRAR
@criterios_bp.route("/")
def listar():
    busca = request.args.get("busca", "").strip()
    categoria = request.args.get("categoria", "").strip()
    situacao = request.args.get("situacao", "").strip()

    try:
        categoria_id = int(categoria) if categoria else None
    except ValueError:
        categoria_id = None

    criterios = criterio_service.listar_criterios(
        busca=busca,
        categoria=categoria_id,
        situacao=situacao or None
    )

    categorias = criterio_service.listar_categorias()

    return render_template(
        "criterios/index.html",
        criterios=criterios,
        categorias=categorias,
        busca=busca,
        categoria_selecionada=categoria,
        situacao_selecionada=situacao
    )


# ABRIR FORMULÁRIO DE CADASTRO
@criterios_bp.route("/novo")
def novo():
    categorias = criterio_service.listar_categorias()

    return render_template(
        "criterios/formulario.html",
        categorias=categorias
    )


# CADASTRAR
@criterios_bp.route("/salvar", methods=["POST"])
def salvar():
    dados = {
        "descricao": request.form.get("descricao", "").strip(),
        "base_normativa": request.form.get("base_normativa", "").strip(),
        "peso": request.form.get("peso", "").strip(),
        "situacao": request.form.get("situacao", "").strip(),
        "id_categoria": request.form.get("categoria", "").strip()
    }

    sucesso, erro = criterio_service.cadastrar_criterio(dados)

    if not sucesso:
        categorias = criterio_service.listar_categorias()

        return render_template(
            "criterios/formulario.html",
            categorias=categorias,
            erro=erro,
            dados=dados
        )

    return redirect(url_for("criterios.listar"))


# ABRIR FORMULÁRIO DE EDIÇÃO
@criterios_bp.route("/editar/<int:id>")
def editar(id):
    criterio = criterio_service.buscar_criterio(id)

    if criterio is None:
        return redirect(url_for("criterios.listar"))

    categorias = criterio_service.listar_categorias()

    return render_template(
        "criterios/formulario.html",
        criterio=criterio,
        categorias=categorias
    )


# ATUALIZAR
@criterios_bp.route("/atualizar/<int:id>", methods=["POST"])
def atualizar(id):
    dados = {
        "descricao": request.form.get("descricao", "").strip(),
        "base_normativa": request.form.get("base_normativa", "").strip(),
        "peso": request.form.get("peso", "").strip(),
        "situacao": request.form.get("situacao", "").strip(),
        "id_categoria": request.form.get("categoria", "").strip()
    }

    sucesso, erro = criterio_service.atualizar_criterio(id, dados)

    if not sucesso:
        criterio = criterio_service.buscar_criterio(id)
        categorias = criterio_service.listar_categorias()

        if criterio is None:
            return redirect(url_for("criterios.listar"))

        return render_template(
            "criterios/formulario.html",
            criterio={**criterio, **dados},
            categorias=categorias,
            erro=erro,
            dados=dados
        )

    return redirect(url_for("criterios.listar"))


# INATIVAR
@criterios_bp.route("/inativar/<int:id>", methods=["POST"])
def inativar(id):
    criterio_service.inativar_criterio(id)

    return redirect(url_for("criterios.listar"))


# EXCLUIR
@criterios_bp.route("/excluir/<int:id>", methods=["POST"])
def excluir(id):
    criterio_service.excluir_criterio(id)

    return redirect(url_for("criterios.listar"))
