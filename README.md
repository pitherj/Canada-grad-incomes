# Canadian graduates' earnings: infographic from Statistics Canada (24 June 2026 release)

Infographic built **only** from three Statistics Canada tables released in The Daily on
24 June 2026 ("Labour market outcomes for college and university graduates, 2010 to 2022"):

| Table | Measured | Cohorts used |
|---|---|---|
| 37-10-0281-01 | 2 years after graduation | 2010-2022 (trend), 2014 |
| 37-10-0279-01 | 5 years after graduation | 2019 (detail), 2014 |
| 37-10-0285-01 | 10 years after graduation | 2014 |

All values: Canada, ages 15-64, Canadian and international students, median employment
income of graduates reporting employment income, 2024 constant dollars.

## Pipeline

```mermaid
flowchart LR
    SC[("StatCan full-table zips<br/>37-10-0281, 0279, 0285")] --> S1["01_download_extract.R"]
    S1 --> RAW[/"rawdata/*.zip<br/>(untouched downloads)"/]
    S1 --> EX[/"data/elmlp_extract_coded.csv"/]
    EX --> S2["02_figure_data.R"]
    LAB[/"data/member_labels.csv<br/>(code-to-label lookup)"/] --> S2
    S2 --> FJ[/"data/figure_data.json"/]
    S2 --> FL[/"data/figure_data_long.csv<br/>(for checking)"/]
    FJ --> S3["03_build_page.R"]
    TPL[/"scripts/infographic_template.html"/] --> S3
    S3 --> OUT[/"output/index.html<br/>(the infographic)"/]
```

1. `scripts/01_download_extract.R` downloads the three zips into `rawdata/` and keeps only the
   rows used. **Status:** tested on a synthetic file only; not yet run on the live StatCan files.
   The project copy of the extract was made on 2026-12-06 with `scripts/extract_in_browser.js`
   (same rules), because the cloud workspace could not reach statcan.gc.ca. Its SHA-256 is in
   `data/provenance.json`; 01 prints the checksum so you can compare.
2. `scripts/02_figure_data.R` labels the extract and builds the data for each chart.
3. `scripts/03_build_page.R` pastes that data into `scripts/infographic_template.html`.

Re-run 02 and 03 whenever 01 is re-run (e.g., after a StatCan revision).
Run all scripts from this folder. Packages: readr, dplyr, tidyr, purrr, stringr, jsonlite, digest.
