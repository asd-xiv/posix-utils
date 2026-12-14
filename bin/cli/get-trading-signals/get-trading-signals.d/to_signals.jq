# Read a Yahoo chart answer, print the trading signals of its symbol as one
# JSON object. Takes $input, the symbol or ISIN the caller asked for, so the
# caller can join the object back to its own rows. Takes $fundamentals, a
# one-item array of the Yahoo fundamentals answer of the same symbol, as
# --slurpfile gives it.
#
# A percent, an average and a ratio have 2 decimals, dividends_12m 4. price
# and high_52w are as Yahoo sends them. A signal that needs more closes
# than the answer has is null, eg. ma_200 for a stock listed 3 months ago.
# So is a fundamental that needs a quarter Yahoo does not have.

include "round";

def mean_of_last($values; $n):
  if ($values | length) >= $n then ($values[-$n:] | add / $n) else null end;

def pct($value; $base):
  if $value == null or $base == null or $base == 0 then null
  else (($value / $base - 1) * 100) | round_to(2) end;

# $value against $base, in %. null when $base is not above 0
def share_pct($value; $base):
  if $value == null or $base == null or $base <= 0 then null
  else ($value / $base * 100) | round_to(2) end;

def to_day: strptime("%Y-%m-%d") | mktime / 86400;

# The points of one series, oldest first: {asOfDate, value}. Yahoo sends the
# values of a valuation series, eg. EQCGB_TTM, under reportedValue, and of the
# others under restatedValue. A point with both takes the restated, corrected
# value
def series($type):
  [($fundamentals[0].timeseries.result // [])[]
    | select(.meta.type[0] == $type)
    | (.[$type] // [])[]
    | select(. != null)
    | {asOfDate, value: (.restatedValue // .reportedValue).raw}]
  | sort_by(.asOfDate);

def last_value($points): $points[-1].value;

# The sum of the last 4 quarters. null when Yahoo misses one of them: the
# first and the last of 4 quarters end about 273 days apart
def sum_ttm($points):
  $points[-4:] as $last
  | if ($last | length) == 4
      and (($last[3].asOfDate | to_day) - ($last[0].asOfDate | to_day)) <= 300
    then $last | map(.value) | add
    else null end;

# The value of the quarter a year before the last one
def value_year_before($points):
  if ($points | length) == 0 then null
  else ($points[-1].asOfDate | to_day) as $last_day
    | [$points[]
        | select(($last_day - (.asOfDate | to_day)) | . >= 330 and . <= 400)
      ][0].value
  end;

# The free cash flow of each quarter: the points of $operating, the operating
# cash flow, minus the points of $capex, the capital expenditure, of the same
# quarter. As Yahoo did, a quarter without capital expenditure, eg. a bank's,
# counts it as 0
def free_cash_flow($operating; $capex):
  $operating
  | map(.asOfDate as $day
      | .value -= ([$capex[] | select(.asOfDate == $day) | .value][0] // 0));

.chart.result[0] as $result
| ($result.indicators.quote[0].close | map(select(. != null))) as $closes
| $result.meta.regularMarketPrice as $price
| $result.meta.fiftyTwoWeekHigh as $high
| mean_of_last($closes; 50) as $ma_50
| mean_of_last($closes; 200) as $ma_200
| ([($result.events.dividends // {})[] | .amount] | add // 0) as $dividends
| sum_ttm(series("EQ4P8_3M")) as $eps_ttm
| series("EQ2CG_3M") as $revenue
| series("EQRIO_3M") as $debt
| series("EQTCA_3M") as $equity
| (if $price == null then null
   else last_value(series("EQAFC_3M")) as $shares
   | if $shares == null then null else $shares * $price end end) as $market_value
| {
    input: $input,
    symbol: $result.meta.symbol,
    price: $price,
    high_52w: $high,
    vs_high_pct: pct($price; $high),
    ma_50: ($ma_50 | round_to(2)),
    ma_200: ($ma_200 | round_to(2)),
    vs_ma_200_pct: pct($price; $ma_200),
    is_trend_up: (if $ma_50 == null or $ma_200 == null then null
                  else $ma_50 > $ma_200 end),
    # 1 year has 250 to 252 closes. 240 allows for missing days
    momentum_pct: (if ($closes | length) >= 240 then pct($closes[-22]; $closes[0])
                   else null end),
    dividends_12m: ($dividends | round_to(4)),
    yield_pct: (if $price == null or $price == 0 then null
                else ($dividends / $price * 100) | round_to(2) end),
    # A P/E and a payout of a loss mean nothing
    pe_ttm: (if $price == null or $eps_ttm == null or $eps_ttm <= 0 then null
             else $price / $eps_ttm | round_to(2) end),
    pe_forward: (last_value(series("EQCGB_TTM")) | round_to(2)),
    revenue_growth_pct: pct(last_value($revenue); value_year_before($revenue)),
    net_margin_pct: share_pct(sum_ttm(series("EQ7WE_3M")); sum_ttm($revenue)),
    # Debt and equity of the same quarter. A ratio to negative equity means
    # nothing
    debt_to_equity: (if $debt[-1].asOfDate != $equity[-1].asOfDate
                       or last_value($debt) == null
                       or last_value($equity) == null
                       or last_value($equity) <= 0 then null
                     else last_value($debt) / last_value($equity) | round_to(2) end),
    fcf_yield_pct: share_pct(
      sum_ttm(free_cash_flow(series("EQ9RO_3M"); series("EQUZ0_3M")));
      $market_value),
    payout_pct: share_pct($dividends; $eps_ttm),
    reported_at: $revenue[-1].asOfDate
  }
