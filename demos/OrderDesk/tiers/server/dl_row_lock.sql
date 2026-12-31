-- The locks of the generated data services (drag-lint repo gen-dataservice --row-lock). Run it once in your database: drag-lint never does.
-- One row = one record that a user edits now. Needs Firebird 4 or later. No other table is changed.
-- The user of each connection that saves needs SELECT, INSERT, UPDATE and DELETE on it.
-- Rows that have ended do no harm: the next user takes them over, and the services delete them after a day.
CREATE TABLE DL_ROW_LOCK (
  TABLE_NAME VARCHAR(63) CHARACTER SET UTF8 NOT NULL,
  ROW_KEY VARCHAR(200) CHARACTER SET ASCII NOT NULL,
  TOKEN VARCHAR(32) CHARACTER SET ASCII NOT NULL,
  LOCKED_BY VARCHAR(100) CHARACTER SET UTF8 NOT NULL,
  STATION VARCHAR(300) CHARACTER SET UTF8 NOT NULL,
  CONNECTION_ID BIGINT,
  SINCE_UTC TIMESTAMP WITH TIME ZONE NOT NULL,
  EXPIRES_UTC TIMESTAMP WITH TIME ZONE NOT NULL,
  ROW_VERSION BIGINT,
  CONSTRAINT PK_DL_ROW_LOCK PRIMARY KEY (TABLE_NAME, ROW_KEY)
);
