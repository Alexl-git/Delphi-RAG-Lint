create table AMOUNTS (
  ID bigint not null,
  PRICE numeric(18,4),
  QTY integer,
  NOTE varchar(10)
);
alter table AMOUNTS add constraint PK_AMOUNTS primary key (ID);
create table OTHERS (
  ID bigint not null,
  PRICE numeric(18,4)
);
alter table OTHERS add constraint PK_OTHERS primary key (ID);
