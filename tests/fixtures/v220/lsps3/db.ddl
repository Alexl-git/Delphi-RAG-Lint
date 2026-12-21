create table AMOUNTS (
  ID bigint not null,
  QTY integer,
  SEEN timestamp,
  STAMP timestamp not null,
  NOTE varchar(10),
  D34 decfloat(34)
);
alter table AMOUNTS add constraint PK_AMOUNTS primary key (ID);
