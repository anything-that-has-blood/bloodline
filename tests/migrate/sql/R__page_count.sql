-- It is replaced each time this file changes.
DROP VIEW IF EXISTS trial_page_count;
CREATE VIEW trial_page_count AS SELECT count(*) AS pages FROM trial_notes_all;
