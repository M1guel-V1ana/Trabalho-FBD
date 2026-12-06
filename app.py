from flask import Flask, render_template
from routes.criterios import criterios_bp
from routes.vistorias import vistorias_bp
from routes.nao_conformidades import nao_conformidades_bp
from routes.notificacoes import notificacoes_bp

app = Flask(__name__)
app.secret_key = "fiscalizacidadao"

app.register_blueprint(criterios_bp)
app.register_blueprint(vistorias_bp)
app.register_blueprint(nao_conformidades_bp)
app.register_blueprint(notificacoes_bp)


@app.route("/")
def inicio():
    return render_template("criterios/index.html")


if __name__ == "__main__":
    app.run(debug=True)