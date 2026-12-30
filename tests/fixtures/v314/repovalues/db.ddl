create domain D_STATE varchar(1) check (value in ('A', 'B', 'C') or value is null);
create domain D_SIZE varchar(10) check (value in ('small', 'large')) collate UNICODE_CI;
create domain D_PRIO smallint check (value in (1, 2, 3));
create domain D_RANGE integer check (value > 0);
create domain D_OTHER varchar(10) check (value in ('x', 'y') or value starting with 'z');
create table ORDERS (
  ID bigint not null,
  STATE D_STATE,
  SIZE_NAME D_SIZE,
  PRIO D_PRIO,
  QTY D_RANGE,
  OTHER D_OTHER,
  PRICE numeric(12,2),
  TOTAL computed by (QTY * PRICE),
  KIND varchar(10) not null,
  NOTE varchar(80),
  OWNER varchar(10) not null,
  STATUSCODE smallint,
  SHIFT varchar(10) check (SHIFT in ('6 o''clock', '9 o''clock')),
  CREATED timestamp default current_timestamp not null,
  CHANGED timestamp not null,
  constraint PK_ORDERS primary key (ID),
  constraint CK_KIND check (KIND in ('retail', 'whole')),
  constraint CK_MIX check (NOTE = 'free' or QTY > 5)
);