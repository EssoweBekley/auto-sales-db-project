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
                    elif action == "create_vehicle":
                        if len(vin) != 17:
                            raise ValueError("VIN must be exactly 17 characters.")
                        try:
                            model_choice = request.form["model_choice"]
                            style_choice = request.form["style_choice"]
                            plant_choice = request.form["assembly_plant_id"]
                        except (KeyError, ValueError):
                            raise ValueError("Choose a valid model, body style, and assembly plant.")
                        color = request.form.get("new_color", "").strip()
                        if not color:
                            raise ValueError("Enter a vehicle color.")
                        brand_needs_link = False
                        if model_choice == "custom":
                            try:
                                brand_choice = request.form["brand_choice"]
                                model_year = int(request.form["custom_model_year"])
                            except (KeyError, ValueError):
                                raise ValueError("Choose a brand and enter a valid model year.")
                            model_name = request.form.get("custom_model_name", "").strip()
                            if not model_name or not 0 <= model_year <= 9999:
                                raise ValueError("Enter a model name and a year from 0 to 9999.")
                            if brand_choice == "custom":
                                brand_name = request.form.get("custom_brand_name", "").strip()
                                if not brand_name:
                                    raise ValueError("Enter a brand name.")
                                cur.execute("SELECT brand_id FROM brand WHERE UPPER(brand_name)=UPPER(:1)", (brand_name,))
                                brand_row = cur.fetchone()
                                brand_id = brand_row[0] if brand_row else None
                                country_origin = request.form.get("custom_brand_origin", "").strip() or None
                                if brand_id is not None:
                                    cur.execute("SELECT 1 FROM dealer_brand WHERE dealer_id=:1 AND brand_id=:2",
                                                (dealer_id, brand_id))
                                    brand_needs_link = not cur.fetchone()
                                else:
                                    brand_needs_link = True
                            else:
                                try:
                                    brand_id = int(brand_choice)
                                except ValueError:
                                    raise ValueError("Choose a brand carried by this dealer or add a custom brand.")
                                cur.execute("SELECT 1 FROM dealer_brand WHERE dealer_id=:1 AND brand_id=:2",
                                            (dealer_id, brand_id))
                                if not cur.fetchone():
                                    raise ValueError("Choose a brand carried by this dealer.")
                                brand_name = country_origin = None
                            if brand_id is None:
                                model_id = None
                            else:
                                cur.execute("SELECT model_id FROM model WHERE brand_id=:1 AND model_name=:2 AND model_year=:3",
                                            (brand_id, model_name, model_year))
                                model_row = cur.fetchone()
                                model_id = model_row[0] if model_row else None
                        else:
                            try:
                                model_id = int(model_choice)
                            except ValueError:
                                raise ValueError("Choose a valid model.")
                            cur.execute("""SELECT m.brand_id FROM model m
                                JOIN dealer_brand db ON db.brand_id=m.brand_id
                                WHERE m.model_id=:1 AND db.dealer_id=:2""", (model_id, dealer_id))
                            model_row = cur.fetchone()
                            if not model_row:
                                raise ValueError("Choose a model from a brand carried by this dealer.")
                            brand_id = model_row[0]

                        if style_choice == "custom":
                            style_name = request.form.get("custom_style_name", "").strip()
                            if not style_name:
                                raise ValueError("Enter a body style name.")
                            cur.execute("SELECT style_id FROM body_style WHERE UPPER(style_name)=UPPER(:1)", (style_name,))
                            style_row = cur.fetchone()
                            style_id = style_row[0] if style_row else None
                        else:
                            try:
                                style_id = int(style_choice)
                            except ValueError:
                                raise ValueError("Choose a valid body style.")
                            cur.execute("SELECT 1 FROM body_style WHERE style_id=:1", (style_id,))
                            if not cur.fetchone():
                                raise ValueError("Choose a valid body style.")

                        if plant_choice == "custom":
                            plant_name = request.form.get("custom_plant_name", "").strip()
                            if not plant_name:
                                raise ValueError("Enter an assembly plant name.")
                            location_city = request.form.get("custom_plant_city", "").strip() or None
                            location_country = request.form.get("custom_plant_country", "").strip() or None
                            plant_id = None
                        else:
                            try:
                                plant_id = int(plant_choice)
                            except ValueError:
                                raise ValueError("Choose an assembly-capable plant or add a new one.")
                            cur.execute("SELECT 1 FROM plant WHERE plant_id=:1 AND plant_type IN ('ASSEMBLY','BOTH')",
                                        (plant_id,))
                            if not cur.fetchone():
                                raise ValueError("Choose an assembly-capable plant.")
                        # Share the dealer lock with ordinary arrivals to serialize capacity checks.
                        cur.execute("SELECT max_vehicle_capacity FROM dealer WHERE dealer_id=:1 FOR UPDATE", (dealer_id,))
                        capacity_row = cur.fetchone()
                        if not capacity_row:
                            raise ValueError("Dealer account was not found.")
                        cur.execute("SELECT COUNT(*) FROM dealer_inventory WHERE dealer_id=:1 AND departed_date IS NULL", (dealer_id,))
                        current = cur.fetchone()[0]
                        if current >= capacity_row[0]:
                            raise ValueError(f"Dealer is at capacity ({current}/{capacity_row[0]}); vehicle was not created or added.")
                        if plant_id is None:
                            cur.execute("SELECT NVL(MAX(plant_id),0)+1 FROM plant")
                            plant_id = cur.fetchone()[0]
                            cur.execute("""INSERT INTO plant(plant_id,plant_name,location_city,location_country,plant_type)
                                VALUES (:1,:2,:3,:4,'ASSEMBLY')""",
                                (plant_id, plant_name, location_city, location_country))
                        if brand_id is None:
                            cur.execute("SELECT NVL(MAX(brand_id),0)+1 FROM brand")
                            brand_id = cur.fetchone()[0]
                            cur.execute("INSERT INTO brand(brand_id,brand_name,country_origin) VALUES (:1,:2,:3)",
                                        (brand_id, brand_name, country_origin))
                        if brand_needs_link:
                            cur.execute("INSERT INTO dealer_brand(dealer_id,brand_id) VALUES (:1,:2)",
                                        (dealer_id, brand_id))
                        if model_id is None:
                            cur.execute("SELECT NVL(MAX(model_id),0)+1 FROM model")
                            model_id = cur.fetchone()[0]
                            cur.execute("INSERT INTO model(model_id,brand_id,model_name,model_year) VALUES (:1,:2,:3,:4)",
                                        (model_id, brand_id, model_name, model_year))
                        if style_id is None:
                            cur.execute("SELECT NVL(MAX(style_id),0)+1 FROM body_style")
                            style_id = cur.fetchone()[0]
                            cur.execute("INSERT INTO body_style(style_id,style_name) VALUES (:1,:2)",
                                        (style_id, style_name))
                        cur.execute("SELECT 1 FROM model_style WHERE model_id=:1 AND style_id=:2", (model_id, style_id))
                        if not cur.fetchone():
                            cur.execute("INSERT INTO model_style(model_id,style_id) VALUES (:1,:2)", (model_id, style_id))
                        cur.execute("""INSERT INTO vehicle(vin,model_id,style_id,assembly_plant_id,color,engine,transmission)
                            VALUES (:1,:2,:3,:4,:5,:6,:7)""",
                            (vin, model_id, style_id, plant_id, color,
                             request.form.get("engine", "").strip() or None,
                             request.form.get("transmission", "").strip() or None))
                        cur.execute("""INSERT INTO dealer_inventory(vin,dealer_id,received_date,departed_date)
                            VALUES (:1,:2,:3,NULL)""", (vin, dealer_id, date.today()))
                        message = "Vehicle created and added to dealer inventory."
                    elif action == "edit":
                        cur.execute("""UPDATE vehicle SET color=:1, engine=:2, transmission=:3
                            WHERE vin=:4 AND EXISTS (SELECT 1 FROM dealer_inventory
                            WHERE vin=vehicle.vin AND dealer_id=:5 AND departed_date IS NULL)""",
                            (request.form.get("color", "").strip(), request.form.get("engine", "").strip() or None,
                             request.form.get("transmission", "").strip() or None, vin, dealer_id))
                        if cur.rowcount == 0:
                            raise ValueError("Vehicle is not in this dealer's active inventory.")
                        message = "Vehicle details updated."
                    elif action == "remove":
                        cur.execute("""UPDATE dealer_inventory SET departed_date=:1
                            WHERE vin=:2 AND dealer_id=:3 AND departed_date IS NULL""",
                            (date.today(), vin, dealer_id))
                        if cur.rowcount == 0:
                            raise ValueError("Vehicle is not in this dealer's active inventory.")
                        message = "Vehicle removed from active inventory. Any sale record was kept."
                    elif action == "switch_dealer":
                        try:
                            destination_id = int(request.form["destination_dealer_id"])
                        except (KeyError, ValueError):
                            raise ValueError("Choose a destination dealer.")
                        if destination_id == dealer_id:
                            raise ValueError("Choose a different dealer.")
                        cur.execute("SELECT max_vehicle_capacity FROM dealer WHERE dealer_id=:1 FOR UPDATE",
                                    (destination_id,))
                        destination = cur.fetchone()
                        if not destination:
                            raise ValueError("Destination dealer was not found.")
                        cur.execute("SELECT COUNT(*) FROM dealer_inventory WHERE dealer_id=:1 AND departed_date IS NULL",
                                    (destination_id,))
                        destination_count = cur.fetchone()[0]
                        if destination_count >= destination[0]:
                            raise ValueError(f"Destination dealer is at capacity ({destination_count}/{destination[0]}).")
                        cur.execute("""SELECT vin FROM dealer_inventory
                            WHERE vin=:1 AND dealer_id=:2 AND departed_date IS NULL FOR UPDATE""",
                            (vin, dealer_id))
                        if not cur.fetchone():
                            raise ValueError("Vehicle is no longer in this dealer's active inventory.")
                        cur.execute("SELECT 1 FROM sale WHERE vin=:1", (vin,))
                        if cur.fetchone():
                            raise ValueError("Sold vehicles cannot be reassigned to another dealer.")
                        cur.execute("""UPDATE dealer_inventory SET dealer_id=:1
                            WHERE vin=:2 AND dealer_id=:3 AND departed_date IS NULL""",
                            (destination_id, vin, dealer_id))
                        if cur.rowcount == 0:
                            raise ValueError("Vehicle is no longer in this dealer's active inventory.")
                        message = "Vehicle reassigned to the selected dealer."
                    else:
                        raise ValueError("Choose a valid inventory action.")
                conn.commit()
            flash(message)
        except (ValueError, KeyError, InvalidOperation) as exc:
            flash(str(exc) or "Complete the required fields.", "error")
        except oracledb.IntegrityError:
            if action == "sale":
                flash("Sale could not be recorded; the vehicle may already have a sale or a value violates a database rule.", "error")
            elif action == "create_vehicle":
                flash("Vehicle could not be created or added; check that its VIN is new and all selected values are valid.", "error")
            elif action == "switch_dealer":
                flash("Vehicle could not be reassigned; it may have a sale or violate an inventory constraint.", "error")
            elif action == "remove":
                flash("Vehicle could not be removed from active inventory.", "error")
            else:
                flash("Inventory change violates a database constraint.", "error")
        return redirect(url_for("inventory.inventory"))

    with connection() as conn:
        with conn.cursor() as cur:
            cur.execute("""SELECT d.dealer_name,d.max_vehicle_capacity,
                (SELECT COUNT(*) FROM dealer_inventory i WHERE i.dealer_id=d.dealer_id AND i.departed_date IS NULL)
                FROM dealer d WHERE d.dealer_id=:1""", (dealer_id,))
            dealer = cur.fetchone()
            cur.execute("SELECT dealer_id,dealer_name FROM dealer ORDER BY dealer_name")
            dealers = cur.fetchall()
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
            cur.execute("""SELECT m.model_id,m.brand_id,b.brand_name,m.model_name,m.model_year
                FROM model m JOIN brand b ON b.brand_id=m.brand_id
                JOIN dealer_brand db ON db.brand_id=b.brand_id AND db.dealer_id=:1
                ORDER BY b.brand_name,m.model_name,m.model_year""", (dealer_id,))
            models = cur.fetchall()
            cur.execute("SELECT style_id,style_name FROM body_style ORDER BY style_name")
            body_styles = cur.fetchall()
            cur.execute("""SELECT b.brand_id,b.brand_name FROM dealer_brand db
                JOIN brand b ON b.brand_id=db.brand_id
                WHERE db.dealer_id=:1 ORDER BY b.brand_name""", (dealer_id,))
            dealer_brands = cur.fetchall()
            cur.execute("""SELECT plant_id,plant_name,location_city,location_country
                FROM plant WHERE plant_type IN ('ASSEMBLY','BOTH') ORDER BY plant_name""")
            assembly_plants = cur.fetchall()
    return render_template("inventory.html", dealer=dealer, rows=rows,
                           sale_vehicles=sale_vehicles, customers=customers, today=date.today(),
                           models=models, body_styles=body_styles, dealer_brands=dealer_brands,
                           assembly_plants=assembly_plants, dealers=dealers)
