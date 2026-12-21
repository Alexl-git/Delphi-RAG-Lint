create table AMOUNTS (
  ID bigint not null,
  QTY integer,
  SMALLQTY smallint,
  PRICE numeric(18,4),
  RATE numeric(9,2),
  WIDE numeric(15,6),
  BIG int128,
  BIGDEC numeric(38,2),
  D16 decfloat(16),
  D34 decfloat(34),
  RATIO double precision,
  NOTE varchar(10)
);
alter table AMOUNTS add constraint PK_AMOUNTS primary key (ID);