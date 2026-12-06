# Automobile Sales Demo App

A small Flask application for the CSE 4701 Oracle automobile-sales project. It demonstrates customer registration and account updates, safe customer deletion, purchase history, demo dealer login, inventory viewing and updates, capacity-checked vehicle arrivals, and staff-recorded sales.

## Project layout

```text
Final Project/
├── Application/                  # Flask app, templates, requirements, local .env
│   ├── app.py                    # Run the development server
│   ├── .env.example              # Safe template; copy to .env and fill locally
│   └── app/                      # Config, Oracle connection, routes, templates
├── ER_SQL/
│   ├── 1_database_schema.sql     # Oracle schema setup
│   ├── 2_sample_data.sql         # Fictional sample records
│   └── application_queries.sql   # Printable app SQL reference
├── documents/                    # Course PDFs and exported ER diagrams
├── ER.jpeg                       # ER diagram
└── .gitignore                    # Excludes .env and Python artifacts
```

## Oracle setup

Run these scripts in order in Oracle SQL Developer:

1. `ER_SQL/1_database_schema.sql`
2. `ER_SQL/2_sample_data.sql` (once, for fictional demo data)

`ER_SQL/application_queries.sql` is a printable reference, not a batch script to run.

## Run the Flask app

Create and activate a Python virtual environment using the steps for your operating system, then install the app requirements:

```text
pip install -r Application/requirements.txt
```

Copy `Application/.env.example` to `Application/.env` and fill it in locally with your Oracle username and password, `DB_DSN=localhost:1521/FREE`, an `APP_SECRET`, and a local demo dealer password. Keep `.env` private; the root `.gitignore` excludes it. `.env.example` contains placeholders only and is safe to push.

Start the app from the `Application` folder:

```text
python app.py
```

Then open <http://127.0.0.1:5000>.

## Notes

- Inventory arrival locks the dealer row while checking capacity, then inserts in the same transaction.
- Recording a sale locks and rechecks the active inventory row, then inserts into `SALE`; it does not mark the vehicle as departed.
- A vehicle must already exist in `VEHICLE` before it can be received into dealer inventory.
- Dealer sign-in is shared demo authentication, not employee authentication; the schema has no employee table.
- Do not push `Application/.env`, database credentials, or `.venv`. The root `.gitignore` excludes local environment and Python cache files.
