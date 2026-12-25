# Row labelling

Labels every raw row as `loaded`, `loaded_with_correction` or `set_aside` (PostgreSQL).

The data is made-up sample data and the rules are assumptions.

## Run
    psql -d your_database -f row_labelling.sql

Expected: 5 total = 1 loaded + 1 corrected + 3 set aside, 0 blank.

## Decision log (to be confirmed)
- Missing grower ID or variety, or a non-positive or non-numeric weight: set aside.
- Same grower, date, variety and weight: duplicate, set aside.
- Spacing and capitalisation fixes: correction.
- Dates are assumed valid.
