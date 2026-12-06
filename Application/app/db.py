from contextlib import contextmanager
import os

import oracledb


@contextmanager
def connection():
    conn = oracledb.connect(
        user=os.environ["DB_USER"],
        password=os.environ["DB_PASSWORD"],
        dsn=os.environ["DB_DSN"],
    )
    try:
        yield conn
    finally:
        conn.close()
