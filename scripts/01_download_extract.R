# =============================================================================
# 01_download_extract.R
#
# PURPOSE
#   Download three Statistics Canada tables from the 24 June 2026 release
#   "Labour market outcomes for college and university graduates, 2010 to 2022"
#   and pull out the small set of rows used in the infographic.
#
#     37-10-0281-01  outcomes 2 years after graduation  (cohorts 2010-2022)
#     37-10-0279-01  outcomes 5 years after graduation  (cohorts 2010-2019)
#     37-10-0285-01  outcomes 10 years after graduation (cohorts 2010-2014)
#
# INPUT   Internet access to www150.statcan.gc.ca
# OUTPUT  rawdata/<pid>-eng.zip                 (untouched StatCan downloads)
#         data/elmlp_extract_coded.csv          (the extract, member-ID codes)
#
# NOTE ON HOW THE PROJECT COPY WAS MADE
#   The copy of data/elmlp_extract_coded.csv in this folder was produced on
#   2026-12-06 by the JavaScript in extract_in_browser.js (same rules as
#   below), because the cloud workspace could not reach statcan.gc.ca.
#   This R script applies the same rules. If StatCan has not revised the
#   tables, the file it writes should have the SHA-256 checksum recorded in
#   data/provenance.json. The filtering logic was tested on a small synthetic
#   file, but this script has NOT yet been run against the live StatCan files.
#
# RUN FROM  the statcan-infographic/ folder (set it as the working directory).
# PACKAGES  readr, dplyr, purrr, stringr, digest (all on CRAN)
# =============================================================================

library(readr)
library(dplyr)
library(purrr)
library(stringr)

# -----------------------------------------------------------------------------
# 1. Settings
# -----------------------------------------------------------------------------
# Product IDs (pid) of the three tables, and the most recent graduating cohort
# in each. For the latest cohort we keep full detail (fields of study, men and
# women); for earlier cohorts we keep only the overall totals (for trends).
tables <- tibble(
  pid    = c("37100281", "37100279", "37100285"),
  latest = c("2022",     "2019",     "2014")
)

# Member IDs to keep. StatCan's COORDINATE column lists, for every row, the
# member ID of each dimension in this order:
#   1 geography . 2 qualification . 3 field . 4 gender . 5 age group .
#   6 student status . 7 characteristic after graduation . 8 statistic
# The labels for these IDs are in data/member_labels.csv.
keep_quals  <- c(1, 4, 7, 9, 11, 12)        # total, college diploma, bachelor's,
                                            # professional, master's, doctoral
keep_fields <- c(1, 2, 4, 7, 16, 24, 28, 34, # total + the 12 top-level groupings
                 39, 47, 50, 56, 62)

dir.create("rawdata", showWarnings = FALSE)
dir.create("data",    showWarnings = FALSE)

# -----------------------------------------------------------------------------
# 2. Download each table's full CSV zip (skipped if already downloaded)
# -----------------------------------------------------------------------------
# StatCan serves each table as a zip holding <pid>.csv and <pid>_MetaData.csv.
zip_path <- function(pid) file.path("rawdata", paste0(pid, "-eng.zip"))

walk(tables$pid, function(pid) {
  if (!file.exists(zip_path(pid))) {
    url <- paste0("https://www150.statcan.gc.ca/n1/tbl/csv/", pid, "-eng.zip")
    message("Downloading ", url)
    options(timeout = 900)                  # the files are ~20 MB each
    download.file(url, zip_path(pid), mode = "wb")
  }
  # Print the checksum so it can be compared with data/provenance.json
  message(pid, " zip SHA-256: ", digest::digest(file = zip_path(pid), algo = "sha256"))
})

# -----------------------------------------------------------------------------
# 3. Read each big CSV in chunks and keep only the rows we need
# -----------------------------------------------------------------------------
# The 2-year table is ~635 MB once unzipped, so we read it 200,000 rows at a
# time and filter each chunk, instead of loading everything into memory.
filter_chunk <- function(df, latest_cohort) {
  df %>%
    # Split COORDINATE ("1.7.24.1.1.1.4.2") into one number per dimension
    mutate(parts = str_split(COORDINATE, fixed("."))) %>%
    mutate(
      geo = map_int(parts, ~ as.integer(.x[1])),
      q   = map_int(parts, ~ as.integer(.x[2])),
      fd  = map_int(parts, ~ as.integer(.x[3])),
      g   = map_int(parts, ~ as.integer(.x[4])),
      age = map_int(parts, ~ as.integer(.x[5])),
      sts = map_int(parts, ~ as.integer(.x[6])),
      ch  = map_int(parts, ~ as.integer(.x[7])),
      st  = map_int(parts, ~ as.integer(.x[8]))
    ) %>%
    filter(
      geo == 1,                 # Canada
      age == 1,                 # 15 to 64 years
      sts == 1,                 # Canadian and international students
      ch %in% c(1, 4),          # all graduates; graduates reporting employment income
      q  %in% keep_quals,
      fd %in% keep_fields,
      g == 1 | fd == 1,         # gender split only for the all-fields total
      # earlier cohorts: totals only; latest cohort: full detail
      REF_DATE == latest_cohort | (fd == 1 & g == 1)
    ) %>%
    select(yr = REF_DATE, q, fd, g, ch, st,
           val = VALUE, status = STATUS, sym = SYMBOL)
}

extract_table <- function(pid, latest_cohort) {
  message("Filtering ", pid, " ...")
  read_csv_chunked(
    unz(zip_path(pid), paste0(pid, ".csv")),
    callback   = DataFrameCallback$new(function(x, pos) filter_chunk(x, latest_cohort)),
    chunk_size = 200000,
    col_types  = cols(.default = col_character())   # keep values exactly as published
  ) %>%
    mutate(tbl = str_sub(pid, -4), .before = 1)
}

extract <- map2_dfr(tables$pid, tables$latest, extract_table)

# -----------------------------------------------------------------------------
# 4. Write the extract in the same layout as the project copy
# -----------------------------------------------------------------------------
# Missing values are written as empty fields, with no quoting, so that the
# checksum can be compared byte-for-byte with data/provenance.json.
out_file <- "data/elmlp_extract_coded.csv"
lines <- extract %>%
  mutate(across(everything(), ~ coalesce(as.character(.x), ""))) %>%
  pmap_chr(paste, sep = ",")
writeLines(c("tbl,yr,q,fd,g,ch,st,val,status,sym", lines), out_file, sep = "\n")
# remove the final newline so the bytes match the project copy
txt <- readChar(out_file, file.size(out_file), useBytes = TRUE)
writeChar(sub("\n$", "", txt), out_file, eos = NULL, useBytes = TRUE)

message("Wrote ", nrow(extract), " rows to ", out_file)
message("Extract SHA-256: ", digest::digest(file = out_file, algo = "sha256"))
