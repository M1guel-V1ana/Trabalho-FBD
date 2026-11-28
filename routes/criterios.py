from flask import Blueprint, render_template

criterios_bp = Blueprint("criterios", __name__, url_prefix="/criterios")


@criterios_bp.route("/")
def listar():
    return render_template("criterios/index.html")


@criterios_bp.route("/novo")
def novo():
    return render_template("criterios/formulario.html")