-- PROPOSAL, NOT IN IT'S DATABASE. ERD_GAPS.md GAP-10 (visitors), built on the
-- product owner's approval of 2026-12-16. Local development database only, so
-- the visitors flow can be tried before IT decides. If IT approves a different
-- structure, this file changes to match; if IT declines, it is deleted. Never
-- run it against IT's databases. schema.sql stays IT's export and does not
-- contain this. Used only with JITAN_DEV_VISITORS=true, which production refuses.

SET NAMES utf8mb4;

-- One visit: who came, who they came for, and when they arrived and left.
-- A visitor is not a user: no login, no company, no employee lists.
-- Times are UTC. deviceID is the terminal the visitor checked in at.
-- visitPhoto: their face, a JPEG in base64 (at most 300 KB), or NULL when
-- they skipped it. Kept one week from visitArrival, then set to NULL by
-- the server (product owner, 2026-12-17); the visit itself stays.
CREATE TABLE IF NOT EXISTS tblVisit (
  visitID        INT NOT NULL AUTO_INCREMENT,
  visitName      VARCHAR(100) NOT NULL,
  visitPhone     VARCHAR(30) NOT NULL,
  visitCompany   VARCHAR(100) NULL,
  visitHost      VARCHAR(100) NOT NULL,
  visitPlate     VARCHAR(20) NULL,
  visitPhoto     MEDIUMTEXT NULL,
  visitArrival   DATETIME NOT NULL,
  visitDeparture DATETIME NULL,
  deviceID       INT NOT NULL,
  visitActive    TINYINT(1) NOT NULL DEFAULT 1,
  visitMFD       TINYINT(1) NOT NULL DEFAULT 0,
  PRIMARY KEY (visitID),
  KEY ix_tblVisit_visitArrival (visitArrival),
  KEY ix_tblVisit_visitPhone (visitPhone),
  CONSTRAINT fk_tblVisit_deviceID FOREIGN KEY (deviceID) REFERENCES tblDevice (deviceID)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_0900_ai_ci;

-- The photo, for a local database made before it existed.
SET @has_photo = (
  SELECT COUNT(*) FROM information_schema.COLUMNS
  WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'tblVisit' AND COLUMN_NAME = 'visitPhoto'
);
SET @sql = IF(@has_photo = 0, 'ALTER TABLE tblVisit ADD COLUMN visitPhoto MEDIUMTEXT NULL AFTER visitPlate', 'SELECT 1');
PREPARE statement FROM @sql;
EXECUTE statement;
DEALLOCATE PREPARE statement;

-- Audit of a visit, like tblEventLog.deviceID.
SET @has_column = (
  SELECT COUNT(*) FROM information_schema.COLUMNS
  WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'tblEventLog' AND COLUMN_NAME = 'visitID'
);
SET @sql = IF(@has_column = 0,
  'ALTER TABLE tblEventLog ADD COLUMN visitID INT NULL, '
  'ADD CONSTRAINT fk_tblEventLog_visitID FOREIGN KEY (visitID) REFERENCES tblVisit (visitID)',
  'SELECT 1');
PREPARE statement FROM @sql;
EXECUTE statement;
DEALLOCATE PREPARE statement;
