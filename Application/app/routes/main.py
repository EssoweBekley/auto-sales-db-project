from flask import Blueprint, current_app, flash, redirect, render_template, request, session, url_for

from ..db import connection

main_bp = Blueprint("main", __name__)


@main_bp.get("/")
def home():
    with connection() as conn:
        with conn.cursor() as cur:
            dealer = None
            dealers = []
            dealer_id = session.get("dealer_id")
            if dealer_id:
                cur.execute("""SELECT d.dealer_name, d.max_vehicle_capacity,
                    (SELECT COUNT(*) FROM dealer_inventory i
                     WHERE i.dealer_id=d.dealer_id AND i.departed_date IS NULL)
                    FROM dealer d WHERE d.dealer_id=:1""", (dealer_id,))
                dealer = cur.fetchone()
                if not dealer:
                    session.pop("dealer_id", None)
            if not dealer:
                cur.execute("SELECT dealer_id, dealer_name FROM dealer ORDER BY dealer_id")
                dealers = cur.fetchall()
    return render_template("home.html", dealers=dealers, dealer=dealer)


@main_bp.post("/login")
def login():
    if request.form.get("password") != current_app.config["DEMO_DEALER_PASSWORD"]:
        flash("Incorrect demo password.", "error")
    else:
        try:
            dealer_id = int(request.form["dealer_id"])
            with connection() as conn:
                with conn.cursor() as cur:
                    cur.execute("SELECT 1 FROM dealer WHERE dealer_id=:1", (dealer_id,))
                    if not cur.fetchone():
                        raise ValueError
            session["dealer_id"] = dealer_id
            flash("Dealer staff demo session started.")
        except (KeyError, ValueError):
            flash("Choose a valid dealer.", "error")
    return redirect(url_for("main.home"))


@main_bp.get("/logout")
def logout():
    session.pop("dealer_id", None)
    return redirect(url_for("main.home"))
