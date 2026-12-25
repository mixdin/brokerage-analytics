\set ON_ERROR_STOP on
\encoding UTF8
\pset format csv
\pset footer off
\set QUIET on
\o data/01_geography.csv
\ir analysis/01_geography.sql
\o
\o data/02_instruments.csv
\ir analysis/02_instruments.sql
\o
\o data/03_tariffs.csv
\ir analysis/03_tariffs.sql
\o
\o data/04_segments.csv
\ir analysis/04_segments.sql
\o
\o data/05_monthly.csv
\ir analysis/05_monthly.sql
\o
\o data/06_execution.csv
\ir analysis/06_execution.sql
\o
\o data/07_pareto.csv
\ir analysis/07_pareto.sql
\o
\o data/trades.csv
\ir bi/trades.sql
\o
