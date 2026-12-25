\set ON_ERROR_STOP on
\encoding UTF8
\pset format csv
\pset footer off
\set QUIET on
\o reference/01_geography.csv
\ir ../analysis/01_geography.sql
\o
\o reference/02_instruments.csv
\ir ../analysis/02_instruments.sql
\o
\o reference/03_tariffs.csv
\ir ../analysis/03_tariffs.sql
\o
\o reference/04_segments.csv
\ir ../analysis/04_segments.sql
\o
\o reference/05_monthly.csv
\ir ../analysis/05_monthly.sql
\o
\o reference/06_execution.csv
\ir ../analysis/06_execution.sql
\o
\o reference/07_pareto.csv
\ir ../analysis/07_pareto.sql
\o
\o reference/trades.csv
\ir ../bi/trades.sql
\o
