# Where Should an Investor Buy an Airbnb in DC?

📄 **[Read the full case study (PDF)](case_study.pdf)**

An analysis of Washington, DC Airbnb listings to find which neighborhoods bring in the most revenue, not just the highest nightly prices.

![Revenue by neighborhood](figures/fig1_revenue_by_neighborhood.png)

## Purpose

I built this to practice turning raw data into a recommendation someone could act on. It started as a team project in my Georgetown MSBA. I wanted to redo it on my own with newer data, and to ask a better question: which neighborhoods earn the most, not just which ones charge the most.

## The question

Most people compare neighborhoods by nightly price. But a high price doesn't help if the place rarely gets booked. This project looks at yearly revenue (price × nights booked) to find where a short-term rental actually earns the most.

## Data

- **Source:** [Inside Airbnb](https://insideairbnb.com/get-the-data/), Washington, DC, September 2026 scrape
- **Raw file:** `listings.csv` (6,906 listings)
- **After filtering:** 3,012 listings

I kept:
- entire homes and apartments
- stays under 30 nights (30+ is really a monthly rental)
- listings with a price and at least one review in the past 12 months

I also removed the top 1% of prices, since a few listings were priced unrealistically high (one was $75,000 a night).

The data file isn't included in this repo because of its size. Download `listings.csv.gz` from Inside Airbnb, unzip it, and save it as `data/listings.csv`.

## Methods

- Neighborhood scorecard with median price, nights booked, revenue and rating (neighborhoods with 25+ listings)
- Wilcoxon rank-sum test and a bootstrap confidence interval to compare the top neighborhoods with the rest of DC (revenue is skewed, so I compared medians instead of means)
- Three linear regression models on log(price), compared with adjusted R² and AIC
- Missing ratings were dropped, not filled in with the average

## Key findings

| Finding | Result |
|---|---|
| Price isn't revenue | Downtown charges about $300 a night but is booked about 66 nights a year. Shaw charges the same and is booked about 150. |
| Top earners | Southwest Waterfront ($43k), Shaw ($42k), Howard University/Le Droit Park ($37k), Georgetown ($37k). City median: about $28k. |
| Revenue gap | Top 4 neighborhoods earn about $12k more a year (95% CI: $9k to $17k, p < 0.001) |
| Price drivers | +1 bedroom: +19%, +1 bathroom: +15%, +1 star rating: +11% |
| Location premium | Same home in Georgetown charges about 60% more than in Petworth |
| Model fit | Adding neighborhood raised adjusted R² from 0.47 to 0.60 |

**Recommendation:** Shaw or Capitol Hill. Both have strong demand and enough listings to trust the numbers. Southwest earns the most but only has 34 listings.

Note: Inside Airbnb lists Southwest Waterfront as "Southwest Employment Area" in the data and charts.

## Limitations

- Revenue and occupancy are Inside Airbnb estimates based on reviews, not actual booking data.
- No purchase prices, so this measures revenue, not return on investment.
- One snapshot in time, so seasonality isn't captured.

## Run it locally

1. Install R and these packages:
   ```r
   install.packages(c("tidyverse", "scales", "ggrepel"))
   ```
2. Save the data as `data/listings.csv`.
3. Run:
   ```
   Rscript analysis.R
   ```
   Charts and the scorecard table are saved to `figures/`.

## Project structure

```
├── analysis.R                     # full analysis
├── data/                          # listings.csv goes here (not included)
├── figures/
│   ├── fig1_revenue_by_neighborhood.png
│   ├── fig2_price_vs_nights.png
│   ├── fig3_location_premium.png
│   ├── model_diagnostics.png
│   └── neighborhood_scorecard.csv
└── README.md
```

## Built with

R, tidyverse, ggplot2, ggrepel

## Author

**Eunice Ahashie**
[LinkedIn](https://www.linkedin.com/in/eunice-ahashie/) · [GitHub](https://github.com/eahashie)

*Inspired by a team project in my Georgetown MSBA. I rebuilt it independently with newer Inside Airbnb data and extended the analysis. I used Claude as a coding assistant.*
