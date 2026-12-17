-- PROPOSAL, NOT IN IT'S DATABASE. ERD_GAPS.md GAP-17 (birthdays), built on the
-- product owner's approval of 2026-12-17: IT will add a birthday to tblUser.
-- Local development database only, so the birthday flow can be tried before
-- IT adds it. If IT chooses another shape (for instance one DATE column),
-- this file changes to match. Never run it against IT's databases. schema.sql
-- stays IT's export and does not contain this. Used only with
-- JITAN_DEV_BIRTHDAYS=true, which production refuses.

SET NAMES utf8mb4;

-- Day (1..31) and month (1..12) of birth, never the year (product owner,
-- 2026-12-17). Both NULL when HR entered none. Personal data.
SET @has_day = (
  SELECT COUNT(*) FROM information_schema.COLUMNS
  WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'tblUser' AND COLUMN_NAME = 'userBirthDay'
);
SET @sql = IF(@has_day = 0, 'ALTER TABLE tblUser ADD COLUMN userBirthDay TINYINT NULL', 'SELECT 1');
PREPARE statement FROM @sql;
EXECUTE statement;
DEALLOCATE PREPARE statement;

SET @has_month = (
  SELECT COUNT(*) FROM information_schema.COLUMNS
  WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'tblUser' AND COLUMN_NAME = 'userBirthMonth'
);
SET @sql = IF(@has_month = 0, 'ALTER TABLE tblUser ADD COLUMN userBirthMonth TINYINT NULL', 'SELECT 1');
PREPARE statement FROM @sql;
EXECUTE statement;
DEALLOCATE PREPARE statement;
