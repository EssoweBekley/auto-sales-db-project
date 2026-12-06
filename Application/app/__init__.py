from flask import Flask

from .config import Config


def create_app():
    app = Flask(__name__)
    app.config.from_object(Config)

    from .routes.customers import customers_bp
    from .routes.inventory import inventory_bp
    from .routes.main import main_bp

    app.register_blueprint(main_bp)
    app.register_blueprint(customers_bp)
    app.register_blueprint(inventory_bp)
    return app
