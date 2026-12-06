# =============================================================================
# 03_build_page.R
#
# PURPOSE
#   Build the stand-alone infographic page by pasting the numbers from
#   data/figure_data.json into the page template. The page has no other data:
#   every number it shows comes from that JSON file.
#
# INPUT   scripts/infographic_template.html, data/figure_data.json
# OUTPUT  output/index.html  (open in any web browser)
#
# RUN FROM  the statcan-infographic/ folder, after 02_figure_data.R.
# =============================================================================

template <- readLines("scripts/infographic_template.html", warn = FALSE, encoding = "UTF-8")
json     <- paste(readLines("data/figure_data.json", warn = FALSE, encoding = "UTF-8"), collapse = "\n")

# The template holds the placeholder __DATA__ where the numbers go
stopifnot(sum(grepl("__DATA__", template, fixed = TRUE)) == 1)
page <- sub("__DATA__", json, template, fixed = TRUE)

dir.create("output", showWarnings = FALSE)
writeLines(page, "output/index.html", useBytes = TRUE)
message("Wrote output/index.html")
