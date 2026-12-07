# Rounding for jq programs. A program includes it with `include "round";`,
# and jq finds it with -L <this folder>.

# Round a number to $places decimals, half away from 0. null stays null.
# The result prints without float noise: 779.0599999999999 | round_to(2)
# gives 779.06
def round_to($places):
  if . == null then null
  else pow(10; $places) as $scale | (. * $scale | round) / $scale end;
