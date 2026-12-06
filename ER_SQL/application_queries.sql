-- DISCLAIMER: The names after colons are bind placeholders for readability.
-- The Python app passes the corresponding values separately to oracledb
-- when it calls cursor.execute(); it does not replace placeholder text inside
-- the SQL string. This file is a printable reference, not a batch script to run as-is.

-- Automobile Sales Application: Oracle SQL Reference

-- 1. Dealer lookup and demo login validation
-- Home page: dealers shown in the demo sign-in selector.
SELECT dealer_id, dealer_name
FROM dealer
ORDER BY dealer_id;

-- Login: check the submitted dealer ID before storing it in the session.
-- :dealer_id = dealer ID submitted by the login form. The demo password is
-- checked by Flask configuration, not by an Oracle query.
SELECT 1
FROM dealer
WHERE dealer_id = :dealer_id;

-- 2. Customer create
-- The application first chooses the next customer ID, then inserts the account.
-- ID generation query has no bind values; the app commits after INSERT.
SELECT NVL(MAX(customer_id), 0) + 1
FROM customer;

-- :new_customer_id, :email, :first_name, :last_name, :address, :phone,
-- :gender, and :annual_income are values supplied from the application.
INSERT INTO customer (
    customer_id, email, first_name, last_name, address, phone, gender, annual_income
)
VALUES (
    :new_customer_id, :email, :first_name, :last_name, :address, :phone,
    :gender, :annual_income
);
-- COMMIT follows a successful customer create.

-- 3. Customer account update
-- The app runs this when an existing customer ID is submitted.
-- Binds are the account fields plus the target customer ID.
UPDATE customer
SET email = :email,
    first_name = :first_name,
    last_name = :last_name,
    address = :address,
    phone = :phone,
    gender = :gender,
    annual_income = :annual_income
WHERE customer_id = :customer_id;
-- COMMIT follows a successful account update.

-- 4. Customer delete and purchase-history protection
-- The app checks for sales first; deletion is allowed only if the count is zero.
-- :customer_id = account being checked.
SELECT COUNT(*)
FROM sale
WHERE customer_id = :customer_id;

-- Executed only when the preceding count is zero. :customer_id = account to delete.
DELETE FROM customer
WHERE customer_id = :customer_id;
-- COMMIT follows a successful delete. If another foreign key blocks deletion,
-- the app catches the integrity error and rejects the request.

-- 5. Customer purchase history
-- Customer selector options on the purchase-history page.
SELECT customer_id, first_name, last_name
FROM customer
ORDER BY customer_id;

-- Purchases for the selected customer. :customer_id = selected account ID.
SELECT s.sale_date, s.vin, b.brand_name, m.model_name, m.model_year, v.color,
       s.sale_price, d.dealer_name
FROM sale s
JOIN vehicle v ON v.vin = s.vin
JOIN model m ON m.model_id = v.model_id
JOIN brand b ON b.brand_id = m.brand_id
JOIN dealer d ON d.dealer_id = s.dealer_id
WHERE s.customer_id = :customer_id
ORDER BY s.sale_date DESC;

-- 6. Dealer inventory display
-- Dealer name, capacity, and current active vehicle count.
-- :dealer_id = signed-in dealer ID from the session.
SELECT d.dealer_name,
       d.max_vehicle_capacity,
       (SELECT COUNT(*)
        FROM dealer_inventory i
        WHERE i.dealer_id = d.dealer_id
          AND i.departed_date IS NULL)
FROM dealer d
WHERE d.dealer_id = :dealer_id;

-- Active inventory details for that dealer. :dealer_id = session dealer ID.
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

-- 7. Vehicle detail edit for this dealer's active inventory
-- :color, :engine, and :transmission are submitted vehicle details;
-- :vin is the selected vehicle; :dealer_id is the signed-in dealer.
-- The EXISTS clause restricts the update to this dealer's non-departed inventory.
UPDATE vehicle
SET color = :color,
    engine = :engine,
    transmission = :transmission
WHERE vin = :vin
  AND EXISTS (
      SELECT 1
      FROM dealer_inventory
      WHERE vin = vehicle.vin
        AND dealer_id = :dealer_id
        AND departed_date IS NULL
  );
-- COMMIT follows a successful vehicle detail update.

-- 8. Capacity check and vehicle arrival
-- First lock the dealer row to serialize arrival requests for this dealer.
-- :dealer_id = signed-in dealer ID. The lock remains until commit/rollback.
SELECT max_vehicle_capacity
FROM dealer
WHERE dealer_id = :dealer_id
FOR UPDATE;

-- Count current active inventory while the dealer row remains locked.
-- :dealer_id = same signed-in dealer ID. Flask rejects when count >= capacity.
SELECT COUNT(*)
FROM dealer_inventory
WHERE dealer_id = :dealer_id
  AND departed_date IS NULL;

-- Insert an arrival only when below capacity.
-- :vin = existing vehicle VIN; :dealer_id = session dealer ID;
-- :received_date = date supplied by the application.
INSERT INTO dealer_inventory (vin, dealer_id, received_date, departed_date)
VALUES (:vin, :dealer_id, :received_date, NULL);
-- COMMIT follows a successful arrival insert. On a rejection/error, the
-- uncommitted transaction is rolled back when the connection is closed.

-- 9. Staff-recorded sale
-- Sale form: list only this dealer's active vehicles with no existing sale.
-- :dealer_id = signed-in dealer ID. Sold vehicles remain in dealer_inventory.
SELECT i.vin, b.brand_name, m.model_name, m.model_year
FROM dealer_inventory i
JOIN vehicle v ON v.vin = i.vin
JOIN model m ON m.model_id = v.model_id
JOIN brand b ON b.brand_id = m.brand_id
WHERE i.dealer_id = :dealer_id
  AND i.departed_date IS NULL
  AND NOT EXISTS (SELECT 1 FROM sale s WHERE s.vin = i.vin)
ORDER BY i.received_date DESC;

-- Sale form: list existing customers.
SELECT customer_id, first_name, last_name
FROM customer
ORDER BY last_name, first_name;

-- Before recording: lock and recheck that the submitted VIN is still active
-- and belongs to the signed-in dealer. :vin = submitted VIN;
-- :dealer_id = session dealer ID. The lock serializes submissions for this row.
SELECT i.vin
FROM dealer_inventory i
WHERE i.vin = :vin
  AND i.dealer_id = :dealer_id
  AND i.departed_date IS NULL
FOR UPDATE;

-- After obtaining the inventory row lock, confirm no sale exists.
-- :vin = submitted VIN. This separate query sees any sale committed while
-- this request waited for the row lock.
SELECT 1
FROM sale
WHERE vin = :vin;

-- Confirm the submitted customer still exists. :customer_id = form selection.
SELECT 1
FROM customer
WHERE customer_id = :customer_id;

-- Insert the staff-recorded sale. :vin = selected vehicle;
-- :dealer_id = signed-in dealer; :customer_id = selected customer;
-- :sale_date = submitted sale date; :sale_price = submitted amount.
INSERT INTO sale (vin, dealer_id, customer_id, sale_date, sale_price)
VALUES (:vin, :dealer_id, :customer_id, :sale_date, :sale_price);
-- COMMIT follows a successful insert. No dealer_inventory update is made:
-- sold vehicles remain on site until pickup, and still count toward capacity.
