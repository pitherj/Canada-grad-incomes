# Canadian graduates' earnings: infographics from Statistics Canada data

**Website:** https://pitherj.github.io/Canada-grad-incomes/ (published with GitHub Pages from the `docs/` folder)

The first infographic, [Graduates' earnings by credential and field](https://pitherj.github.io/Canada-grad-incomes/grad-earnings/),
is built **only** from three Statistics Canada tables released in The Daily on
24 June 2026 ("Labour market outcomes for college and university graduates, 2010 to 2022"):

| Table | Measured | Cohorts used |
|---|---|---|
| 37-10-0281-01 | 2 years after graduation | 2010-2022 (trend), 2014 |
| 37-10-0279-01 | 5 years after graduation | 2019 (detail), 2014 |
| 37-10-0285-01 | 10 years after graduation | 2014 |

All values: Canada, ages 15-64, Canadian and international students, median employment
income of graduates reporting employment income, 2024 constant dollars.

## Folder layout

```
.
├── README.md
├── LICENSE                       MIT licence for the code
├── data/
│   ├── elmlp_extract_coded.csv   rows kept from the 3 StatCan tables (member-ID codes)
│   ├── member_labels.csv         code-to-label lookup (made by hand from StatCan metadata)
│   ├── provenance.json           source URLs, access date, checksums, verification
│   ├── figure_data.json          numbers drawn on the infographic
│   └── figure_data_long.csv      same numbers, one row each, for checking
├── scripts/
│   ├── 01_download_extract.R     downloads the tables, keeps the rows used
│   ├── 02_figure_data.R          labels rows, builds each chart's data
│   ├── 03_build_page.R           puts that data into the page template
│   ├── infographic_template.html page design, with a placeholder for the data
│   └── extract_in_browser.js     record of the first (in-browser) extraction
├── docs/                         everything GitHub Pages publishes
│   ├── index.html                landing page listing each infographic (edited by hand)
│   └── grad-earnings/
│       └── index.html            the infographic (written by 03_build_page.R)
└── rawdata/                      StatCan zips from script 01 (not in Git; see .gitignore)
```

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
    S3 --> OUT[/"docs/grad-earnings/index.html<br/>(the infographic)"/]
    OUT -.-> WEB(["GitHub Pages website"])
    IDX[/"docs/index.html<br/>(landing page)"/] -.-> WEB
```

1. `scripts/01_download_extract.R` downloads the three zips into `rawdata/` and keeps only the
   rows used. The first extract (2026-12-06) was made with `scripts/extract_in_browser.js`
   (same rules). **Verified 2026-12-06:** running script 01 on the live StatCan files reproduced
   that extract byte for byte; the zip and extract SHA-256 checksums are in `data/provenance.json`.
2. `scripts/02_figure_data.R` labels the extract and builds the data for each chart.
3. `scripts/03_build_page.R` pastes that data into `scripts/infographic_template.html` and writes
   `docs/grad-earnings/index.html`.

Re-run 02 and 03 whenever 01 is re-run (e.g., after a StatCan revision).
Run all scripts from this folder. Packages: readr, dplyr, tidyr, purrr, stringr, jsonlite, digest.

## Design notes

- The pages present data only: neutral titles, values, sources and method notes, with no interpretive text.
- Colours use the Okabe-Ito colour-blind-safe palette. Each series also has its own marker shape
  (diamond, circle, square, triangle, plus) and a direct or legend label, so colour is never the only cue.
  Palettes were checked for colour-vision-deficiency separation with a validation script (light and dark modes).

## Website (GitHub Pages)

GitHub Pages serves the `docs/` folder of the `main` branch as a website. The landing page
(`docs/index.html`) links to each infographic. To add another infographic, give it its own
subfolder (e.g. `docs/new-topic/index.html`) and add a matching link block to `docs/index.html`.
Pushing changes to `main` updates the site within a few minutes.

## Data licence and attribution

Adapted from Statistics Canada, Tables 37-10-0281-01, 37-10-0279-01 and 37-10-0285-01
(graduating classes 2010 to 2022), released 24 June 2026. This does not constitute an
endorsement by Statistics Canada of this product. Data used under the
[Statistics Canada Open Licence](https://www.statcan.gc.ca/en/terms-conditions/open-licence).
The code in this repository is under the MIT licence (see `LICENSE`).
