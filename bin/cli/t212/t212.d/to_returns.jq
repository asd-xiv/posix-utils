# Read the rows of the returns view as sqlite3 -json prints them, each with
# flows, the [day, usd] pairs of its ticker as a JSON string, and valued_on,
# the day of the newest snapshot. Print the rows with xirr_pct and without
# those two fields. A day is a Julian day, as julianday() gives it.
#
# sqlite3 -json prints a rounded number with float noise, eg.
# 779.0599999999999, so each number is rounded again: shares to 6 decimals,
# the rest to 2.

include "round";

# The sum of $flows, each discounted at $rate a year to the day of the first
def npv($flows; $rate):
  $flows[0][0] as $start
  | $flows | map(.[1] / pow(1 + $rate; (.[0] - $start) / 365)) | add;

# The rates xirr tries first, from -99.99% to 100,000% a year. Between two
# neighbours where npv changes sign, a rate fits
def grid: [-0.9999, -0.99, -0.9, -0.7, -0.5, -0.3, -0.1, 0, 0.1, 0.3, 0.5,
  1, 2, 5, 10, 100, 1000];

# How far the interval {lo, hi} is from 0
def distance_to_0:
  if .lo <= 0 and .hi >= 0 then 0 else ([.lo, .hi] | map(fabs) | min) end;

# The yearly rate at which npv($flows) is 0. More than one rate fits when
# the flows change sign more than once, eg. a sale above the first buy, then
# a loss. xirr bisects the interval of the grid nearest 0. null when the
# flows span no time, or when no rate of the grid fits, eg. when no money
# went in or none came back
def xirr($flows):
  ($flows | sort_by(.[0])) as $sorted
  | if ($sorted | length) < 2 or $sorted[0][0] == $sorted[-1][0] then null
    else [grid[] | {rate: ., npv: npv($sorted; .)}] as $points
      | [range(1; $points | length)
          | select($points[. - 1].npv * $points[.].npv <= 0)
          | {lo: $points[. - 1].rate, lo_npv: $points[. - 1].npv,
             hi: $points[.].rate}]
      | min_by(distance_to_0)
      | if . == null then null
        else reduce range(60) as $_ (.;
            ((.lo + .hi) / 2) as $mid
            | npv($sorted; $mid) as $mid_npv
            | if .lo_npv * $mid_npv > 0
              then .lo = $mid | .lo_npv = $mid_npv
              else .hi = $mid end)
          | (.lo + .hi) / 2
        end
    end;

map(
  ((.flows // "[]" | fromjson)
    + (if .value > 0 then [[.valued_on, .value]] else [] end)) as $flows
  | .xirr_pct = (xirr($flows) | if . == null then null else . * 100 end)
  | del(.flows, .valued_on)
  | with_entries(
      .key as $key
      | if (.value | type) == "number"
        then .value |= round_to(if $key | startswith("shares_") then 6 else 2 end)
        else . end))
