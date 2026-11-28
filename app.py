
from flask import Flask, render_template
from routes.criterios import criterios_bp

app = Flask(__name__)

app.register_blueprint(criterios_bp)


@app.route("/")
def inicio():
    return render_template("criterios/index.html")


if __name__ == "__main__":
    app.run(debug=True)
