-- DISCLAIMER: This printable reference uses descriptive named bind placeholders
-- for clarity. The Flask source currently uses positional placeholders and passes
-- the corresponding values separately to oracledb in cursor.execute(); Python
-- does not replace placeholder text inside the SQL string. Do not run this file
-- as a batch script. Conditional steps below describe the app's transaction flow.

-- Automobile Sales Application: SQL executed by Flask routes

-- 1. Home page and dealer sign-in
-- Signed-out dealer selector.
SELECT dealer_id, dealer_name
FROM dealer
ORDER BY dealer_id;

-- Login validation. :dealer_id = selected dealer ID.
SELECT 1
FROM dealer
WHERE dealer_id = :dealer_id;
-- Demo password is checked by Flask configuration, not Oracle.

-- Signed-in home summary. :dealer_id = session dealer ID.
SELECT d.dealer_name,
       d.max_vehicle_capacity,
       (SELECT COUNT(*) FROM dealer_inventory i
        WHERE i.dealer_id = d.dealer_id AND i.departed_date IS NULL)
FROM dealer d
WHERE d.dealer_id = :dealer_id;

-- 2. Customer account actions
-- Customer registration first allocates an ID, then inserts the account.
SELECT NVL(MAX(customer_id), 0) + 1
FROM customer;

-- :customer_id, :email, :first_name, :last_name, :address, :phone, :gender,
-- and :annual_income are values supplied by the registration form/app.
INSERT INTO customer (customer_id, email, first_name, last_name, address,
                     phone, gender, annual_income)
VALUES (:customer_id, :email, :first_name, :last_name, :address,
        :phone, :gender, :annual_income);
-- COMMIT follows a successful registration.

-- Account list. Used after create/update/delete and on the account page.
SELECT customer_id, email, first_name, last_name, phone
FROM customer
ORDER BY customer_id;

-- Account update. :customer_id identifies the account; remaining binds are
-- the submitted account fields. COMMIT follows a successful update.
UPDATE customer
SET email = :email,
    first_name = :first_name,
    last_name = :last_name,
    address = :address,
    phone = :phone,
    gender = :gender,
    annual_income = :annual_income
WHERE customer_id = :customer_id;

-- Safe deletion: the app checks history first and deletes only when count is 0.
-- :customer_id = account being checked/deleted. COMMIT follows successful DELETE.
SELECT COUNT(*)
FROM sale
WHERE customer_id = :customer_id;

DELETE FROM customer
WHERE customer_id = :customer_id;
-- A database integrity error is caught and deletion is rejected.

-- 3. Customer purchase history
-- Customer selector.
SELECT customer_id, first_name, last_name
FROM customer
ORDER BY customer_id;

-- Purchases for selected account. :customer_id = selected customer ID.
SELECT s.sale_date, s.vin, b.brand_name, m.model_name, m.model_year, v.color,
       s.sale_price, d.dealer_name
FROM sale s
JOIN vehicle v ON v.vin = s.vin
JOIN model m ON m.model_id = v.model_id
JOIN brand b ON b.brand_id = m.brand_id
JOIN dealer d ON d.dealer_id = s.dealer_id
WHERE s.customer_id = :customer_id
ORDER BY s.sale_date DESC;

-- 4. Dealer inventory page reads
-- Header and active count. :dealer_id = signed-in session dealer.
SELECT d.dealer_name,
       d.max_vehicle_capacity,
       (SELECT COUNT(*) FROM dealer_inventory i
        WHERE i.dealer_id = d.dealer_id AND i.departed_date IS NULL)
FROM dealer d
WHERE d.dealer_id = :dealer_id;

-- Dealer choices shown for reassignment controls.
SELECT dealer_id, dealer_name
FROM dealer
ORDER BY dealer_name;

-- Active inventory list, including sold vehicles still on site.
SELECT i.vin, b.brand_name, m.model_name, m.model_year, v.color, v.engine,
       v.transmission,
       CASE WHEN s.vin IS NULL THEN 'Available' ELSE 'Sold' END,
       i.received_date
FROM dealer_inventory i
JOIN vehicle v ON v.vin = i.vin
JOIN model m ON m.model_id = v.model_id
JOIN brand b ON b.brand_id = m.brand_id
LEFT JOIN sale s ON s.vin = i.vin
WHERE i.dealer_id = :dealer_id
  AND i.departed_date IS NULL
ORDER BY i.received_date DESC;

-- Unsold active vehicles for the sale selector.
SELECT i.vin, b.brand_name, m.model_name, m.model_year
FROM dealer_inventory i
JOIN vehicle v ON v.vin = i.vin
JOIN model m ON m.model_id = v.model_id
JOIN brand b ON b.brand_id = m.brand_id
WHERE i.dealer_id = :dealer_id
  AND i.departed_date IS NULL
  AND NOT EXISTS (SELECT 1 FROM sale s WHERE s.vin = i.vin)
ORDER BY i.received_date DESC;

-- Customers for the sale selector.
SELECT customer_id, first_name, last_name
FROM customer
ORDER BY last_name, first_name;

-- 5. Update vehicle details
-- :color, :engine, :transmission, and :vin come from the form;
-- :dealer_id is the signed-in dealer. Only that dealer's active inventory row
-- authorizes the vehicle update. COMMIT follows success.
UPDATE vehicle
SET color = :color,
    engine = :engine,
    transmission = :transmission
WHERE vin = :vin
  AND EXISTS (SELECT 1 FROM dealer_inventory
              WHERE vin = vehicle.vin
                AND dealer_id = :dealer_id
                AND departed_date IS NULL);

-- 6. Create vehicle and add it to inventory
-- Existing models offered for brands carried by this dealer.
SELECT m.model_id, m.brand_id, b.brand_name, m.model_name, m.model_year
FROM model m
JOIN brand b ON b.brand_id = m.brand_id
JOIN dealer_brand db ON db.brand_id = b.brand_id
WHERE db.dealer_id = :dealer_id
ORDER BY b.brand_name, m.model_name, m.model_year;

-- Existing body styles and dealer-carried brands offered by the form.
SELECT style_id, style_name
FROM body_style
ORDER BY style_name;

SELECT b.brand_id, b.brand_name
FROM dealer_brand db
JOIN brand b ON b.brand_id = db.brand_id
WHERE db.dealer_id = :dealer_id
ORDER BY b.brand_name;

-- Resolve a custom brand name case-insensitively; :brand_name = entered name.
SELECT brand_id
FROM brand
WHERE UPPER(brand_name) = UPPER(:brand_name);

-- Resolve a custom model by its selected brand, name, and year.
SELECT model_id
FROM model
WHERE brand_id = :brand_id
  AND model_name = :model_name
  AND model_year = :model_year;

-- Resolve custom body style case-insensitively.
SELECT style_id
FROM body_style
WHERE UPPER(style_name) = UPPER(:style_name);

-- Existing assembly-capable plant selector and server-side validation.
SELECT plant_id, plant_name, location_city, location_country
FROM plant
WHERE plant_type IN ('ASSEMBLY', 'BOTH')
ORDER BY plant_name;

SELECT 1
FROM plant
WHERE plant_id = :plant_id
  AND plant_type IN ('ASSEMBLY', 'BOTH');

-- Before any inserts, lock the signed-in dealer row and count active vehicles.
-- :dealer_id = session dealer. Flask rejects when count >= capacity.
SELECT max_vehicle_capacity
FROM dealer
WHERE dealer_id = :dealer_id
FOR UPDATE;

SELECT COUNT(*)
FROM dealer_inventory
WHERE dealer_id = :dealer_id
  AND departed_date IS NULL;
-- No create-path records are inserted when the dealer is at capacity.

-- After capacity passes, create only missing records. Each MAX+1 ID query and
-- following insert are conditional in Flask. New plants use type ASSEMBLY.
SELECT NVL(MAX(plant_id), 0) + 1 FROM plant;
INSERT INTO plant (plant_id, plant_name, location_city, location_country, plant_type)
VALUES (:new_plant_id, :plant_name, :location_city, :location_country, 'ASSEMBLY');

SELECT NVL(MAX(brand_id), 0) + 1 FROM brand;
INSERT INTO brand (brand_id, brand_name, country_origin)
VALUES (:new_brand_id, :brand_name, :country_origin);
-- Insert the dealer-brand association when a new/unlinked brand is used.
INSERT INTO dealer_brand (dealer_id, brand_id)
VALUES (:dealer_id, :brand_id);

SELECT NVL(MAX(model_id), 0) + 1 FROM model;
INSERT INTO model (model_id, brand_id, model_name, model_year)
VALUES (:new_model_id, :brand_id, :model_name, :model_year);

SELECT NVL(MAX(style_id), 0) + 1 FROM body_style;
INSERT INTO body_style (style_id, style_name)
VALUES (:new_style_id, :style_name);

-- Add the model/body-style association only when that pair is missing.
SELECT 1
FROM model_style
WHERE model_id = :model_id AND style_id = :style_id;

INSERT INTO model_style (model_id, style_id)
VALUES (:model_id, :style_id);

-- Create the vehicle and its active inventory assignment in the same
-- transaction. :vin, :model_id, :style_id, :plant_id, :color, :engine,
-- :transmission, and :received_date are submitted/app-generated values;
-- :dealer_id = signed-in dealer. COMMIT follows both inserts succeeding.
INSERT INTO vehicle (vin, model_id, style_id, assembly_plant_id, color,
                     engine, transmission)
VALUES (:vin, :model_id, :style_id, :plant_id, :color, :engine, :transmission);

INSERT INTO dealer_inventory (vin, dealer_id, received_date, departed_date)
VALUES (:vin, :dealer_id, :received_date, NULL);
-- Any error before COMMIT closes the connection without committing partial rows.

-- 7. Record sale
-- Lock/revalidate an active vehicle owned by this dealer. :vin and :dealer_id
-- come from the request/session.
SELECT vin
FROM dealer_inventory
WHERE vin = :vin
  AND dealer_id = :dealer_id
  AND departed_date IS NULL
FOR UPDATE;

-- Check for an existing sale after taking the inventory row lock.
SELECT 1 FROM sale WHERE vin = :vin;

-- Confirm selected customer exists. :customer_id = form selection.
SELECT 1 FROM customer WHERE customer_id = :customer_id;

-- Insert sale. COMMIT follows success. Inventory departure is not changed.
INSERT INTO sale (vin, dealer_id, customer_id, sale_date, sale_price)
VALUES (:vin, :dealer_id, :customer_id, :sale_date, :sale_price);

-- 8. Remove vehicle from active inventory
-- :vin = selected vehicle; :dealer_id = signed-in dealer. Sales are retained.
-- COMMIT follows successful update.
UPDATE dealer_inventory
SET departed_date = :departed_date
WHERE vin = :vin
  AND dealer_id = :dealer_id
  AND departed_date IS NULL;

-- 9. Switch active, unsold vehicle to another dealer
-- First lock destination and check its capacity. :destination_dealer_id is
-- selected from the dealer list.
SELECT max_vehicle_capacity
FROM dealer
WHERE dealer_id = :destination_dealer_id
FOR UPDATE;

SELECT COUNT(*)
FROM dealer_inventory
WHERE dealer_id = :destination_dealer_id
  AND departed_date IS NULL;

-- Lock and revalidate active source assignment. :vin = selected VIN;
-- :dealer_id = source session dealer.
SELECT vin
FROM dealer_inventory
WHERE vin = :vin
  AND dealer_id = :dealer_id
  AND departed_date IS NULL
FOR UPDATE;

-- Reassignment is rejected if this query finds a sale.
SELECT 1 FROM sale WHERE vin = :vin;

-- Update the existing inventory row only; no transfer-history table is used.
-- COMMIT follows successful update.
UPDATE dealer_inventory
SET dealer_id = :destination_dealer_id
WHERE vin = :vin
  AND dealer_id = :dealer_id
  AND departed_date IS NULL;
