/* Scratch Firebird 4 database of the add-column tests. @DB@ is replaced by the path of the scratch file. */
CREATE DATABASE '@DB@' USER SYSDBA;
CREATE TABLE DEMO_ORDER (
  ORDER_ID BIGINT NOT NULL,
  QTY INTEGER,
  PRICE NUMERIC(10,2),
  CUSTOMER VARCHAR(60),
  FLAG BOOLEAN,
  CONSTRAINT PK_DEMO_ORDER PRIMARY KEY (ORDER_ID)
);
COMMIT;
