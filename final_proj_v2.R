

title: "Impacts of Biochar on corn crops in Sourthern Idaho"
author: "Brian Hoff"
date: "`r Sys.Date()`"
output:
  html_document:
  toc: true
toc_float: true
number_sections: true
code_folding: show
theme: flatly
---
  
```
{r setup, include = FALSE}
knitr::opts_chunk$set(echo = TRUE, message = FALSE, warning = FALSE,
                      fig.width = 8, fig.height = 5)

library(DBI)
library(RSQLite)
library(tidyverse)
library(lubridate)
library(dm)          # ERD drawing (also needs DiagrammeR installed)
```

# Project description

## The data

<!-- TODO: replace with your own description -->
  These data come from Chapter 1 of my thesis research on biochar soil amendments.
Twenty-four field plots (located by UTM coordinates) each received one of eight
biochar treatments (A–H). Every plot was sampled on three dates, giving 72 soil
samples. Each sample was measured for:
  
  * **Gravimetric water content** – field-moist vs. oven-dry weight of soil in a tin.
* **Water holding capacity (WHC)** – saturated vs. oven-dry weight of soil in a tin.
* **Carbon mineralization** – CO~2~-C respired during a 28-day incubation, measured on days 0, 7, 14, 21, and 28.

## Objectives

1. Build a relational database that stores the treatment, site, sampling, and lab measurement data without redundancy.
2. Describe how gravimetric moisture and WHC vary among biochar treatments and across sampling dates.
3. Compare carbon mineralization trajectories across treatments over the 28-day incubation.

# Database design

| Table | One row per… | Key | Links to |
  |---|---|---|---|
  | `treatments` | biochar treatment (8) | `trt_id` (A–H) | — |
  | `sample_site` | field plot (24) | `plot` | `treatments` |
  | `sampling` | soil sample (72) | `sample_id` | `sample_site` |
  | `gravimetric` | gravimetric measurement | `measurement_event` | `sampling` |
  | `water_holding_capacity` | WHC measurement | `measurement_event` | `sampling` |
  | `carbon_mineralization` | CO~2~ reading (one per incubation day) | `cmin_id` | `sampling` |
  
  Design notes:
  
* Each plot keeps the same treatment for the whole study, so `trt_id` is stored once per plot in `sample_site` rather than repeated on every sample. A sample's treatment is found by joining `sampling → sample_site → treatments`.
* Sample IDs encode the sampling round: 1001–1024 are round 1, 2001–2024 round 2, 3001–3024 round 3, and the last two digits are the plot number.
* Weights, coordinates, application rates, and CO~2~ values are stored as `REAL` because they are decimal measurements.
* Dates are stored as ISO-8601 text (`YYYY-MM-DD`) because SQLite has no date type and ISO dates sort correctly.
* Carbon mineralization is stored in **long format** (one row per sample × day) instead of one column per day, which removes a repeating group of columns and is the shape `ggplot2` wants.
* Derived values (moisture %, WHC %) are **not** stored; they are calculated from the raw weights in R so they can never get out of sync with them.

## Build the database

```{r build-db}
db_path <- "final_project.db"     # relative path, so the Rmd knits on any computer

# Start fresh every knit so the document is reproducible
if (file.exists(db_path)) file.remove(db_path)

db <- dbConnect(RSQLite::SQLite(), db_path)
dbExecute(db, "PRAGMA foreign_keys = ON;")

dbExecute(db, "CREATE TABLE treatments (
  trt_id       TEXT PRIMARY KEY,
  trt_type     TEXT NOT NULL,
  app_rate     REAL,
  description  TEXT);")

dbExecute(db, "CREATE TABLE sample_site (
  plot    INTEGER PRIMARY KEY,
  trt_id  TEXT NOT NULL,
  utm_x   REAL,
  utm_y   REAL,
  FOREIGN KEY (trt_id) REFERENCES treatments(trt_id));")

dbExecute(db, "CREATE TABLE sampling (
  sample_id       INTEGER PRIMARY KEY,
  plot            INTEGER NOT NULL,
  sampling_round  INTEGER NOT NULL,
  sample_date     TEXT,
  FOREIGN KEY (plot) REFERENCES sample_site(plot));")

dbExecute(db, "CREATE TABLE gravimetric (
  measurement_event  TEXT PRIMARY KEY NOT NULL,
  sample_id          INTEGER NOT NULL,
  start_date         TEXT,
  tin_wt             REAL,
  field_wt           REAL,
  dry_wt             REAL,
  FOREIGN KEY (sample_id) REFERENCES sampling(sample_id));")

dbExecute(db, "CREATE TABLE water_holding_capacity (
  measurement_event  TEXT PRIMARY KEY NOT NULL,
  sample_id          INTEGER NOT NULL,
  start_date         TEXT,
  tin_wt             REAL,
  wet_wt             REAL,
  dry_wt             REAL,
  FOREIGN KEY (sample_id) REFERENCES sampling(sample_id));")

dbExecute(db, "CREATE TABLE carbon_mineralization (
  cmin_id            INTEGER PRIMARY KEY,
  measurement_event  TEXT NOT NULL,
  sample_id          INTEGER NOT NULL,
  start_date         TEXT,
  day                INTEGER NOT NULL,
  co2_c              REAL,
  UNIQUE (measurement_event, day),
  FOREIGN KEY (sample_id) REFERENCES sampling(sample_id));")

dbListTables(db)
```

## Entity-relationship diagram

```{r erd, fig.height = 6}
erd <- dm_from_con(db, learn_keys = FALSE) %>%
  dm_add_pk(treatments, trt_id) %>%
  dm_add_pk(sample_site, plot) %>%
  dm_add_pk(sampling, sample_id) %>%
  dm_add_pk(gravimetric, measurement_event) %>%
  dm_add_pk(water_holding_capacity, measurement_event) %>%
  dm_add_pk(carbon_mineralization, cmin_id) %>%
  dm_add_fk(sample_site, trt_id, treatments) %>%
  dm_add_fk(sampling, plot, sample_site) %>%
  dm_add_fk(gravimetric, sample_id, sampling) %>%
  dm_add_fk(water_holding_capacity, sample_id, sampling) %>%
  dm_add_fk(carbon_mineralization, sample_id, sampling)

dm_draw(erd, view_type = "all", rankdir = "LR")
```

<!-- Alternative: draw the ERD at dbdiagram.io or draw.io, save it as erd.png,
     and replace the chunk above with: knitr::include_graphics("erd.png") -->

# Building and cleaning the data

## Study design tables (entered directly in R)

The treatment, plot, and sampling tables are small and fixed by the study design,
so they are typed in here rather than read from files.

```{r treatments}
# TODO: fill in trt_type, app_rate (and units in the description), and descriptions
treatments <- tribble(
  ~trt_id, ~trt_type,   ~app_rate, ~description,
  "A",     "control",    0,        "No biochar",
  "B",     "TODO",       0,        "TODO",
  "C",     "TODO",       0,        "TODO",
  "D",     "TODO",       0,        "TODO",
  "E",     "TODO",       0,        "TODO",
  "F",     "TODO",       0,        "TODO",
  "G",     "TODO",       0,        "TODO",
  "H",     "TODO",       0,        "TODO"
)

treatments
```

```{r sample-site}
# TODO: enter the treatment letter and UTM coordinates for plots 1-24, in plot order
sample_site <- tibble(
  plot   = 1:24,
  trt_id = c("A","B","C","D","E","F","G","H",
             "A","B","C","D","E","F","G","H",
             "A","B","C","D","E","F","G","H"),
  utm_x  = NA_real_,   # replace with c(...) of 24 eastings
  utm_y  = NA_real_    # replace with c(...) of 24 northings
)

sample_site
```

```{r sampling}
# TODO: enter the three field sampling dates
sampling_rounds <- tibble(
  sampling_round = 1:3,
  sample_date    = c("2025-05-01", "2025-07-01", "2025-09-01")
)

# Every plot x every round = 72 samples; ID = round * 1000 + plot (e.g. 2017)
sampling <- expand_grid(sampling_round = 1:3, plot = 1:24) %>%
  left_join(sampling_rounds, by = "sampling_round") %>%
  mutate(sample_id = sampling_round * 1000 + plot) %>%
  select(sample_id, plot, sampling_round, sample_date)

head(sampling)
```

Checks that the design tables are complete and consistent:

```{r design-checks}
stopifnot(
  nrow(treatments) == 8,
  nrow(sample_site) == 24,
  nrow(sampling) == 72,
  all(sample_site$trt_id %in% treatments$trt_id),
  !anyDuplicated(sampling$sample_id)
)

count(sample_site, trt_id)   # 3 plots per treatment
```

## Lab measurement tables (3 CSV files each)

Each lab measurement was run three times, once per sampling round, so each
has three CSV files. `read_csv()` accepts a vector of file names and stacks
them into one table; `id = "source_file"` records which file each row came from.

```{r read-raw}
# TODO: update the file names to match yours (keep the files in data/ next to this .Rmd)
grav_files <- c("data/gravimetric_1.csv", "data/gravimetric_2.csv", "data/gravimetric_3.csv")
whc_files  <- c("data/whc_1.csv",         "data/whc_2.csv",         "data/whc_3.csv")
cmin_files <- c("data/cmin_1.csv",        "data/cmin_2.csv",        "data/cmin_3.csv")

raw_grav <- read_csv(grav_files, id = "source_file")
raw_whc  <- read_csv(whc_files,  id = "source_file")
raw_cmin <- read_csv(cmin_files, id = "source_file")

count(raw_grav, source_file)   # should be 24 rows per file
glimpse(raw_cmin)
```

A helper standardizes column names (lowercase, underscores) so they match the database:

```{r helpers}
clean_names_simple <- function(df) {
  df %>%
    rename_with(~ .x %>%
                  str_trim() %>%
                  str_to_lower() %>%
                  str_replace_all("[^a-z0-9]+", "_") %>%
                  str_remove("_$"))
}

# Convert whatever date format the spreadsheet used into ISO text.
# TODO: switch mdy() to dmy() or ymd() if your dates are written differently.
to_iso <- function(x) as.character(mdy(x))
```

`measurement_event` is built from the sample ID (e.g. `GRAV-2017`), so it is
unique across all three files without any extra bookkeeping.

```{r clean-tables}
gravimetric <- raw_grav %>%
  clean_names_simple() %>%
  filter(!is.na(sample_id)) %>%
  mutate(sample_id         = as.integer(sample_id),
         measurement_event = paste0("GRAV-", sample_id),
         start_date        = to_iso(start_date)) %>%
  select(measurement_event, sample_id, start_date, tin_wt, field_wt, dry_wt)

water_holding_capacity <- raw_whc %>%
  clean_names_simple() %>%
  filter(!is.na(sample_id)) %>%
  mutate(sample_id         = as.integer(sample_id),
         measurement_event = paste0("WHC-", sample_id),
         start_date        = to_iso(start_date)) %>%
  select(measurement_event, sample_id, start_date, tin_wt, wet_wt, dry_wt)

# Wide (cmin0 ... cmin28) -> long (one row per sample x day)
carbon_mineralization <- raw_cmin %>%
  clean_names_simple() %>%
  filter(!is.na(sample_id)) %>%
  mutate(sample_id         = as.integer(sample_id),
         measurement_event = paste0("CMIN-", sample_id),
         start_date        = to_iso(start_date)) %>%
  pivot_longer(cols = starts_with("cmin"),
               names_to = "day",
               names_prefix = "cmin",
               names_transform = list(day = as.integer),
               values_to = "co2_c") %>%
  select(measurement_event, sample_id, start_date, day, co2_c)

head(carbon_mineralization)
```

## Quality checks before loading

```{r qc}
# Every measurement must point to a real sample (empty = good)
anti_join(gravimetric, sampling, by = "sample_id")
anti_join(water_holding_capacity, sampling, by = "sample_id")
anti_join(carbon_mineralization, sampling, by = "sample_id")

# Each sample should be measured once (empty = good)
gravimetric %>% count(sample_id) %>% filter(n > 1)
water_holding_capacity %>% count(sample_id) %>% filter(n > 1)

# Physically impossible weights (empty = good)
gravimetric %>% filter(dry_wt > field_wt)
water_holding_capacity %>% filter(dry_wt > wet_wt)
```

# Populating the database

Parent tables go in first so that the foreign keys in the child tables have something to point to.

```{r populate}
dbWriteTable(db, "treatments",             treatments,             append = TRUE)
dbWriteTable(db, "sample_site",            sample_site,            append = TRUE)
dbWriteTable(db, "sampling",               sampling,               append = TRUE)
dbWriteTable(db, "gravimetric",            gravimetric,            append = TRUE)
dbWriteTable(db, "water_holding_capacity", water_holding_capacity, append = TRUE)
dbWriteTable(db, "carbon_mineralization",  carbon_mineralization,  append = TRUE)

# Row counts per table
map_dfr(dbListTables(db), ~ tibble(
  table = .x,
  rows  = dbGetQuery(db, paste("SELECT COUNT(*) AS n FROM", .x))$n
))
```

# Exploratory analysis

Each query joins a measurement table back to its sample, plot, and treatment;
derived variables are then computed in R.

```{r query-data}
sample_info <- "
  JOIN sampling    s  ON m.sample_id = s.sample_id
  JOIN sample_site ss ON s.plot      = ss.plot
  JOIN treatments  t  ON ss.trt_id   = t.trt_id"

grav <- dbGetQuery(db, paste(
  "SELECT m.*, s.plot, s.sampling_round, s.sample_date, t.trt_id, t.trt_type, t.app_rate
   FROM gravimetric m", sample_info)) %>%
  mutate(moisture_pct = 100 * (field_wt - dry_wt) / (dry_wt - tin_wt))

whc <- dbGetQuery(db, paste(
  "SELECT m.*, s.plot, s.sampling_round, s.sample_date, t.trt_id, t.trt_type, t.app_rate
   FROM water_holding_capacity m", sample_info)) %>%
  mutate(whc_pct = 100 * (wet_wt - dry_wt) / (dry_wt - tin_wt))

cmin <- dbGetQuery(db, paste(
  "SELECT m.*, s.plot, s.sampling_round, s.sample_date, t.trt_id, t.trt_type, t.app_rate
   FROM carbon_mineralization m", sample_info))
```

## Sampling design

```{r design-summary}
dbGetQuery(db, "
  SELECT t.trt_id, t.trt_type, t.app_rate,
         COUNT(DISTINCT ss.plot)    AS n_plots,
         COUNT(DISTINCT s.sample_id) AS n_samples
  FROM treatments t
  LEFT JOIN sample_site ss ON t.trt_id = ss.trt_id
  LEFT JOIN sampling    s  ON ss.plot  = s.plot
  GROUP BY t.trt_id
  ORDER BY t.trt_id;")
```

## Gravimetric moisture and WHC by treatment

```{r water-summary}
se <- function(x) sd(x, na.rm = TRUE) / sqrt(sum(!is.na(x)))

grav_summary <- grav %>%
  group_by(trt_id, trt_type, sampling_round) %>%
  summarise(n = n(),
            mean_moisture = mean(moisture_pct, na.rm = TRUE),
            se_moisture   = se(moisture_pct),
            .groups = "drop")

whc_summary <- whc %>%
  group_by(trt_id, trt_type) %>%
  summarise(n = n(),
            mean_whc = mean(whc_pct, na.rm = TRUE),
            se_whc   = se(whc_pct),
            .groups = "drop")

knitr::kable(grav_summary, digits = 2,
             caption = "Gravimetric water content (%) by treatment and sampling round")
knitr::kable(whc_summary, digits = 2,
             caption = "Water holding capacity (%) by treatment, all rounds")
```

## Carbon mineralization

<!-- TODO: say whether cmin values are cumulative or per-interval, and their units -->

```{r cmin-summary}
cmin_summary <- cmin %>%
  group_by(trt_id, trt_type, day) %>%
  summarise(n = n(),
            mean_co2 = mean(co2_c, na.rm = TRUE),
            se_co2   = se(co2_c),
            .groups = "drop")

cmin_summary %>%
  filter(day == max(day)) %>%
  arrange(desc(mean_co2)) %>%
  knitr::kable(digits = 2, caption = "CO2-C on the final incubation day")
```

# Visualizations

```{r theme}
theme_set(theme_minimal(base_size = 13) +
            theme(panel.grid.minor = element_blank(),
                  legend.position  = "top"))
```

## Plot layout

```{r map, fig.height = 5}
sample_site %>%
  ggplot(aes(utm_x, utm_y)) +
  geom_point(size = 7, colour = "grey85") +
  geom_text(aes(label = trt_id), fontface = "bold") +
  geom_text(aes(label = plot), nudge_y = 4, size = 3, colour = "grey40") +
  coord_equal() +
  labs(x = "UTM easting (m)", y = "UTM northing (m)",
       title = "Plot layout (letters = treatment, small numbers = plot)")
```

## Gravimetric moisture by treatment and date

```{r moisture-plot}
ggplot(grav, aes(trt_id, moisture_pct)) +
  geom_boxplot(outlier.shape = NA, width = 0.5, colour = "grey40") +
  geom_jitter(width = 0.1, size = 2, alpha = 0.7, colour = "#2a6f97") +
  facet_wrap(~ sample_date, nrow = 1) +
  labs(x = "Treatment", y = "Gravimetric water content (%)",
       title = "Field moisture across biochar treatments and sampling dates")
```

## Water holding capacity by treatment

```{r whc-plot}
ggplot(whc_summary, aes(trt_id, mean_whc)) +
  geom_col(fill = "#2a6f97", width = 0.6) +
  geom_errorbar(aes(ymin = mean_whc - se_whc, ymax = mean_whc + se_whc),
                width = 0.2) +
  labs(x = "Treatment", y = "Water holding capacity (%, mean ± SE)",
       title = "Water holding capacity by biochar treatment")
```

## Carbon mineralization over the incubation

```{r cmin-plot}
ggplot(cmin_summary, aes(day, mean_co2)) +
  geom_line(linewidth = 1, colour = "#2a6f97") +
  geom_point(size = 2.5, colour = "#2a6f97") +
  geom_errorbar(aes(ymin = mean_co2 - se_co2, ymax = mean_co2 + se_co2),
                width = 1, colour = "#2a6f97") +
  facet_wrap(~ trt_id, nrow = 2) +
  scale_x_continuous(breaks = c(0, 7, 14, 21, 28)) +
  labs(x = "Incubation day", y = expression(CO[2]*"-C (mean ± SE)"),
       title = "Carbon mineralization during the 28-day incubation, by treatment")
```

# Conclusions

<!-- TODO: 1–2 short paragraphs answering each objective using the tables and figures above. -->

```{r disconnect, include = FALSE}
dbDisconnect(db)
```