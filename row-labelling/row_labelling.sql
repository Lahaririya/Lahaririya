CREATE SCHEMA labelling_demo;
SET search_path TO labelling_demo;

CREATE TABLE raw_demo (
  row_id int PRIMARY KEY,
  grower_id text, delivery_date text, variety text, weight_kg text,
  status text NOT NULL DEFAULT ''
    CHECK (status IN ('','loaded','loaded_with_correction','set_aside')),
  correction_note text
);

INSERT INTO raw_demo (row_id, grower_id, delivery_date, variety, weight_kg) VALUES
(1,'G01','2026-09-01','Royal','120'),
(2,'G02','2026-09-01',' royal ','95'),
(3,'','2026-09-02','Golden','80'),
(4,'G03','2026-09-02','Golden','abc'),
(5,'G01','2026-09-01','Royal','120');

CREATE TABLE set_aside (
  row_id int PRIMARY KEY REFERENCES raw_demo,
  reason text NOT NULL CHECK (btrim(reason) <> '')
);

-- Invalid rows
INSERT INTO set_aside
SELECT row_id,
  CASE
    WHEN coalesce(btrim(grower_id),'') = '' THEN 'Missing grower ID'
    WHEN coalesce(btrim(variety),'') = '' THEN 'Missing variety'
    ELSE 'Weight is not a positive number'
  END
FROM raw_demo
WHERE coalesce(btrim(grower_id),'') = ''
   OR coalesce(btrim(variety),'') = ''
   OR CASE WHEN btrim(weight_kg) ~ '^\d+(\.\d+)?$'
           THEN btrim(weight_kg)::numeric <= 0
           ELSE true END;

-- Duplicates: keep the lowest row_id
INSERT INTO set_aside
SELECT row_id, 'Duplicate of row ' || first_id
FROM (
  SELECT row_id, min(row_id) OVER (
    PARTITION BY btrim(grower_id), delivery_date,
                 initcap(btrim(variety)), btrim(weight_kg)::numeric) AS first_id
  FROM raw_demo
  WHERE row_id NOT IN (SELECT row_id FROM set_aside)
) d
WHERE row_id <> first_id;

UPDATE raw_demo SET status = 'set_aside'
WHERE row_id IN (SELECT row_id FROM set_aside);

-- Corrections (raw values stay unchanged)
UPDATE raw_demo
SET status = 'loaded_with_correction',
    correction_note = concat_ws('; ',
      CASE WHEN grower_id <> btrim(grower_id) THEN 'Trimmed grower ID' END,
      CASE WHEN variety <> initcap(btrim(variety)) THEN 'Standardised variety' END,
      CASE WHEN weight_kg <> btrim(weight_kg) THEN 'Trimmed weight' END)
WHERE status = ''
  AND (grower_id <> btrim(grower_id)
    OR variety <> initcap(btrim(variety))
    OR weight_kg <> btrim(weight_kg));

UPDATE raw_demo SET status = 'loaded' WHERE status = '';

CREATE TABLE clean_demo AS
SELECT row_id, btrim(grower_id) AS grower_id, delivery_date::date AS delivery_date,
       initcap(btrim(variety)) AS variety, btrim(weight_kg)::numeric AS weight_kg
FROM raw_demo
WHERE status IN ('loaded','loaded_with_correction');

-- Count check
SELECT count(*) AS total,
       count(*) FILTER (WHERE status = 'loaded') AS loaded,
       count(*) FILTER (WHERE status = 'loaded_with_correction') AS corrected,
       count(*) FILTER (WHERE status = 'set_aside') AS set_aside,
       count(*) FILTER (WHERE status = '') AS blank
FROM raw_demo;
