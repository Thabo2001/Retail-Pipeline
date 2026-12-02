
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




# Data Exploration 
#1 Check the shape of df, first row, column data types, and info
print(f"Shape: {df.shape}")
print(df.head())
print(df.sample(5))
print(df.dtypes) #data types of each column
print(df.info())

#1.2 Check if Order ID is unique 
print("Rows:", len(df))
print("Unique order_ids:", df["order_id"].nunique())
print("Blank order_ids:", (df["order_id"].str.strip() == "").sum())


#2 Check for missing values
missing_values = df.isnull().sum()
print(f"Missing values per column:\n{missing_values}")

#3 Duplicate values
exact_duplicates = df[df.duplicated(keep=False)]
print(f"Exact duplicate records: {df.duplicated().sum()}")

#Check duplicates on key columns (order_id, product_id)
key_dupes = df[df.duplicated(subset=["order_id", "product_id"], keep=False)]
print("Duplicate order_id + product_id:", len(key_dupes))



#4 Unexpected or invalid values or Unusual values that may require further investigation
# check if columns quantity, unit_price, discount have int64, float64 data types
#1. quantity
quantity =pd.to_numeric(df['quantity'], errors='coerce')  #check for values that can't be converted to numeric, and convert them to NaN
print(quantity.dtype)
print("Failed quantity conversions:", quantity.isna().sum()) #how many in quantity column failed to convert to numeric 
#2. unit_price
unit_price = pd.to_numeric(df['unit_price'], errors='coerce')  #check for values that can't be converted to numeric, and convert them to NaN
print(unit_price.dtype) 
print("Failed unit_price conversions:", unit_price.isna().sum()) #how many in unit_price column failed to convert to numeric    
print("unit_price <= 0:      ", (unit_price <= 0).sum())  #negative or zero values in unit_price column

#3. discount
discount = pd.to_numeric(df['discount'], errors='coerce')  #check for values that can't be converted to numeric, and convert them to NaN
print("Failed discount conversions:", discount.isna().sum())  #how many in discount column failed to convert to numeric
print("discount < 0 or > 1:  ", ((discount < 0) | (discount > 1)).sum()) #negative value or values above 1


# CREATE AN OUTPUT THAT PRINTS THESE AS DATA QUALITY ISSUES LOG 