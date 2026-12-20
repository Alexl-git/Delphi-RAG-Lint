/* The keys of two tables of Tables.sql. */
alter table LATERKEY add constraint PK_LATERKEY primary key (A);
create unique index I_LATERINDEX on LATERINDEX (A);
