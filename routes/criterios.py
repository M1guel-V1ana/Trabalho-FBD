from flask import Blueprint, render_template, request, redirect, url_for

criterios_bp = Blueprint("criterios", __name__, url_prefix="/criterios")

# Armazenamento temporário
criterios = []


@criterios_bp.route("/")
def listar():
    return render_template("criterios/index.html", criterios=criterios)


# CADASTRAR
@criterios_bp.route("/novo")
def novo():
    return render_template("criterios/formulario.html")


@criterios_bp.route("/salvar", methods=["POST"])
def salvar():
    novo_criterio = {
        "id": max([c["id"] for c in criterios], default=0) + 1,
        "categoria": request.form.get("categoria"),
        "descricao": request.form.get("descricao"),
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

    criterio["categoria"] = request.form.get("categoria")
    criterio["descricao"] = request.form.get("descricao")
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