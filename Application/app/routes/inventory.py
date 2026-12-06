from datetime import date
from decimal import Decimal, InvalidOperation

import oracledb
from flask import Blueprint, flash, redirect, render_template, request, session, url_for

from ..db import connection

inventory_bp = Blueprint("inventory", __name__)


@inventory_bp.route("/inventory", methods=["GET", "POST"])
def inventory():
    dealer_id = session.get("dealer_id")
    if not dealer_id:
        flash("Sign in as demo dealer staff first.", "error")
        return redirect(url_for("main.home"))

    if request.method == "POST":
        vin = request.form.get("vin", "").strip().upper()
        action = request.form.get("action")
        try:
            with connection() as conn:
                with conn.cursor() as cur:
                    if action == "sale":
                        customer_id = int(request.form["customer_id"])
                        sale_date = date.fromisoformat(request.form["sale_date"])
                        sale_price = Decimal(request.form["sale_price"])
                        if not sale_price.is_finite() or sale_price < 0 or sale_price > Decimal("9999999999.99"):
                            raise ValueError("Enter a valid sale price from 0 to 9,999,999,999.99.")
                        cur.execute("""SELECT vin FROM dealer_inventory i
                            WHERE i.vin=:1 AND i.dealer_id=:2 AND i.departed_date IS NULL
                            FOR UPDATE""", (vin, dealer_id))
                        if not cur.fetchone():
                            raise ValueError("Choose an unsold vehicle in your active inventory.")
                        cur.execute("SELECT 1 FROM sale WHERE vin=:1", (vin,))
                        if cur.fetchone():
                            raise ValueError("This vehicle already has a sale recorded.")
                        cur.execute("SELECT 1 FROM customer WHERE customer_id=:1", (customer_id,))
                        if not cur.fetchone():
                            raise ValueError("Choose an existing customer.")
                        cur.execute("""INSERT INTO sale(vin,dealer_id,customer_id,sale_date,sale_price)
                            VALUES (:1,:2,:3,:4,:5)""",
                            (vin, dealer_id, customer_id, sale_date, sale_price))
                        message = "Sale recorded. The vehicle remains in inventory until pickup."
                    elif action == "edit":
                        cur.execute("""UPDATE vehicle SET color=:1, engine=:2, transmission=:3
                            WHERE vin=:4 AND EXISTS (SELECT 1 FROM dealer_inventory
                            WHERE vin=vehicle.vin AND dealer_id=:5 AND departed_date IS NULL)""",
                            (request.form.get("color", "").strip(), request.form.get("engine", "").strip() or None,
                             request.form.get("transmission", "").strip() or None, vin, dealer_id))
                        if cur.rowcount == 0:
                            raise ValueError("Vehicle is not in this dealer's active inventory.")
                        message = "Vehicle details updated."
                    else:
                        # Serialize arrivals for this dealer so concurrent requests cannot overbook.
                        cur.execute("SELECT max_vehicle_capacity FROM dealer WHERE dealer_id=:1 FOR UPDATE", (dealer_id,))
                        capacity_row = cur.fetchone()
                        if not capacity_row:
                            raise ValueError("Dealer account was not found.")
                        capacity = capacity_row[0]
                        cur.execute("SELECT COUNT(*) FROM dealer_inventory WHERE dealer_id=:1 AND departed_date IS NULL", (dealer_id,))
                        current = cur.fetchone()[0]
                        if current >= capacity:
                            raise ValueError(f"Dealer is at capacity ({current}/{capacity}); vehicle was not added.")
                        cur.execute("""INSERT INTO dealer_inventory(vin,dealer_id,received_date,departed_date)
                            VALUES (:1,:2,:3,NULL)""", (vin, dealer_id, date.today()))
                        message = "Vehicle arrival added to dealer inventory."
                conn.commit()
            flash(message)
        except (ValueError, KeyError, InvalidOperation) as exc:
            flash(str(exc) or "Enter all required sale details.", "error")
        except oracledb.IntegrityError:
            if action == "sale":
                flash("Sale could not be recorded; the vehicle may already have a sale or a value violates a database rule.", "error")
            else:
                flash("VIN is invalid, unknown, or already assigned to a dealer. Create the vehicle record first.", "error")
        return redirect(url_for("inventory.inventory"))

    with connection() as conn:
        with conn.cursor() as cur:
            cur.execute("""SELECT d.dealer_name,d.max_vehicle_capacity,
                (SELECT COUNT(*) FROM dealer_inventory i WHERE i.dealer_id=d.dealer_id AND i.departed_date IS NULL)
                FROM dealer d WHERE d.dealer_id=:1""", (dealer_id,))
            dealer = cur.fetchone()
            cur.execute("""SELECT i.vin,b.brand_name,m.model_name,m.model_year,v.color,v.engine,v.transmission,
                CASE WHEN s.vin IS NULL THEN 'Available' ELSE 'Sold' END,i.received_date
                FROM dealer_inventory i JOIN vehicle v ON v.vin=i.vin JOIN model m ON m.model_id=v.model_id
                JOIN brand b ON b.brand_id=m.brand_id LEFT JOIN sale s ON s.vin=i.vin
                WHERE i.dealer_id=:1 AND i.departed_date IS NULL ORDER BY i.received_date DESC""", (dealer_id,))
            rows = cur.fetchall()
            cur.execute("""SELECT i.vin,b.brand_name,m.model_name,m.model_year
                FROM dealer_inventory i JOIN vehicle v ON v.vin=i.vin
                JOIN model m ON m.model_id=v.model_id JOIN brand b ON b.brand_id=m.brand_id
                WHERE i.dealer_id=:1 AND i.departed_date IS NULL
                  AND NOT EXISTS (SELECT 1 FROM sale s WHERE s.vin=i.vin)
                ORDER BY i.received_date DESC""", (dealer_id,))
            sale_vehicles = cur.fetchall()
            cur.execute("SELECT customer_id,first_name,last_name FROM customer ORDER BY last_name,first_name")
            customers = cur.fetchall()
    return render_template("inventory.html", dealer=dealer, rows=rows,
                           sale_vehicles=sale_vehicles, customers=customers, today=date.today())
