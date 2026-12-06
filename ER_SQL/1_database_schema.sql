-- Group 1 — independent tables
CREATE TABLE brand (
    brand_id NUMBER(10) PRIMARY KEY,
    brand_name VARCHAR2(100) NOT NULL UNIQUE,
    country_origin VARCHAR2(100)
);

CREATE TABLE body_style (
    style_id NUMBER(10) PRIMARY KEY,
    style_name VARCHAR2(60) NOT NULL UNIQUE
);

CREATE TABLE dealer (
    dealer_id NUMBER(10) PRIMARY KEY,
    dealer_name VARCHAR2(150) NOT NULL,
    address VARCHAR2(300),
    phone VARCHAR2(30),
    max_vehicle_capacity NUMBER(10) NOT NULL CHECK (max_vehicle_capacity >= 0)
);

CREATE TABLE customer (
    customer_id NUMBER(10) PRIMARY KEY,
    email VARCHAR2(254) UNIQUE,
    first_name VARCHAR2(100) NOT NULL,
    last_name VARCHAR2(100) NOT NULL,
    address VARCHAR2(300),
    phone VARCHAR2(30),
    gender VARCHAR2(50),
    annual_income NUMBER(14,2) CHECK (annual_income >= 0)
);

CREATE TABLE plant (
    plant_id NUMBER(10) PRIMARY KEY,
    plant_name VARCHAR2(150) NOT NULL,
    location_city VARCHAR2(100),
    location_country VARCHAR2(100),
    plant_type VARCHAR2(20) NOT NULL,
    CHECK (plant_type IN ('PARTS', 'ASSEMBLY', 'BOTH'))
);

CREATE TABLE part (
    part_id NUMBER(10) PRIMARY KEY,
    part_name VARCHAR2(150) NOT NULL,
    part_category VARCHAR2(100),
    part_cost NUMBER(12,2) CHECK (part_cost >= 0)
);

CREATE TABLE supplier (
    supplier_id NUMBER(10) PRIMARY KEY,
    supplier_name VARCHAR2(150) NOT NULL,
    contact_phone VARCHAR2(30),
    address VARCHAR2(300)
);

-- Group 2 — tables that reference Group 1
CREATE TABLE model (
    model_id NUMBER(10) PRIMARY KEY,
    brand_id NUMBER(10) NOT NULL REFERENCES brand(brand_id),
    model_name VARCHAR2(100) NOT NULL,
    model_year NUMBER(4) NOT NULL,
    UNIQUE (brand_id, model_name, model_year)
);

CREATE TABLE dealer_brand (
    dealer_id NUMBER(10) REFERENCES dealer(dealer_id),
    brand_id NUMBER(10) REFERENCES brand(brand_id),
    PRIMARY KEY (dealer_id, brand_id)
);

CREATE TABLE model_style (
    model_id NUMBER(10) REFERENCES model(model_id),
    style_id NUMBER(10) REFERENCES body_style(style_id),
    PRIMARY KEY (model_id, style_id)
);

CREATE TABLE model_part (
    model_id NUMBER(10) REFERENCES model(model_id),
    part_id NUMBER(10) REFERENCES part(part_id),
    quantity_per_model NUMBER(10) NOT NULL CHECK (quantity_per_model > 0),
    PRIMARY KEY (model_id, part_id)
);

-- Group 3 — supplier supply
CREATE TABLE supplier_supply (
	supplier_id NUMBER(10) REFERENCES supplier(supplier_id),
	model_id NUMBER(10),
	part_id NUMBER(10),
	PRIMARY KEY (supplier_id, model_id, part_id),
	FOREIGN KEY (model_id, part_id) REFERENCES model_part(model_id, part_id)
);

CREATE TABLE plant_production (
    plant_id NUMBER(10) REFERENCES plant(plant_id),
    model_id NUMBER(10),
    part_id NUMBER(10),
    PRIMARY KEY (plant_id, model_id, part_id),
    FOREIGN KEY (model_id, part_id)
        REFERENCES model_part(model_id, part_id)
);

CREATE TABLE vehicle (
	vin CHAR(17) PRIMARY KEY,
	model_id NUMBER(10) NOT NULL,
	style_id NUMBER(10) NOT NULL,
	assembly_plant_id NUMBER(10) NOT NULL REFERENCES plant(plant_id),
	color VARCHAR2(50) NOT NULL,
	engine VARCHAR2(100),
	transmission VARCHAR2(100),
	CHECK (LENGTH(TRIM(vin)) = 17),
	FOREIGN KEY (model_id, style_id) REFERENCES model_style(model_id, style_id)
);


-- Group 4 — inventory and  sales
CREATE TABLE dealer_inventory (
	vin CHAR(17) PRIMARY KEY REFERENCES vehicle(vin),
	dealer_id NUMBER(10) NOT NULL REFERENCES dealer(dealer_id),
	received_date DATE NOT NULL,
	departed_date DATE,
	UNIQUE (vin, dealer_id),
	CHECK (departed_date IS NULL OR departed_date >= received_date)
);

CREATE TABLE sale (
	vin CHAR(17) PRIMARY KEY,
	dealer_id NUMBER(10) NOT NULL,
	customer_id NUMBER(10) NOT NULL REFERENCES customer(customer_id),
	sale_date DATE NOT NULL,
	sale_price NUMBER(12,2) NOT NULL CHECK (sale_price >= 0),
	FOREIGN KEY (vin, dealer_id) REFERENCES dealer_inventory(vin, dealer_id)
);