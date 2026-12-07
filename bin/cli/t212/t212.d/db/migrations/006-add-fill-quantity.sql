-- The shares of one fill, negative for a sale. filled_quantity is the total
-- of the order, which repeats on each of its fills

ALTER TABLE orders ADD COLUMN fill_quantity REAL
  GENERATED ALWAYS AS (raw ->> '$.fill.quantity') VIRTUAL;
