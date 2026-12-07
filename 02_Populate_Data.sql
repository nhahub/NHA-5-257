USE GlobalCrisisImpactDW;
GO

DECLARE @FolderPath NVARCHAR(500) = N'C:\CSV\';
DECLARE @SQL NVARCHAR(MAX);

-- Load Dimension Tables
SET @SQL = N'BULK INSERT dbo.dim_date FROM ''' + @FolderPath + N'dim_date.csv'' WITH (FORMAT=''CSV'', FIRSTROW=2, CODEPAGE=''65001'');';
EXEC sp_executesql @SQL;

SET @SQL = N'BULK INSERT dbo.dim_source FROM ''' + @FolderPath + N'dim_source.csv'' WITH (FORMAT=''CSV'', FIRSTROW=2, CODEPAGE=''65001'');';
EXEC sp_executesql @SQL;

SET @SQL = N'BULK INSERT dbo.dim_country FROM ''' + @FolderPath + N'dim_country.csv'' WITH (FORMAT=''CSV'', FIRSTROW=2, CODEPAGE=''65001'');';
EXEC sp_executesql @SQL;

CREATE TABLE #stg_crisis (
    crisis_key INT, crisis_code VARCHAR(50), crisis_name NVARCHAR(150),
    category NVARCHAR(100), start_date DATE, end_date DATE,
    parent_crisis_key FLOAT, status_note NVARCHAR(MAX), dates_verified VARCHAR(20)
);
SET @SQL = N'BULK INSERT #stg_crisis FROM ''' + @FolderPath + N'dim_crisis.csv'' WITH (FORMAT=''CSV'', FIRSTROW=2, CODEPAGE=''65001'');';
EXEC sp_executesql @SQL;
INSERT INTO dbo.dim_crisis
SELECT crisis_key, crisis_code, crisis_name, category, start_date, end_date, CAST(parent_crisis_key AS INT), status_note, dates_verified FROM #stg_crisis;
DROP TABLE #stg_crisis;

SET @SQL = N'BULK INSERT dbo.dim_chokepoint FROM ''' + @FolderPath + N'dim_chokepoint.csv'' WITH (FORMAT=''CSV'', FIRSTROW=2, CODEPAGE=''65001'');';
EXEC sp_executesql @SQL;

SET @SQL = N'BULK INSERT dbo.dim_commodity FROM ''' + @FolderPath + N'dim_commodity.csv'' WITH (FORMAT=''CSV'', FIRSTROW=2, CODEPAGE=''65001'');';
EXEC sp_executesql @SQL;

SET @SQL = N'BULK INSERT dbo.dim_indicator FROM ''' + @FolderPath + N'dim_indicator.csv'' WITH (FORMAT=''CSV'', FIRSTROW=2, CODEPAGE=''65001'');';
EXEC sp_executesql @SQL;

SET @SQL = N'BULK INSERT dbo.dim_event FROM ''' + @FolderPath + N'dim_event.csv'' WITH (FORMAT=''CSV'', FIRSTROW=2, CODEPAGE=''65001'');';
EXEC sp_executesql @SQL;

-- Load Bridge Table
SET @SQL = N'BULK INSERT dbo.bridge_crisis_country FROM ''' + @FolderPath + N'bridge_crisis_country.csv'' WITH (FORMAT=''CSV'', FIRSTROW=2, CODEPAGE=''65001'');';
EXEC sp_executesql @SQL;

-- Load Fact Tables
CREATE TABLE #stg_comm (commodity_key INT, date_key INT, price DECIMAL(18,4), source_id VARCHAR(20));
SET @SQL = N'BULK INSERT #stg_comm FROM ''' + @FolderPath + N'fact_commodity_price.csv'' WITH (FORMAT=''CSV'', FIRSTROW=2, CODEPAGE=''65001'');';
EXEC sp_executesql @SQL;
INSERT INTO dbo.fact_commodity_price (commodity_key, date_key, price, source_id)
SELECT commodity_key, date_key, price, source_id FROM #stg_comm;
DROP TABLE #stg_comm;

CREATE TABLE #stg_cov (country_key INT, date_key INT, new_cases FLOAT, new_deaths FLOAT, cumulative_cases BIGINT, cumulative_deaths BIGINT);
SET @SQL = N'BULK INSERT #stg_cov FROM ''' + @FolderPath + N'fact_covid_weekly.csv'' WITH (FORMAT=''CSV'', FIRSTROW=2, CODEPAGE=''65001'');';
EXEC sp_executesql @SQL;
INSERT INTO dbo.fact_covid_weekly (country_key, date_key, new_cases, new_deaths, cumulative_cases, cumulative_deaths)
SELECT country_key, date_key, CAST(new_cases AS BIGINT), CAST(new_deaths AS BIGINT), cumulative_cases, cumulative_deaths FROM #stg_cov;
DROP TABLE #stg_cov;

CREATE TABLE #stg_disp (
    origin_country_key FLOAT, asylum_country_key FLOAT, origin_name_raw NVARCHAR(150),
    asylum_name_raw NVARCHAR(150), [year] SMALLINT, refugees BIGINT,
    asylum_seekers BIGINT, idps BIGINT, source_id VARCHAR(20)
);
SET @SQL = N'BULK INSERT #stg_disp FROM ''' + @FolderPath + N'fact_displacement.csv'' WITH (FORMAT=''CSV'', FIRSTROW=2, CODEPAGE=''65001'');';
EXEC sp_executesql @SQL;
INSERT INTO dbo.fact_displacement (origin_country_key, asylum_country_key, origin_name_raw, asylum_name_raw, [year], refugees, asylum_seekers, idps, source_id)
SELECT CAST(origin_country_key AS INT), CAST(asylum_country_key AS INT), origin_name_raw, asylum_name_raw, [year], refugees, asylum_seekers, idps, source_id FROM #stg_disp;
DROP TABLE #stg_disp;

CREATE TABLE #stg_ind (
    country_key INT, indicator_key INT, date_key INT, period_grain VARCHAR(20),
    [value] FLOAT, is_estimate TINYINT, source_id VARCHAR(20), load_date DATE
);
SET @SQL = N'BULK INSERT #stg_ind FROM ''' + @FolderPath + N'fact_indicator_value.csv'' WITH (FORMAT=''CSV'', FIRSTROW=2, CODEPAGE=''65001'');';
EXEC sp_executesql @SQL;
INSERT INTO dbo.fact_indicator_value (country_key, indicator_key, date_key, period_grain, [value], is_estimate, source_id, load_date)
SELECT country_key, indicator_key, date_key, period_grain, CAST([value] AS DECIMAL(20,6)), is_estimate, source_id, load_date FROM #stg_ind;
DROP TABLE #stg_ind;

CREATE TABLE #stg_tour (
    period_type VARCHAR(50), [period] VARCHAR(50), arrivals_million DECIMAL(10,3),
    receipts_usd_bn DECIMAL(10,3), source_ids VARCHAR(100), note NVARCHAR(500)
);
SET @SQL = N'BULK INSERT #stg_tour FROM ''' + @FolderPath + N'fact_egypt_tourism_manual.csv'' WITH (FORMAT=''CSV'', FIRSTROW=2, CODEPAGE=''65001'');';
EXEC sp_executesql @SQL;
INSERT INTO dbo.fact_egypt_tourism_manual (period_type, [period], arrivals_million, receipts_usd_bn, source_ids, note)
SELECT period_type, [period], arrivals_million, receipts_usd_bn, source_ids, note FROM #stg_tour;
DROP TABLE #stg_tour;

CREATE TABLE #stg_suez (
    period_type VARCHAR(50), [period] VARCHAR(50), revenue_usd_bn DECIMAL(10,4),
    transits FLOAT, source_ids VARCHAR(100), note NVARCHAR(500)
);
SET @SQL = N'BULK INSERT #stg_suez FROM ''' + @FolderPath + N'fact_suez_revenue.csv'' WITH (FORMAT=''CSV'', FIRSTROW=2, CODEPAGE=''65001'');';
EXEC sp_executesql @SQL;
INSERT INTO dbo.fact_suez_revenue (period_type, [period], revenue_usd_bn, transits, source_ids, note)
SELECT period_type, [period], revenue_usd_bn, CAST(transits AS INT), source_ids, note FROM #stg_suez;
DROP TABLE #stg_suez;
GO

-- Row Count Audit
SELECT t.name AS TableName, p.rows AS TotalRows
FROM sys.tables t
INNER JOIN sys.partitions p ON t.object_id = p.object_id
WHERE p.index_id IN (0, 1)
ORDER BY t.name;
GO
