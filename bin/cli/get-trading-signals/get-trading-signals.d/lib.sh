#!/bin/sh

# The primitives of get-trading-signals. The command sources bin/lib.sh,
# then this file. So does a test of a primitive. This file sets no shell
# options and runs nothing.

# Yahoo answers HTTP 429 to the user agent of curl. A browser-like one passes
_USER_AGENT="Mozilla/5.0 (X11; Linux x86_64) get-trading-signals"

# ╭───
# │ Text
# ╰───

# _is_isin <value>
#
# Tell if <value> has the shape of an ISIN: 2 capital letters, 9 capital
# letters or digits, then 1 digit, eg. US1912161007.
#
# RETURNS
#   1   <value> has another shape
_is_isin() {
  case "$1" in
    [A-Z][A-Z][A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9][A-Z0-9][0-9]) ;;
    *) return 1 ;;
  esac
}

# _is_symbol <value>
#
# Tell if <value> has the shape of a Yahoo symbol: A-Z, 0-9, "." and "-",
# starting with a letter or a digit, eg. KO, BRK-B or RDSA.AS. The symbol
# goes into a URL as is, so the shape keeps out every other character.
#
# RETURNS
#   1   <value> is empty or has another shape
_is_symbol() {
  case "$1" in
    "" | *[!A-Z0-9.-]* | [.-]*) return 1 ;;
  esac
}

# ╭───
# │ Yahoo
# ╰───

# _call_yahoo <url> <body-file>
#
# Call GET <url> on Yahoo, write the body to <body-file>, print the HTTP
# status.
#
# EXIT
#   3   curl failed
_call_yahoo() {
  curl -sS --max-time 20 -A "$_USER_AGENT" -o "$2" -w '%{http_code}' "$1" \
    || _fail 3 -v url "$1" "Yahoo did not answer"
}

# _find_symbol <isin> <body-file>
#
# Print the Yahoo symbol of <isin>: the first match of a Yahoo search, the
# symbol of today, eg. RITM for the ISIN of the old NRZ. Print nothing when
# Yahoo finds none.
#
# EXIT
#   3   curl failed
#   4   Yahoo refused the call, or answered with no JSON
_find_symbol() {
  fs_http_status=$(_call_yahoo \
    "https://query2.finance.yahoo.com/v1/finance/search?q=$1&quotesCount=1&newsCount=0" \
    "$2")

  if [ "$fs_http_status" != "200" ]; then
    _fail 4 -v isin "$1" -v http_status "$fs_http_status" "Yahoo refused the call"
  fi

  jq -r '.quotes[0].symbol // empty' -- "$2" \
    || _fail 4 -v isin "$1" "Yahoo answered with no JSON"
}

# _fetch_chart <symbol> <body-file>
#
# Write one year of daily prices and dividends of <symbol> to <body-file>:
# the chart answer of Yahoo.
#
# RETURNS
#   1   Yahoo knows no such symbol
#
# EXIT
#   3   curl failed
#   4   Yahoo refused the call
_fetch_chart() {
  fc_http_status=$(_call_yahoo \
    "https://query1.finance.yahoo.com/v8/finance/chart/$1?range=1y&interval=1d&events=div" \
    "$2")

  case "$fc_http_status" in
    200) ;;
    404) return 1 ;;
    *)
      _fail 4 -v symbol "$1" -v http_status "$fc_http_status" \
        "Yahoo refused the call"
      ;;
  esac
}

# _fetch_fundamentals <symbol> <body-file>
#
# Write the quarterly reports and the forward P/E of <symbol> to <body-file>:
# the fundamentals answer of Yahoo. Yahoo keeps the last 5 quarters. A fund
# has no reports, so each of its series is empty.
#
# EXIT
#   3   curl failed
#   4   Yahoo refused the call, or answered with no fundamentals
_fetch_fundamentals() {
  # Yahoo answers empty series without a period, or with a period that ends
  # in the future. 2 years cover the 5 quarters it keeps
  ff_now=$(jq -n 'now | floor')
  # Since December 2026, Yahoo answers some of its readable series names
  # empty. Ask for each series by the code Yahoo's own pages ask for, plus the
  # period: _3M a quarter, _TTM the last 12 months
  #   EQ4P8_3M    diluted EPS
  #   EQ2CG_3M    total revenue
  #   EQ7WE_3M    net income
  #   EQ9RO_3M    operating cash flow
  #   EQUZ0_3M    capital expenditure
  #   EQAFC_3M    diluted average shares
  #   EQRIO_3M    total debt
  #   EQTCA_3M    stockholders' equity
  #   EQCGB_TTM   forward P/E
  ff_http_status=$(_call_yahoo \
    "https://query1.finance.yahoo.com/ws/fundamentals-timeseries/v1/finance/timeseries/$1?type=EQ4P8_3M,EQ2CG_3M,EQ7WE_3M,EQ9RO_3M,EQUZ0_3M,EQAFC_3M,EQRIO_3M,EQTCA_3M,EQCGB_TTM&period1=$((ff_now - 2 * 366 * 86400))&period2=$ff_now" \
    "$2")

  if [ "$ff_http_status" != "200" ]; then
    _fail 4 -v symbol "$1" -v http_status "$ff_http_status" \
      "Yahoo refused the call"
  fi

  jq -e '.timeseries.result | arrays' -- "$2" >/dev/null 2>&1 \
    || _fail 4 -v symbol "$1" "Yahoo answered with no fundamentals"
}
