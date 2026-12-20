/* sql-table-without-primary-key, sql-date-primary-key, sql-foreign-key-missing, sql-list-in-column: tables.
   The keys of LATERKEY and LATERINDEX are in Keys.sql, which stands beside this file. */
create domain D_ID as integer not null;
create domain D_MOMENT as timestamp;
create domain D_TEXT varchar(200);

create table PART (
  ID D_ID primary key,
  NAME varchar(50),
  TAG_IDS varchar(200), -- FIRE sql-list-in-column
  MAIL_LIST D_TEXT, -- FIRE sql-list-in-column
  PRICE_LIST integer,
  VALID_IDS computed by ('a'),
  FULLNAME computed by (NAME || 'x'));
create table LOT (
  LOTID D_ID,
  PART_ID D_ID,
  constraint PK_LOT primary key (LOTID),
  constraint FK_LOT foreign key (PART_ID) references PART (ID));
create table LOTLINE (
  ID D_ID primary key,
  LOTID D_ID references LOT (LOTID),
  PART_ID D_ID); -- FIRE sql-foreign-key-missing
create table LOTNOTE (
  ID D_ID primary key,
  LOTID D_ID, -- FIRE sql-foreign-key-missing
  PART_ID varchar(10),
  NOTE_ID D_ID);

create table NOKEY (A integer, B varchar(10)); -- FIRE sql-table-without-primary-key
recreate table "No Key" (A integer); -- FIRE sql-table-without-primary-key
create table if not exists ROWIDTABLE (A integer);
create table ONLYUNIQUE (A integer not null unique);
create table LATERKEY (A integer not null);
create table LATERINDEX (A integer not null);
create global temporary table TEMPROWS (A integer) on commit delete rows;
create table TWOKEYS (A integer not null, B date not null, primary key (A, B));
create view V as select A from NOKEY;

create table EVENTS (AT_TIME timestamp not null primary key, A integer); -- FIRE sql-date-primary-key
create table EVENTS2 (
  MOMENT D_MOMENT not null, -- FIRE sql-date-primary-key
  A integer,
  primary key (MOMENT));
create table HOLIDAYS (ON_DAY date not null primary key);
create table SALES (SOLD date not null primary key); -- FIRE sql-date-primary-key
