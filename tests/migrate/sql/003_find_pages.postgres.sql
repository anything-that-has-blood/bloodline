-- no transaction
DROP INDEX CONCURRENTLY IF EXISTS trial_pages_body;
CREATE INDEX CONCURRENTLY trial_pages_body ON trial_pages (body);
