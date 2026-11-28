from flask import Blueprint, render_template, request, redirect, url_for

criterios_bp = Blueprint("criterios", __name__, url_prefix="/criterios")

# Armazenamento temporário
criterios = []


# LISTAR E FILTRAR
@criterios_bp.route("/")
def listar():
    busca = request.args.get("busca", "").strip().lower()
    categoria = request.args.get("categoria", "")
    situacao = request.args.get("situacao", "")

    criterios_filtrados = criterios

    if busca:
        criterios_filtrados = [
            c for c in criterios_filtrados
            if busca in c["descricao"].lower()
            or busca in (c["categoria"] or "").lower()
            or busca in (c["base_normativa"] or "").lower()
        ]

    if categoria:
        criterios_filtrados = [
            c for c in criterios_filtrados
            if c["categoria"] == categoria
        ]

    if situacao:
        criterios_filtrados = [
            c for c in criterios_filtrados
            if c["situacao"] == situacao
        ]

    return render_template(
        "criterios/index.html",
        criterios=criterios_filtrados,
        busca=busca,
        categoria_selecionada=categoria,
        situacao_selecionada=situacao
    )


# CADASTRAR
@criterios_bp.route("/novo")
def novo():
    return render_template("criterios/formulario.html")


# CADASTRAR
@criterios_bp.route("/salvar", methods=["POST"])
def salvar():
    categoria = request.form.get("categoria")
    descricao = request.form.get("descricao", "").strip()

    # Verificar duplicidade dentro da mesma categoria
    duplicado = any(
        c["categoria"] == categoria
        and c["descricao"].strip().lower() == descricao.lower()
        for c in criterios
    )

    if duplicado:
        return render_template(
            "criterios/formulario.html",
            erro="Já existe um critério com essa descrição nesta categoria."
        )

    novo_criterio = {
        "id": max([c["id"] for c in criterios], default=0) + 1,
        "categoria": categoria,
        "descricao": descricao,
        "base_normativa": request.form.get("base_normativa"),
        "peso": request.form.get("peso"),
        "situacao": request.form.get("situacao"),
        "utilizado": False
    }

    criterios.append(novo_criterio)

    return redirect(url_for("criterios.listar"))


# EDITAR
@criterios_bp.route("/editar/<int:id>")
def editar(id):
    criterio = next((c for c in criterios if c["id"] == id), None)

    if criterio is None:
        return redirect(url_for("criterios.listar"))

    return render_template("criterios/formulario.html", criterio=criterio)

# ATUALIZAR
@criterios_bp.route("/atualizar/<int:id>", methods=["POST"])
def atualizar(id):
    criterio = next((c for c in criterios if c["id"] == id), None)

    if criterio is None:
        return redirect(url_for("criterios.listar"))

    categoria = request.form.get("categoria")
    descricao = request.form.get("descricao", "").strip()

    # Verificar duplicidade, ignorando o próprio critério
    duplicado = any(
        c["id"] != id
        and c["categoria"] == categoria
        and c["descricao"].strip().lower() == descricao.lower()
        for c in criterios
    )

    if duplicado:
        return render_template(
            "criterios/formulario.html",
            criterio=criterio,
            erro="Já existe um critério com essa descrição nesta categoria."
        )

    criterio["categoria"] = categoria
    criterio["descricao"] = descricao
    criterio["base_normativa"] = request.form.get("base_normativa")
    criterio["peso"] = request.form.get("peso")
    criterio["situacao"] = request.form.get("situacao")

    return redirect(url_for("criterios.listar"))
# INATIVAR
@criterios_bp.route("/inativar/<int:id>", methods=["POST"])
def inativar(id):
    criterio = next((c for c in criterios if c["id"] == id), None)

    if criterio is None:
        return redirect(url_for("criterios.listar"))

    criterio["situacao"] = "Inativo"

    return redirect(url_for("criterios.listar"))


# EXCLUIR
@criterios_bp.route("/excluir/<int:id>", methods=["POST"])
def excluir(id):
    criterio = next((c for c in criterios if c["id"] == id), None)

    if criterio is None:
        return redirect(url_for("criterios.listar"))

    if criterio["utilizado"]:
        criterio["situacao"] = "Inativo"
    else:
        criterios.remove(criterio)

    return redirect(url_for("criterios.listar"))