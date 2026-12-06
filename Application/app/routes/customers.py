import oracledb
from flask import Blueprint, flash, redirect, render_template, request, url_for

from ..db import connection

customers_bp = Blueprint("customers", __name__)


@customers_bp.route("/customer", methods=["GET", "POST"])
def customer():
    if request.method == "POST" and request.form.get("action") == "delete":
        try:
            customer_id = int(request.form["customer_id"])
            with connection() as conn:
                with conn.cursor() as cur:
                    cur.execute("SELECT COUNT(*) FROM sale WHERE customer_id=:1", (customer_id,))
                    if cur.fetchone()[0]:
                        raise ValueError("This account has purchase history, so it cannot be deleted without deleting transaction records.")
                    cur.execute("DELETE FROM customer WHERE customer_id=:1", (customer_id,))
                    if cur.rowcount == 0:
                        raise ValueError("Customer ID was not found.")
                conn.commit()
            flash("Customer account deleted.")
            return redirect(url_for("customers.customer"))
        except ValueError as exc:
            flash(str(exc), "error")
        except oracledb.IntegrityError:
            flash("This customer is referenced by another record and cannot be deleted.", "error")
        return redirect(url_for("customers.customer"))

    if request.method == "POST":
        try:
            customer_id = request.form.get("customer_id", "").strip()
            fields = (
                request.form["email"].strip(), request.form["first_name"].strip(),
                request.form["last_name"].strip(), request.form.get("address", "").strip() or None,
                request.form.get("phone", "").strip() or None,
                request.form.get("gender", "").strip() or None,
                request.form.get("annual_income", "").strip() or None,
            )
            with connection() as conn:
                with conn.cursor() as cur:
                    if customer_id:
                        cur.execute("""UPDATE customer SET email=:1, first_name=:2, last_name=:3,
                            address=:4, phone=:5, gender=:6, annual_income=:7 WHERE customer_id=:8""",
                            fields + (int(customer_id),))
                        if cur.rowcount == 0:
                            raise ValueError("Customer ID was not found.")
                        message = "Customer account updated."
                    else:
                        cur.execute("SELECT NVL(MAX(customer_id),0)+1 FROM customer")
                        new_id = cur.fetchone()[0]
                        cur.execute("""INSERT INTO customer(customer_id,email,first_name,last_name,address,phone,gender,annual_income)
                            VALUES (:1,:2,:3,:4,:5,:6,:7,:8)""", (new_id,) + fields)
                        message = f"Customer account created. ID: {new_id}"
                conn.commit()
            flash(message)
            return redirect(url_for("customers.customer"))
        except (ValueError, KeyError) as exc:
            flash(str(exc) or "Complete the required customer fields.", "error")
        except oracledb.IntegrityError:
            flash("That email may already be registered, or a field violates a database rule.", "error")

    with connection() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT customer_id,email,first_name,last_name,phone FROM customer ORDER BY customer_id")
            rows = cur.fetchall()
    return render_template("customer.html", rows=rows)


@customers_bp.get("/history")
def history():
    selected = request.args.get("customer_id", "")
    with connection() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT customer_id, first_name, last_name FROM customer ORDER BY customer_id")
            customers = cur.fetchall()
            rows = []
            if selected:
                cur.execute("""SELECT s.sale_date, s.vin, b.brand_name, m.model_name, m.model_year, v.color,
                    s.sale_price, d.dealer_name FROM sale s JOIN vehicle v ON v.vin=s.vin
                    JOIN model m ON m.model_id=v.model_id JOIN brand b ON b.brand_id=m.brand_id
                    JOIN dealer d ON d.dealer_id=s.dealer_id WHERE s.customer_id=:1 ORDER BY s.sale_date DESC""",
                    (int(selected),))
                rows = cur.fetchall()
    return render_template("history.html", customers=customers, rows=rows, selected=selected)
