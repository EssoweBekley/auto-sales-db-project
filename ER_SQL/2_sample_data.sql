-- Optional fictional demonstration records. Run AFTER 01_schema.sql.
-- Brand/model names illustrate the scenario; facilities, people and VINs are synthetic.
INSERT INTO brand VALUES (1, 'Volkswagen', 'Germany');
INSERT INTO brand VALUES (2, 'Audi', 'Germany');
INSERT INTO brand VALUES (3, 'Porsche', 'Germany');
INSERT INTO model VALUES (101, 1, 'Golf', 2020);
INSERT INTO model VALUES (102, 2, 'A4', 2020);
INSERT INTO model VALUES (103, 3, '911', 2020);
INSERT INTO body_style VALUES (1, 'Hatchback');
INSERT INTO body_style VALUES (2, 'Sedan');
INSERT INTO body_style VALUES (3, 'Wagon');
INSERT INTO body_style VALUES (4, 'Coupe');
INSERT INTO model_style VALUES (101, 1);
INSERT INTO model_style VALUES (102, 2);
INSERT INTO model_style VALUES (102, 3);
INSERT INTO model_style VALUES (103, 4);
INSERT INTO dealer VALUES (1, 'Demo European Autos', '10 Example Road', '860-555-0101', 10);
INSERT INTO dealer VALUES (2, 'Demo Sports Autos', '20 Example Road', '860-555-0102', 5);
INSERT INTO dealer_brand VALUES (1, 1);
INSERT INTO dealer_brand VALUES (1, 2);
INSERT INTO dealer_brand VALUES (2, 3);
INSERT INTO customer VALUES (1, 'alex@example.com', 'Alex', 'Taylor', '30 Sample Street', '860-555-0103', NULL, 70000);
INSERT INTO customer VALUES (2, 'sam@example.com', 'Sam', 'Lee', '40 Sample Street', '860-555-0104', NULL, 90000);
INSERT INTO plant VALUES (1, 'Demo Final Assembly', 'Example City', 'Germany', 'ASSEMBLY');
INSERT INTO plant VALUES (2, 'Demo Parts Works', 'Example City', 'Germany', 'PARTS');
INSERT INTO part VALUES (1, 'Brake Pad Set', 'Brakes', 80);
INSERT INTO part VALUES (2, 'Seat Assembly', 'Interior', 250);
INSERT INTO supplier VALUES (1, 'Demo Components', '860-555-0105', '50 Sample Street');
INSERT INTO model_part VALUES (101, 1, 2);
INSERT INTO model_part VALUES (102, 1, 2);
INSERT INTO model_part VALUES (103, 2, 2);
INSERT INTO supplier_supply VALUES (1, 101, 1);
INSERT INTO supplier_supply VALUES (1, 102, 1);
INSERT INTO plant_production VALUES (2, 103, 2);
INSERT INTO vehicle VALUES ('DEMO0000000000001', 101, 1, 1, 'Blue', 'Petrol', 'Automatic');
INSERT INTO vehicle VALUES ('DEMO0000000000002', 102, 2, 1, 'Black', 'Petrol', 'Automatic');
INSERT INTO vehicle VALUES ('DEMO0000000000003', 103, 4, 1, 'Silver', 'Petrol', 'Automatic');
INSERT INTO dealer_inventory VALUES ('DEMO0000000000001', 1, DATE '2026-11-01', DATE '2026-11-10');
INSERT INTO dealer_inventory VALUES ('DEMO0000000000002', 1, DATE '2026-11-02', NULL);
INSERT INTO dealer_inventory VALUES ('DEMO0000000000003', 2, DATE '2026-11-03', NULL);
INSERT INTO sale VALUES ('DEMO0000000000001', 1, 1, DATE '2026-11-09', 22000);
INSERT INTO sale VALUES ('DEMO0000000000003', 2, 1, DATE '2026-11-12', 85000);

-- Extra demo vehicles: five are already at dealers; two are ready to receive.
INSERT INTO vehicle VALUES ('DEMO0000000000004', 101, 1, 1, 'Red',    'Petrol', 'Automatic');
INSERT INTO vehicle VALUES ('DEMO0000000000005', 102, 3, 1, 'White',  'Petrol', 'Automatic');
INSERT INTO vehicle VALUES ('DEMO0000000000006', 103, 4, 1, 'Black',  'Petrol', 'Automatic');
INSERT INTO vehicle VALUES ('DEMO0000000000007', 103, 4, 1, 'Silver', 'Petrol', 'Automatic');
INSERT INTO vehicle VALUES ('DEMO0000000000008', 103, 4, 1, 'Red',    'Petrol', 'Manual');
INSERT INTO vehicle VALUES ('DEMO0000000000009', 103, 4, 1, 'Blue',   'Petrol', 'Automatic');
INSERT INTO vehicle VALUES ('DEMO0000000000010', 103, 4, 1, 'White',  'Petrol', 'Automatic');

-- Put five vehicles into dealer inventory.
INSERT INTO dealer_inventory VALUES ('DEMO0000000000004', 1, DATE '2026-11-15', NULL);
INSERT INTO dealer_inventory VALUES ('DEMO0000000000005', 1, DATE '2026-11-16', NULL);
INSERT INTO dealer_inventory VALUES ('DEMO0000000000006', 2, DATE '2026-11-17', NULL);
INSERT INTO dealer_inventory VALUES ('DEMO0000000000007', 2, DATE '2026-11-18', NULL);
INSERT INTO dealer_inventory VALUES ('DEMO0000000000008', 2, DATE '2026-11-19', NULL);

-- Add two more sales to customer purchase histories.
INSERT INTO sale VALUES ('DEMO0000000000004', 1, 2, DATE '2026-11-20', 23000);
INSERT INTO sale VALUES ('DEMO0000000000006', 2, 1, DATE '2026-11-21', 94000);



INSERT INTO customer VALUES
    (9001, 'jamie.park@example.com', 'Jamie', 'Park', '101 Demo Avenue', '860-555-0191', NULL, 82000);

INSERT INTO customer VALUES
    (9002, 'taylor.morgan@example.com', 'Taylor', 'Morgan', '202 Demo Avenue', '860-555-0192', NULL, 96000);

INSERT INTO customer VALUES
    (9003, 'riley.chen@example.com', 'Riley', 'Chen', '303 Demo Avenue', '860-555-0193', NULL, 110000);

INSERT INTO sale VALUES ('DEMO0000000000005', 1, 9001, DATE '2026-11-24', 27500);
INSERT INTO sale VALUES ('DEMO0000000000007', 2, 9002, DATE '2026-11-25', 88000);
INSERT INTO sale VALUES ('DEMO0000000000008', 2, 9001, DATE '2026-11-26', 91000);

COMMIT;