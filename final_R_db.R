# Final Project database ####

library(DBI)
library(RSQLite)

# Connect (creates the file if it doesn't exist)
db <- dbConnect(RSQLite::SQLite(), "C:/Users/bjhof/Documents/Chp1_Biochar/final_project.db")

dbExecute(db, "PRAGMA foreign_keys = ON;")

dbExecute(db, "DROP TABLE IF EXISTS carbon_mineralization;")
dbExecute(db, "DROP TABLE IF EXISTS water_holding_capacity;")
dbExecute(db, "DROP TABLE IF EXISTS gravimetric;")

## Treatments ####
dbExecute(db, "CREATE TABLE treatments (
  trt_id    INTEGER PRIMARY KEY,
  trt_type  VARCHAR(30),
  app_rate  INTEGER);")

## Sample Site ####
dbExecute(db, "CREATE TABLE sample_site (
  plot   INTEGER PRIMARY KEY,
  utm_x  INTEGER,
  utm_y  INTEGER);")

## Sampling ####
dbExecute(db, "CREATE TABLE sampling (
  sample_id    INTEGER PRIMARY KEY,
  trt_id       INTEGER,
  plot         INTEGER,
  sample_date  VARCHAR(15),
  FOREIGN KEY (trt_id) REFERENCES treatments(trt_id),
  FOREIGN KEY (plot)   REFERENCES sample_site(plot));")

### Gravimetric ####
dbExecute(db, "CREATE TABLE gravimetric (
  measurement_event  VARCHAR(10) PRIMARY KEY NOT NULL,
  sample_id          INTEGER,
  start_date         VARCHAR(15),
  tin_wt             INTEGER,
  field_wt           INTEGER,
  dry_wt             INTEGER,
  FOREIGN KEY (sample_id) REFERENCES sampling(sample_id));")

### Water Holding Capacity ####
dbExecute(db, "CREATE TABLE water_holding_capacity (
  measurement_event  VARCHAR(10) PRIMARY KEY NOT NULL,
  sample_id          INTEGER,
  start_date         VARCHAR(15),
  tin_wt             INTEGER,
  wet_wt             INTEGER,
  dry_wt             INTEGER,
  FOREIGN KEY (sample_id) REFERENCES sampling(sample_id));")

### Carbon Mineralization ####
dbExecute(db, "CREATE TABLE carbon_mineralization (
  measurement_event  VARCHAR(10) PRIMARY KEY NOT NULL,
  sample_id          INTEGER,
  start_date         VARCHAR(15),
  cmin0              INTEGER,
  cmin7              INTEGER,
  cmin14             INTEGER,
  cmin21             INTEGER,
  cmin28             INTEGER,
  FOREIGN KEY (sample_id) REFERENCES sampling(sample_id));")

# Check what was built
dbListTables(db)

dbDisconnect(db)