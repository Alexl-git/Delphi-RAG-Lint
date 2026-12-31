create table PATIENT (
  ID bigint not null,
  FULL_NAME varchar(60),
  DIAGNOSIS varchar(200),
  WARD varchar(20),
  BIRTH_DATE date,
  constraint PK_PATIENT primary key (ID)
);
