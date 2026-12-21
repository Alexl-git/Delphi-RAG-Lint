create table LOTS (
  ID bigint not null,
  STATUSCODE smallint,
  NAME varchar(20),
  SEEN timestamp,
  QTY integer
);
alter table LOTS add constraint PK_LOTS primary key (ID);
