IF NOT EXISTS (SELECT name FROM sys.databases WHERE name = N'GlobalCrisisImpactDW')
BEGIN
    CREATE DATABASE GlobalCrisisImpactDW;
END
GO

USE GlobalCrisisImpactDW;
GO

DROP TABLE IF EXISTS dbo.fact_suez_revenue;
DROP TABLE IF EXISTS dbo.fact_indicator_value;
DROP TABLE IF EXISTS dbo.fact_egypt_tourism_manual;
DROP TABLE IF EXISTS dbo.fact_displacement;
DROP TABLE IF EXISTS dbo.fact_covid_weekly;
DROP TABLE IF EXISTS dbo.fact_commodity_price;
DROP TABLE IF EXISTS dbo.bridge_crisis_country;
DROP TABLE IF EXISTS dbo.dim_event;
DROP TABLE IF EXISTS dbo.dim_indicator;
DROP TABLE IF EXISTS dbo.dim_commodity;
DROP TABLE IF EXISTS dbo.dim_chokepoint;
DROP TABLE IF EXISTS dbo.dim_crisis;
DROP TABLE IF EXISTS dbo.dim_country;
DROP TABLE IF EXISTS dbo.dim_source;
DROP TABLE IF EXISTS dbo.dim_date;
GO

-- Dimension Tables
CREATE TABLE dbo.dim_date (
    date_key    INT         NOT NULL PRIMARY KEY,
    full_date   DATE        NOT NULL,
    [year]      SMALLINT    NOT NULL,
    [quarter]   TINYINT     NOT NULL,
    [month]     TINYINT     NOT NULL,
    month_name  VARCHAR(20) NOT NULL,
    week_start  DATE        NOT NULL,
    year_month  CHAR(7)     NOT NULL
);

CREATE TABLE dbo.dim_source (
    source_id       VARCHAR(20)   NOT NULL PRIMARY KEY,
    source_name     NVARCHAR(200) NOT NULL,
    publisher       NVARCHAR(150) NULL,
    [url]           NVARCHAR(500) NULL,
    access_method   VARCHAR(100)  NULL,
    used_for        NVARCHAR(500) NULL,
    url_checked     VARCHAR(10)   NULL,
    accessed_on     DATE          NULL,
    notes           NVARCHAR(MAX) NULL
);

CREATE TABLE dbo.dim_country (
    country_key      INT           NOT NULL PRIMARY KEY,
    iso3             CHAR(3)       NOT NULL UNIQUE,
    iso2             CHAR(2)       NULL,
    country_name     NVARCHAR(100) NOT NULL,
    region_group     NVARCHAR(100) NULL,
    comparison_group NVARCHAR(100) NULL,
    why_included     NVARCHAR(250) NULL
);

CREATE TABLE dbo.dim_crisis (
    crisis_key        INT           NOT NULL PRIMARY KEY,
    crisis_code       VARCHAR(50)   NOT NULL UNIQUE,
    crisis_name       NVARCHAR(150) NOT NULL,
    category          NVARCHAR(100) NULL,
    start_date        DATE          NULL,
    end_date          DATE          NULL,
    parent_crisis_key INT           NULL,
    status_note       NVARCHAR(MAX) NULL,
    dates_verified    VARCHAR(20)   NULL
);

CREATE TABLE dbo.dim_chokepoint (
    chokepoint_key  INT           NOT NULL PRIMARY KEY,
    portwatch_id    VARCHAR(50)   NOT NULL,
    chokepoint_name NVARCHAR(150) NOT NULL
);

CREATE TABLE dbo.dim_commodity (
    commodity_key  INT           NOT NULL PRIMARY KEY,
    commodity_name NVARCHAR(150) NOT NULL,
    unit           VARCHAR(100)  NULL,
    category       VARCHAR(100)  NULL
);

CREATE TABLE dbo.dim_indicator (
    indicator_key  INT           NOT NULL PRIMARY KEY,
    indicator_code VARCHAR(100)  NOT NULL UNIQUE,
    indicator_name NVARCHAR(250) NOT NULL,
    theme          VARCHAR(100)  NULL,
    unit           VARCHAR(100)  NULL,
    frequency      VARCHAR(50)   NULL,
    source_id      VARCHAR(20)   NULL,
    direction      VARCHAR(50)   NULL,
    notes          NVARCHAR(500) NULL,
    CONSTRAINT FK_ind_dim_source FOREIGN KEY (source_id) REFERENCES dbo.dim_source(source_id)
);

CREATE TABLE dbo.dim_event (
    event_key     INT           NOT NULL PRIMARY KEY,
    crisis_key    INT           NOT NULL,
    event_date    DATE          NOT NULL,
    event_type    VARCHAR(100)  NULL,
    [description] NVARCHAR(MAX) NOT NULL,
    source_id     VARCHAR(20)   NULL,
    source_url    NVARCHAR(500) NULL,
    CONSTRAINT FK_event_crisis FOREIGN KEY (crisis_key) REFERENCES dbo.dim_crisis(crisis_key),
    CONSTRAINT FK_event_source FOREIGN KEY (source_id)  REFERENCES dbo.dim_source(source_id)
);

-- Bridge Table
CREATE TABLE dbo.bridge_crisis_country (
    crisis_key  INT         NOT NULL,
    country_key INT         NOT NULL,
    [role]      VARCHAR(50) NULL,
    PRIMARY KEY (crisis_key, country_key),
    CONSTRAINT FK_bridge_crisis  FOREIGN KEY (crisis_key)  REFERENCES dbo.dim_crisis(crisis_key),
    CONSTRAINT FK_bridge_country FOREIGN KEY (country_key) REFERENCES dbo.dim_country(country_key)
);

-- Fact Tables
CREATE TABLE dbo.fact_commodity_price (
    fact_id       BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    commodity_key INT           NOT NULL,
    date_key      INT           NOT NULL,
    price         DECIMAL(18,4) NOT NULL,
    source_id     VARCHAR(20)   NULL,
    CONSTRAINT FK_comm_commodity FOREIGN KEY (commodity_key) REFERENCES dbo.dim_commodity(commodity_key),
    CONSTRAINT FK_comm_date      FOREIGN KEY (date_key)      REFERENCES dbo.dim_date(date_key),
    CONSTRAINT FK_comm_source    FOREIGN KEY (source_id)     REFERENCES dbo.dim_source(source_id)
);

CREATE TABLE dbo.fact_covid_weekly (
    fact_id           BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    country_key       INT    NOT NULL,
    date_key          INT    NOT NULL,
    new_cases         BIGINT NULL,
    new_deaths        BIGINT NULL,
    cumulative_cases  BIGINT NULL,
    cumulative_deaths BIGINT NULL,
    CONSTRAINT FK_cov_country FOREIGN KEY (country_key) REFERENCES dbo.dim_country(country_key),
    CONSTRAINT FK_cov_date    FOREIGN KEY (date_key)    REFERENCES dbo.dim_date(date_key)
);

CREATE TABLE dbo.fact_displacement (
    fact_id            BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    origin_country_key INT           NULL,
    asylum_country_key INT           NULL,
    origin_name_raw    NVARCHAR(150) NULL,
    asylum_name_raw    NVARCHAR(150) NULL,
    [year]             SMALLINT      NOT NULL,
    refugees           BIGINT        NULL,
    asylum_seekers     BIGINT        NULL,
    idps               BIGINT        NULL,
    source_id          VARCHAR(20)   NULL,
    CONSTRAINT FK_disp_source FOREIGN KEY (source_id) REFERENCES dbo.dim_source(source_id)
);

CREATE TABLE dbo.fact_indicator_value (
    fact_id       BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    country_key   INT           NOT NULL,
    indicator_key INT           NOT NULL,
    date_key      INT           NOT NULL,
    period_grain  VARCHAR(20)   NOT NULL,
    [value]       DECIMAL(20,6) NULL,
    is_estimate   TINYINT       NULL,
    source_id     VARCHAR(20)   NULL,
    load_date     DATE          NULL,
    CONSTRAINT FK_ind_country   FOREIGN KEY (country_key)   REFERENCES dbo.dim_country(country_key),
    CONSTRAINT FK_ind_indicator FOREIGN KEY (indicator_key) REFERENCES dbo.dim_indicator(indicator_key),
    CONSTRAINT FK_ind_date      FOREIGN KEY (date_key)      REFERENCES dbo.dim_date(date_key),
    CONSTRAINT FK_ind_source    FOREIGN KEY (source_id)     REFERENCES dbo.dim_source(source_id)
);

CREATE TABLE dbo.fact_egypt_tourism_manual (
    fact_id          BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    period_type      VARCHAR(50)   NOT NULL,
    [period]         VARCHAR(50)   NOT NULL,
    arrivals_million DECIMAL(10,3) NULL,
    receipts_usd_bn  DECIMAL(10,3) NULL,
    source_ids       VARCHAR(100)  NULL,
    note             NVARCHAR(500) NULL
);

CREATE TABLE dbo.fact_suez_revenue (
    fact_id        BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    period_type    VARCHAR(50)   NOT NULL,
    [period]       VARCHAR(50)   NOT NULL,
    revenue_usd_bn DECIMAL(10,4) NULL,
    transits       INT           NULL,
    source_ids     VARCHAR(100)  NULL,
    note           NVARCHAR(500) NULL
);
GO

-- Performance Indexes
CREATE NONCLUSTERED INDEX IX_fact_ind_lookup  ON dbo.fact_indicator_value(country_key, indicator_key, date_key);
CREATE NONCLUSTERED INDEX IX_fact_comm_lookup ON dbo.fact_commodity_price(commodity_key, date_key);
CREATE NONCLUSTERED INDEX IX_fact_cov_lookup  ON dbo.fact_covid_weekly(country_key, date_key);
CREATE NONCLUSTERED INDEX IX_fact_disp_lookup ON dbo.fact_displacement(origin_country_key, asylum_country_key, [year]);
GO
