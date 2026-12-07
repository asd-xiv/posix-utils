-- A view has no data, so sync creates each view again on each run, after
-- the migrations. A change here then reaches every database. The views sum
-- in USD, the currency of the account. A EUR deposit or withdrawal has a USD
-- leg, so the USD rows alone count the money that entered or left the
-- account

-- latest_positions reads latest_summary, so it goes first and comes back
-- last
DROP VIEW IF EXISTS latest_positions;

-- The summary of the newest snapshot. summaries has one row per snapshot,
-- even one with no positions, so its newest sync id is the newest snapshot
DROP VIEW IF EXISTS latest_summary;
CREATE VIEW latest_summary AS
SELECT * FROM summaries
WHERE sync_id = (SELECT max(sync_id) FROM summaries);

-- The positions of the newest snapshot. max(sync_id) of positions would
-- skip a snapshot with no positions and list the one before
CREATE VIEW latest_positions AS
SELECT * FROM positions
WHERE sync_id = (SELECT sync_id FROM latest_summary);

-- The money in and out of the account per year. A TRANSFER refunds an
-- earlier deposit to the card it came from
DROP VIEW IF EXISTS flows;
CREATE VIEW flows AS
SELECT strftime('%Y', date_time) AS year,
  round(sum(amount) FILTER (WHERE type = 'DEPOSIT'), 2) AS deposited,
  round(-sum(amount) FILTER (WHERE type IN ('WITHDRAW', 'TRANSFER')), 2)
    AS withdrawn
FROM transactions
WHERE currency = 'USD' AND type IN ('DEPOSIT', 'WITHDRAW', 'TRANSFER')
GROUP BY year;

-- The dividends, the interest on cash and on lent shares, and the fees, per
-- year
DROP VIEW IF EXISTS income;
CREATE VIEW income AS
WITH rows AS (
  SELECT strftime('%Y', paid_on) AS year,
    amount AS dividends, 0 AS interest, 0 AS fees
  FROM dividends
  UNION ALL
  SELECT strftime('%Y', date_time),
    0,
    iif(type = 'FEE', 0, amount),
    iif(type = 'FEE', amount, 0)
  FROM transactions
  WHERE currency = 'USD'
    AND type IN ('INTEREST_ON_FREE_CASH', 'LENDING_INTEREST', 'FEE')
)
SELECT year,
  round(sum(dividends), 2) AS dividends,
  round(sum(interest), 2) AS interest,
  round(sum(fees), 2) AS fees
FROM rows
GROUP BY year;

-- returns reads ticker_flows, so it goes first and comes back last
DROP VIEW IF EXISTS returns;

-- The cash each ticker moved, one row per fill or dividend. usd is negative
-- for a buy, so the rows of a ticker sum to what it gave back. A fill's net
-- value is positive on both sides, with its fees in. A cancelled order has
-- no fill, so no row
DROP VIEW IF EXISTS ticker_flows;
CREATE VIEW ticker_flows AS
SELECT ticker, filled_at AS at, side AS kind,
  fill_quantity AS shares,
  iif(side = 'BUY', -net_value, net_value) AS usd
FROM orders
WHERE fill_id IS NOT NULL
UNION ALL
SELECT ticker, paid_on, 'DIVIDEND', NULL, amount
FROM dividends;

-- The total return of each ticker the account ever held, open or closed,
-- over its lifetime. The value comes from the newest snapshot. A ticker with
-- no buy, eg. a spin-off, has no return_pct
CREATE VIEW returns AS
WITH tickers AS (
  SELECT ticker FROM ticker_flows
  UNION
  SELECT ticker FROM latest_positions
),
trades AS (
  SELECT ticker,
    min(date(at)) FILTER (WHERE kind = 'BUY') AS first_bought_on,
    count(*) FILTER (WHERE kind = 'BUY') AS buys,
    sum(shares) FILTER (WHERE kind = 'BUY') AS shares_bought,
    -sum(usd) FILTER (WHERE kind = 'BUY') AS paid,
    count(*) FILTER (WHERE kind = 'SELL') AS sells,
    -sum(shares) FILTER (WHERE kind = 'SELL') AS shares_sold,
    sum(usd) FILTER (WHERE kind = 'SELL') AS received,
    sum(usd) FILTER (WHERE kind = 'DIVIDEND') AS dividends,
    sum(usd) AS cash
  FROM ticker_flows
  GROUP BY ticker
)
SELECT ticker,
  first_bought_on,
  coalesce(buys, 0) AS buys,
  round(coalesce(shares_bought, 0.0), 6) AS shares_bought,
  round(coalesce(paid, 0.0), 2) AS paid,
  coalesce(sells, 0) AS sells,
  round(coalesce(shares_sold, 0.0), 6) AS shares_sold,
  round(coalesce(received, 0.0), 2) AS received,
  round(coalesce(dividends, 0.0), 2) AS dividends,
  round(coalesce(p.quantity, 0.0), 6) AS shares_held,
  round(coalesce(p.current_value, 0.0), 2) AS value,
  round(coalesce(cash, 0.0) + coalesce(p.current_value, 0.0), 2)
    AS return_usd,
  -- SQLite divides by 0 to NULL
  round(100 * (coalesce(cash, 0.0) + coalesce(p.current_value, 0.0)) / paid,
    2) AS return_pct
FROM tickers
LEFT JOIN trades USING (ticker)
LEFT JOIN latest_positions AS p USING (ticker);
