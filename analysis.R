# Where should an investor buy an Airbnb in DC?
# Eunice Ahashie
# Data: Inside Airbnb, Washington, D.C. listings (scraped September 2026)
# https://insideairbnb.com/get-the-data/

library(tidyverse)
library(scales)
library(ggrepel)

dir.create("figures", showWarnings = FALSE)

# ---- 1. Load and clean ------------------------------------------------------

raw <- read_csv("data/listings.csv", show_col_types = FALSE)

listings <- raw |>
  mutate(
    price = parse_number(price),
    # the numeric bathrooms column is empty in this scrape, so pull the
    # number out of the text version ("1.5 baths"; "Half-bath" = 0.5)
    bathrooms = if_else(str_detect(bathrooms_text, "(?i)half"), 0.5,
                        parse_number(bathrooms_text)),
    neighborhood = neighbourhood_cleansed
  ) |>
  select(id, neighborhood, room_type, accommodates, bedrooms, bathrooms,
         price, minimum_nights, number_of_reviews, number_of_reviews_ltm,
         review_scores_rating, estimated_occupancy_l365d,
         estimated_revenue_l365d, latitude, longitude)

# An investor buying a short-term rental cares about whole units that are
# actually booked. So I keep:
#   - entire homes/apartments
#   - stays shorter than 30 nights (30+ is really a monthly rental)
#   - listings with a price and at least one review in the last 12 months
str_active <- listings |>
  filter(room_type == "Entire home/apt",
         minimum_nights < 30,
         !is.na(price),
         number_of_reviews_ltm > 0)

# A few listings are priced far above anything realistic (one is $75,000 a
# night). I drop the top 1% so they don't distort averages and tests.
price_cap <- quantile(str_active$price, 0.99)

homes <- str_active |>
  filter(price <= price_cap)

cat("All listings:", nrow(listings), "\n")
cat("Active short-term entire homes:", nrow(str_active), "\n")
cat("After removing top 1% prices (>$", round(price_cap), "):", nrow(homes), "\n\n")

# ---- 2. Neighborhood scorecard ----------------------------------------------

# Revenue = nights booked x nightly price, so it captures demand AND price.
# I only rank neighborhoods with at least 25 active listings.
scorecard <- homes |>
  group_by(neighborhood) |>
  summarise(
    listings      = n(),
    median_price  = median(price),
    median_nights = median(estimated_occupancy_l365d),
    median_rev    = median(estimated_revenue_l365d),
    median_rating = median(review_scores_rating, na.rm = TRUE),
    .groups = "drop"
  ) |>
  filter(listings >= 25) |>
  arrange(desc(median_rev))

# Short names for charts (the official names list several areas each)
scorecard <- scorecard |>
  mutate(short_name = str_extract(neighborhood, "^[^,]+"))

print(scorecard, n = Inf, width = Inf)
write_csv(scorecard, "figures/neighborhood_scorecard.csv")

city_median_rev <- median(homes$estimated_revenue_l365d)

# ---- 3. Figure 1: revenue by neighborhood -----------------------------------

fig1 <- scorecard |>
  mutate(short_name = fct_reorder(short_name, median_rev),
         top = row_number() <= 4) |>
  ggplot(aes(median_rev, short_name, fill = top)) +
  geom_col(width = 0.7) +
  geom_vline(xintercept = city_median_rev, linetype = "dashed", color = "grey40") +
  annotate("text", x = city_median_rev, y = 1, label = " citywide median",
           hjust = 0, vjust = -0.5, size = 3.2, color = "grey30") +
  scale_x_continuous(labels = label_dollar()) +
  scale_fill_manual(values = c("grey75", "#FF5A5F"), guide = "none") +
  labs(title = "Median yearly revenue per active entire home",
       subtitle = "Neighborhoods with 25+ active listings",
       x = NULL, y = NULL,
       caption = "Source: Inside Airbnb, September 2026") +
  theme_minimal(base_size = 11) +
  theme(panel.grid.major.y = element_blank(),
        plot.title = element_text(face = "bold"))

ggsave("figures/fig1_revenue_by_neighborhood.png", fig1,
       width = 8, height = 6, dpi = 200, bg = "white")

# ---- 4. Figure 2: price vs. nights booked -----------------------------------

# The most expensive areas aren't always the best earners. This shows the
# trade-off between charging more and getting booked more often.
fig2 <- scorecard |>
  ggplot(aes(median_price, median_nights, size = listings)) +
  geom_point(alpha = 0.6, color = "#FF5A5F") +
  geom_text_repel(aes(label = short_name), size = 3, color = "grey20",
                  seed = 1, max.overlaps = Inf) +
  scale_x_continuous(labels = label_dollar()) +
  scale_size(range = c(2, 10), name = "Active listings") +
  labs(title = "Higher prices don't guarantee more bookings",
       subtitle = "Each dot is a neighborhood (median values)",
       x = "Median nightly price", y = "Median nights booked per year",
       caption = "Source: Inside Airbnb, September 2026") +
  theme_minimal(base_size = 11) +
  theme(plot.title = element_text(face = "bold"),
        legend.position = "bottom")

ggsave("figures/fig2_price_vs_nights.png", fig2,
       width = 8, height = 6, dpi = 200, bg = "white")

# ---- 5. Do the top neighborhoods really earn more? --------------------------

top4 <- head(scorecard$neighborhood, 4)

homes <- homes |>
  mutate(group = if_else(neighborhood %in% top4, "Top 4", "Rest of DC"))

# Revenue is heavily skewed, so I compare medians with a Wilcoxon rank-sum
# test instead of a t-test on means.
wilcox <- wilcox.test(estimated_revenue_l365d ~ group, data = homes)

# Bootstrap a 95% interval for the gap in medians
set.seed(2026)
boot_gap <- replicate(5000, {
  s <- homes |> slice_sample(prop = 1, replace = TRUE)
  median(s$estimated_revenue_l365d[s$group == "Top 4"]) -
    median(s$estimated_revenue_l365d[s$group == "Rest of DC"])
})

homes |>
  group_by(group) |>
  summarise(n = n(), median_rev = median(estimated_revenue_l365d)) |>
  print()
cat("\nWilcoxon p-value:", signif(wilcox$p.value, 3), "\n")
cat("Gap in median revenue, 95% bootstrap CI: $",
    round(quantile(boot_gap, 0.025)), " to $", round(quantile(boot_gap, 0.975)),
    "\n\n", sep = "")

# ---- 6. What drives nightly price? ------------------------------------------

# Rating is missing for listings with no reviews. Rather than fill those in
# with the average, I drop them for this model.
model_data <- homes |>
  filter(!is.na(review_scores_rating), !is.na(bedrooms), !is.na(bathrooms),
         neighborhood %in% scorecard$neighborhood)

petworth <- str_subset(scorecard$neighborhood, "Petworth")
model_data <- model_data |>
  mutate(neighborhood = relevel(factor(neighborhood), ref = petworth))

# Price is right-skewed, so I model log(price). Coefficients then read as
# percent changes.
m1 <- lm(log(price) ~ bedrooms, data = model_data)
m2 <- lm(log(price) ~ bedrooms + bathrooms + accommodates + review_scores_rating,
         data = model_data)
m3 <- lm(log(price) ~ bedrooms + bathrooms + accommodates + review_scores_rating +
           neighborhood, data = model_data)

model_compare <- tibble(
  model = c("1: bedrooms", "2: + size and rating", "3: + neighborhood"),
  adj_r2 = c(summary(m1)$adj.r.squared, summary(m2)$adj.r.squared,
             summary(m3)$adj.r.squared),
  aic = c(AIC(m1), AIC(m2), AIC(m3))
)
print(model_compare)
cat("\nModel 3 vs Model 2 (F-test):\n")
print(anova(m2, m3))

pct <- function(b) round((exp(b) - 1) * 100, 1)
cat("\nModel 3, effect on price holding other factors constant:\n")
cat("  Each extra bedroom:", pct(coef(m3)["bedrooms"]), "%\n")
cat("  Each extra bathroom:", pct(coef(m3)["bathrooms"]), "%\n")
cat("  Each extra guest capacity:", pct(coef(m3)["accommodates"]), "%\n")
cat("  +1 star rating:", pct(coef(m3)["review_scores_rating"]), "%\n")

# Neighborhood premiums vs. Petworth, same size and rating
premiums <- tibble(
  term = names(coef(m3)),
  est = coef(m3),
  lo = confint(m3)[, 1],
  hi = confint(m3)[, 2]
) |>
  filter(str_starts(term, "neighborhood")) |>
  mutate(neighborhood = str_remove(term, "^neighborhood"),
         short_name = str_extract(neighborhood, "^[^,]+")) |>
  semi_join(scorecard, by = "neighborhood") |>
  mutate(across(c(est, lo, hi), pct))

# ---- 7. Figure 3: neighborhood price premium --------------------------------

fig3 <- premiums |>
  mutate(short_name = fct_reorder(short_name, est)) |>
  ggplot(aes(est, short_name)) +
  geom_vline(xintercept = 0, color = "grey50") +
  geom_linerange(aes(xmin = lo, xmax = hi), color = "grey60") +
  geom_point(color = "#FF5A5F", size = 2.5) +
  scale_x_continuous(labels = function(x) paste0(x, "%")) +
  labs(title = "Location premium for the same home",
       subtitle = "Price difference vs. Petworth, holding size and rating constant (95% CI)",
       x = NULL, y = NULL,
       caption = "Linear model on log(price). Source: Inside Airbnb, September 2026") +
  theme_minimal(base_size = 11) +
  theme(panel.grid.major.y = element_blank(),
        plot.title = element_text(face = "bold"))

ggsave("figures/fig3_location_premium.png", fig3,
       width = 8, height = 6, dpi = 200, bg = "white")

# ---- 8. Residual check ------------------------------------------------------

png("figures/model_diagnostics.png", width = 1400, height = 1400, res = 200)
par(mfrow = c(2, 2))
plot(m3)
dev.off()

cat("\nDone. Figures saved in figures/\n")
