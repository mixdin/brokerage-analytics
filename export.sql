\set ON_ERROR_STOP on
\encoding UTF8
\pset format csv
\pset footer off
\set QUIET on
\o data/01_geography.csv
\ir bi/reports/01_geography.sql
\o
\o data/02_instruments.csv
\ir bi/reports/02_instruments.sql
\o
\o data/03_tariffs.csv
\ir bi/reports/03_tariffs.sql
\o
\o data/04_segments.csv
\ir bi/reports/04_segments.sql
\o
\o data/05_monthly.csv
\ir bi/reports/05_monthly.sql
\o
\o data/06_execution.csv
\ir bi/reports/06_execution.sql
\o
\o data/07_pareto.csv
\ir bi/reports/07_pareto.sql
\o
\o data/trades.csv
\ir bi/detail.sql
\o
