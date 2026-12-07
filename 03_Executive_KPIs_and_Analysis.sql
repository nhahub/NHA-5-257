USE GlobalCrisisImpactDW;
GO

-- 1. Suez Canal Revenue and Transit Performance
SELECT
    period_type,
    [period],
    revenue_usd_bn,
    transits,
    CAST((revenue_usd_bn * 1000000000.0) / NULLIF(transits, 0) AS DECIMAL(12,2)) AS avg_revenue_per_vessel_usd,
    note
FROM dbo.fact_suez_revenue
ORDER BY period_type, [period];

-- 2. Year-over-Year Suez Canal Revenue Growth
WITH CalendarSuez AS (
    SELECT
        [period] AS calendar_year,
        revenue_usd_bn,
        transits
    FROM dbo.fact_suez_revenue
    WHERE period_type = 'calendar_year'
)
SELECT
    calendar_year,
    revenue_usd_bn,
    LAG(revenue_usd_bn) OVER (ORDER BY calendar_year) AS prev_year_rev_bn,
    CAST(
        (revenue_usd_bn - LAG(revenue_usd_bn) OVER (ORDER BY calendar_year)) * 100.0
        / NULLIF(LAG(revenue_usd_bn) OVER (ORDER BY calendar_year), 0)
    AS DECIMAL(10,2)) AS yoy_revenue_growth_pct,
    transits
FROM CalendarSuez
ORDER BY calendar_year;

-- 3. Cumulative Suez Canal Revenue
SELECT
    [period] AS calendar_year,
    revenue_usd_bn,
    SUM(revenue_usd_bn) OVER (ORDER BY [period] ROWS UNBOUNDED PRECEDING) AS cumulative_revenue_usd_bn
FROM dbo.fact_suez_revenue
WHERE period_type = 'calendar_year'
ORDER BY [period];

-- 4. Egypt Tourism Arrivals, Receipts, and Average Spend
SELECT
    period_type,
    [period],
    arrivals_million,
    receipts_usd_bn,
    CAST((receipts_usd_bn * 1000.0) / NULLIF(arrivals_million, 0) AS DECIMAL(10,2)) AS avg_spend_per_tourist_usd,
    note
FROM dbo.fact_egypt_tourism_manual
ORDER BY period_type, [period];

-- 5. Egypt Tourism Recovery Index (2019 Baseline = 100)
WITH Baseline2019 AS (
    SELECT MAX(arrivals_million) AS peak_arrivals
    FROM dbo.fact_egypt_tourism_manual
    WHERE [period] = '2019'
)
SELECT
    t.period_type,
    t.[period],
    t.arrivals_million,
    b.peak_arrivals AS baseline_2019_arrivals_m,
    CAST((t.arrivals_million * 100.0) / NULLIF(b.peak_arrivals, 0) AS DECIMAL(6,2)) AS recovery_index_pct
FROM dbo.fact_egypt_tourism_manual t
CROSS JOIN Baseline2019 b
WHERE t.arrivals_million IS NOT NULL
ORDER BY t.period_type, t.[period];

-- 6. Global Commodity Volatility Ranking
SELECT
    c.commodity_name,
    c.category,
    c.unit,
    MIN(p.price) AS min_price,
    MAX(p.price) AS max_price,
    CAST(AVG(p.price) AS DECIMAL(12,2)) AS mean_price,
    CAST(STDEV(p.price) AS DECIMAL(12,2)) AS std_dev,
    CAST((STDEV(p.price) / NULLIF(AVG(p.price), 0)) * 100.0 AS DECIMAL(10,2)) AS volatility_cv_pct
FROM dbo.fact_commodity_price p
JOIN dbo.dim_commodity c ON p.commodity_key = c.commodity_key
GROUP BY c.commodity_name, c.category, c.unit
ORDER BY volatility_cv_pct DESC;

-- 7. Peak Price Date by Commodity
WITH RankedPrices AS (
    SELECT
        c.commodity_name,
        c.category,
        d.full_date,
        p.price,
        RANK() OVER (PARTITION BY c.commodity_key ORDER BY p.price DESC) AS rnk
    FROM dbo.fact_commodity_price p
    JOIN dbo.dim_commodity c ON p.commodity_key = c.commodity_key
    JOIN dbo.dim_date d ON p.date_key = d.date_key
)
SELECT
    commodity_name,
    category,
    full_date AS peak_price_date,
    price AS peak_price
FROM RankedPrices
WHERE rnk = 1
ORDER BY commodity_name;

-- 8. Month-over-Month Commodity Price Spikes (>= 10%)
WITH MonthlyAvg AS (
    SELECT
        c.commodity_name,
        d.[year],
        d.[month],
        AVG(p.price) AS avg_price
    FROM dbo.fact_commodity_price p
    JOIN dbo.dim_commodity c ON p.commodity_key = c.commodity_key
    JOIN dbo.dim_date d ON p.date_key = d.date_key
    GROUP BY c.commodity_name, d.[year], d.[month]
),
Spikes AS (
    SELECT
        commodity_name,
        [year],
        [month],
        CAST(avg_price AS DECIMAL(10,2)) AS current_price,
        CAST(LAG(avg_price) OVER (PARTITION BY commodity_name ORDER BY [year], [month]) AS DECIMAL(10,2)) AS prev_month_price,
        CAST((avg_price - LAG(avg_price) OVER (PARTITION BY commodity_name ORDER BY [year], [month])) * 100.0
             / NULLIF(LAG(avg_price) OVER (PARTITION BY commodity_name ORDER BY [year], [month]), 0) AS DECIMAL(10,2)) AS mom_spike_pct
    FROM MonthlyAvg
)
SELECT
    commodity_name,
    [year],
    [month],
    current_price,
    prev_month_price,
    mom_spike_pct
FROM Spikes
WHERE mom_spike_pct >= 10.0
ORDER BY mom_spike_pct DESC;

-- 9. Cumulative COVID-19 Cases, Deaths, and Case Fatality Rate by Country
SELECT
    co.country_name,
    co.region_group,
    co.comparison_group,
    MAX(cw.cumulative_cases) AS total_cases,
    MAX(cw.cumulative_deaths) AS total_deaths,
    CAST((MAX(cw.cumulative_deaths) * 100.0) / NULLIF(MAX(cw.cumulative_cases), 0) AS DECIMAL(6,3)) AS cfr_pct
FROM dbo.fact_covid_weekly cw
JOIN dbo.dim_country co ON cw.country_key = co.country_key
GROUP BY co.country_name, co.region_group, co.comparison_group
ORDER BY total_deaths DESC;

-- 10. Quarterly COVID-19 Progression by Region Group
SELECT
    co.region_group,
    d.[year],
    d.[quarter],
    SUM(ISNULL(cw.new_cases, 0)) AS quarterly_new_cases,
    SUM(ISNULL(cw.new_deaths, 0)) AS quarterly_new_deaths
FROM dbo.fact_covid_weekly cw
JOIN dbo.dim_country co ON cw.country_key = co.country_key
JOIN dbo.dim_date d ON cw.date_key = d.date_key
GROUP BY co.region_group, d.[year], d.[quarter]
ORDER BY co.region_group, d.[year], d.[quarter];

-- 11. Top 10 Forced Displacement Origin Countries
SELECT TOP 10
    COALESCE(co.country_name, disp.origin_name_raw) AS origin_country,
    SUM(disp.refugees) AS total_refugees,
    SUM(disp.asylum_seekers) AS total_asylum_seekers,
    SUM(disp.idps) AS total_idps,
    SUM(disp.refugees + disp.asylum_seekers + disp.idps) AS combined_displaced
FROM dbo.fact_displacement disp
LEFT JOIN dbo.dim_country co ON disp.origin_country_key = co.country_key
WHERE COALESCE(co.country_name, disp.origin_name_raw) IS NOT NULL
GROUP BY COALESCE(co.country_name, disp.origin_name_raw)
ORDER BY combined_displaced DESC;

-- 12. Top 10 Asylum Host Countries
SELECT TOP 10
    COALESCE(co.country_name, disp.asylum_name_raw) AS host_country,
    SUM(disp.refugees) AS hosted_refugees,
    SUM(disp.asylum_seekers) AS hosted_asylum_seekers,
    SUM(disp.refugees + disp.asylum_seekers) AS total_external_hosted
FROM dbo.fact_displacement disp
LEFT JOIN dbo.dim_country co ON disp.asylum_country_key = co.country_key
WHERE COALESCE(co.country_name, disp.asylum_name_raw) IS NOT NULL
GROUP BY COALESCE(co.country_name, disp.asylum_name_raw)
ORDER BY total_external_hosted DESC;

-- 13. Egypt Annual Refugee and Asylum Intake
SELECT
    disp.[year],
    SUM(disp.refugees) AS refugees_in_egypt,
    SUM(disp.asylum_seekers) AS asylum_seekers_in_egypt,
    SUM(disp.refugees + disp.asylum_seekers) AS total_hosted_in_egypt
FROM dbo.fact_displacement disp
JOIN dbo.dim_country co ON disp.asylum_country_key = co.country_key
WHERE co.iso3 = 'EGY'
GROUP BY disp.[year]
ORDER BY disp.[year];

-- 14. Peer Comparison Group Macroeconomic Benchmark
SELECT
    ind.theme,
    ind.indicator_name,
    ind.unit,
    co.comparison_group,
    d.[year],
    CAST(AVG(f.[value]) AS DECIMAL(22,2)) AS avg_value
FROM dbo.fact_indicator_value f
JOIN dbo.dim_country co ON f.country_key = co.country_key
JOIN dbo.dim_indicator ind ON f.indicator_key = ind.indicator_key
JOIN dbo.dim_date d ON f.date_key = d.date_key
WHERE f.[value] IS NOT NULL
GROUP BY ind.theme, ind.indicator_name, ind.unit, co.comparison_group, d.[year]
ORDER BY ind.indicator_name, d.[year], co.comparison_group;

-- 15. Pre-2020 vs. Post-2020 Structural Macroeconomic Shift (Egypt)
SELECT
    ind.theme,
    ind.indicator_name,
    ind.unit,
    ind.direction,
    CAST(AVG(CASE WHEN d.[year] < 2020 THEN f.[value] END) AS DECIMAL(22,2)) AS pre_2020_avg,
    CAST(AVG(CASE WHEN d.[year] >= 2020 THEN f.[value] END) AS DECIMAL(22,2)) AS post_2020_avg,
    CAST(
        AVG(CASE WHEN d.[year] >= 2020 THEN f.[value] END) -
        AVG(CASE WHEN d.[year] < 2020 THEN f.[value] END)
    AS DECIMAL(22,2)) AS structural_shift
FROM dbo.fact_indicator_value f
JOIN dbo.dim_country co ON f.country_key = co.country_key
JOIN dbo.dim_indicator ind ON f.indicator_key = ind.indicator_key
JOIN dbo.dim_date d ON f.date_key = d.date_key
WHERE co.iso3 = 'EGY' AND f.[value] IS NOT NULL
GROUP BY ind.theme, ind.indicator_name, ind.unit, ind.direction
ORDER BY ind.theme, ind.indicator_name;

-- 16. Multi-Crisis Exposure Matrix by Country
SELECT
    co.country_name,
    co.region_group,
    co.comparison_group,
    COUNT(DISTINCT b.crisis_key) AS total_crises_exposed,
    STRING_AGG(cr.crisis_name + ' (' + b.[role] + ')', ' | ') AS crisis_roles
FROM dbo.bridge_crisis_country b
JOIN dbo.dim_country co ON b.country_key = co.country_key
JOIN dbo.dim_crisis cr ON b.crisis_key = cr.crisis_key
GROUP BY co.country_name, co.region_group, co.comparison_group
ORDER BY total_crises_exposed DESC, co.country_name;

-- 17. Crisis Chronology and Escalation Events
SELECT
    cr.crisis_name,
    cr.category,
    e.event_date,
    e.event_type,
    e.[description],
    s.publisher AS verified_by
FROM dbo.dim_event e
JOIN dbo.dim_crisis cr ON e.crisis_key = cr.crisis_key
LEFT JOIN dbo.dim_source s ON e.source_id = s.source_id
ORDER BY e.event_date;

-- 18. Data Lineage and Source Coverage Audit
SELECT
    s.source_id,
    s.source_name,
    s.publisher,
    s.access_method,
    (SELECT COUNT(*) FROM dbo.fact_indicator_value f WHERE f.source_id = s.source_id) AS indicator_rows,
    (SELECT COUNT(*) FROM dbo.fact_commodity_price c WHERE c.source_id = s.source_id) AS commodity_rows,
    (SELECT COUNT(*) FROM dbo.fact_displacement d WHERE d.source_id = s.source_id) AS displacement_rows
FROM dbo.dim_source s
ORDER BY s.source_id;
GO
