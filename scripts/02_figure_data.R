# =============================================================================
# 02_figure_data.R
#
# PURPOSE
#   Turn the coded extract (data/elmlp_extract_coded.csv) into the small,
#   labelled data sets drawn in the infographic, and save them as one JSON
#   file that the infographic page reads.
#
# INPUT   data/elmlp_extract_coded.csv   (from 01_download_extract.R)
#         data/member_labels.csv         (code -> label lookup)
# OUTPUT  data/figure_data.json          (embedded in output/index.html)
#         data/figure_data_long.csv      (same numbers, one row per value,
#                                         for checking in a spreadsheet)
#
# RUN FROM  the statcan-infographic/ folder.
# PACKAGES  readr, dplyr, tidyr, jsonlite
#
# Every number in the infographic comes from this script; nothing is typed in
# by hand. All incomes are medians in 2024 constant dollars (as published).
# =============================================================================

library(readr)
library(dplyr)
library(tidyr)
library(jsonlite)

# -----------------------------------------------------------------------------
# 1. Read the extract and attach readable labels
# -----------------------------------------------------------------------------
x <- read_csv("data/elmlp_extract_coded.csv",
              col_types = cols(tbl = "c", yr = "i", q = "i", fd = "i", g = "i",
                               ch = "i", st = "i", val = "d",
                               status = "c", sym = "c"))
labs <- read_csv("data/member_labels.csv", col_types = cols(.default = "c")) %>%
  mutate(member_id = as.integer(member_id))

lab <- function(d) labs %>% filter(dim == d) %>% select(member_id, label)

# Short, plain-language names for the qualifications shown
qual_short <- tibble(
  q = c(4L, 7L, 9L, 11L, 12L),
  qual = c("College diploma", "Bachelor's", "Professional degree",
           "Master's", "Doctorate")
)

# Which table measures how many years after graduation
years_after <- tibble(tbl = c("0281", "0279", "0285"), years_after = c(2L, 5L, 10L))

x <- x %>%
  left_join(qual_short, by = "q") %>%
  left_join(lab("3") %>% rename(fd = member_id, field = label), by = "fd") %>%
  left_join(lab("4") %>% rename(g = member_id, gender = label), by = "g") %>%
  left_join(years_after, by = "tbl")

# Two handy subsets:
#  med = median employment income of graduates reporting employment income
#  n   = number of graduates reporting employment income (the group the median
#        describes); used to flag small groups
med <- x %>% filter(ch == 4, st == 2)
n   <- x %>% filter(ch == 4, st == 1) %>% select(tbl, yr, q, fd, g, n = val)
med <- med %>% left_join(n, by = c("tbl", "yr", "q", "fd", "g"))

# -----------------------------------------------------------------------------
# 2. Panel A: income 5 years after graduation, 2019 graduates (table 0279)
# -----------------------------------------------------------------------------
panel_a <- med %>%
  filter(tbl == "0279", yr == 2019, fd == 1, g == 1, !is.na(qual)) %>%
  select(qual, median = val, n) %>%
  arrange(median)

# -----------------------------------------------------------------------------
# 3. Panel B: the 2014 graduating class seen 2, 5 and 10 years later
#    (tables 0281, 0279 and 0285, each for the 2014 cohort)
# -----------------------------------------------------------------------------
panel_b <- med %>%
  filter(yr == 2014, fd == 1, g == 1, !is.na(qual)) %>%
  select(qual, years_after, median = val, n) %>%
  arrange(qual, years_after)

# -----------------------------------------------------------------------------
# 4. Panel C: field of study x level, 5 years after graduation, 2019 graduates
# -----------------------------------------------------------------------------
panel_c <- med %>%
  filter(tbl == "0279", yr == 2019, g == 1, fd != 1, q %in% c(7L, 11L, 12L)) %>%
  select(field, qual, median = val, n, status) %>%
  arrange(field, qual)

# -----------------------------------------------------------------------------
# 5. Panel D: men vs women, 5 years after graduation, 2019 graduates
# -----------------------------------------------------------------------------
panel_d <- med %>%
  filter(tbl == "0279", yr == 2019, fd == 1, g %in% c(2L, 3L), !is.na(qual)) %>%
  select(qual, gender, median = val, n) %>%
  arrange(qual, gender)

# -----------------------------------------------------------------------------
# 6. Panel E: income 2 years after graduation, every cohort 2010-2022 (0281)
# -----------------------------------------------------------------------------
panel_e <- med %>%
  filter(tbl == "0281", fd == 1, g == 1, !is.na(qual)) %>%
  select(qual, cohort = yr, median = val, n) %>%
  arrange(qual, cohort)

# Headline count: all graduates in the 2022 class (table 0281)
grads_2022 <- x %>% filter(tbl == "0281", yr == 2022, q == 1, fd == 1, g == 1,
                           ch == 1, st == 1) %>% pull(val)

# -----------------------------------------------------------------------------
# 7. Save
# -----------------------------------------------------------------------------
out <- list(
  units = "Median employment income, 2024 constant dollars",
  grads_2022 = grads_2022,
  panel_a = panel_a, panel_b = panel_b, panel_c = panel_c,
  panel_d = panel_d, panel_e = panel_e
)
write_json(out, "data/figure_data.json", auto_unbox = TRUE, pretty = TRUE, na = "null")

bind_rows(
  panel_a %>% mutate(panel = "A: 5 yrs after, 2019 class"),
  panel_b %>% mutate(panel = "B: 2014 class at 2/5/10 yrs"),
  panel_c %>% mutate(panel = "C: field x level, 5 yrs after, 2019 class"),
  panel_d %>% mutate(panel = "D: by gender, 5 yrs after, 2019 class"),
  panel_e %>% mutate(panel = "E: 2 yrs after, cohorts 2010-2022")
) %>%
  relocate(panel) %>%
  write_csv("data/figure_data_long.csv", na = "")

message("Wrote data/figure_data.json and data/figure_data_long.csv")
