#Ingestion of the csv file into the raw table in MySQL
import os, sys
import csv 
import mysql.connector
from mysql.connector import Error
from dotenv import load_dotenv
from sqlalchemy import create_engine
from sqlalchemy.engine import URL
from sqlalchemy.exc import SQLAlchemyError



#Read the CSV file 
import pandas as pd
file_path = 'C:\\Users\\kelra\\Documents\\Retail-Pipeline\\data\\retaildata.csv'
df = pd.read_csv(file_path, keep_default_na=False) #added keep_default_na=False to prevent empty strings from being converted to NaN

#Test if data is loaded
if df is not None and not df.empty:
    print("SUCCESS: CSV file has been successfully read.")
    print(f"Records loaded: {len(df)}") #no of records
    print(f"Columns loaded: {len(df.columns)}") #no of columns
else:
    print("WARNING: CSV file was read, but contains no records.")   


#Obtain MySQL credentials and setup connection to MySQL database
load_dotenv() #load environment variables from .env file
DB_HOST = os.getenv('DB_HOST')
DB_PORT = os.getenv('DB_PORT', 3306) #default port for MySQL is 3306
DB_USER = os.getenv('DB_USER')
DB_PASSWORD = os.getenv('DB_PASSWORD')
DB_NAME = os.getenv('DB_NAME')

#Create a URL connection string for SQLAlchemy
url = URL.create(
    "mysql+mysqlconnector",
    username=DB_USER,
    password=DB_PASSWORD,
    host=DB_HOST,
    port= int(DB_PORT),
    database=DB_NAME
)

#Create an engine that will test if connection is successful before attempting to write to the database
engine = create_engine(url, pool_pre_ping=True)
db_table= 'raw_retail'
chunk_size = 1000                  #number of records to write to the database at a time -- why 1000?

#LOAD THE DATA TO THE MYSQL TABLE
def load_csv_to_mysql():
    try:
        # Empty cells become NaN; convert to None so MySQL receives NULL
        df = pd.read_csv(file_path, dtype=str, keep_default_na=False) #added keep_default_na=False to prevent empty strings from being converted to NaN
        if df.empty:
            print("WARNING: CSV file was read, but contains no records.")
            return

        # engine.begin() commits on success and rolls back on any error -- key alchemy feature to ensure data integrity
        with engine.begin() as conn:
            df.to_sql(
                name=db_table,
                con=conn,
                if_exists="append",  # keep the existing table, just add rows
                index=False,
                chunksize=chunk_size,  # number of records to write to the database at a time
                method="multi",      # multi-row INSERTs, faster than one per row
            )

        print(f"Inserted {len(df)} rows into {db_table}.")

    except FileNotFoundError:
        sys.exit(f"CSV file not found: {file_path}")
    except SQLAlchemyError as e:
        sys.exit(f"Database error: {e}")
    finally:
        engine.dispose()

if __name__ == "__main__":
    load_csv_to_mysql()