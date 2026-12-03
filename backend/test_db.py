
from dotenv import load_dotenv
from sqlalchemy import create_engine, text
import os

load_dotenv()

DATABASE_URL = os.getenv("DATABASE_URL")

try:
    engine = create_engine(
        DATABASE_URL,
        pool_pre_ping=True
    )

    with engine.connect() as connection:
        result = connection.execute(text("SELECT 1"))

        print("DATABASE CONNECTED SUCCESSFULLY!")
        print("Result:", result.scalar())

except Exception as error:
    print("DATABASE CONNECTION FAILED!")
    print(error)
