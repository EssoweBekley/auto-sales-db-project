import os

from dotenv import load_dotenv

load_dotenv()


class Config:
    SECRET_KEY = os.getenv("APP_SECRET", "local-demo-only-change-me")
    DEBUG = os.getenv("FLASK_DEBUG", "true").lower() == "true"
    DEMO_DEALER_PASSWORD = os.getenv("DEMO_DEALER_PASSWORD", "dealer123")
