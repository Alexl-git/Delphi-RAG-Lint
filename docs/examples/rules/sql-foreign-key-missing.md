---
rule: sql-foreign-key-missing
no-proof: the rule reads .sql files, and the test of the examples lints Delphi files
---

# sql-foreign-key-missing

The column names a customer, but the database does not know it. When the customer is deleted, his orders stay and point to nobody.

## Wrong

```sql
create table CUSTOMER (
  CUSTOMER_ID integer not null primary key,
  NAME varchar(40) not null
);

create table ORDERS (
  ID integer not null primary key,
  CUSTOMER_ID integer not null
);
```

## Right

```sql
create table CUSTOMER (
  CUSTOMER_ID integer not null primary key,
  NAME varchar(40) not null
);

create table ORDERS (
  ID integer not null primary key,
  CUSTOMER_ID integer not null,
  constraint FK_ORDERS_CUSTOMER foreign key (CUSTOMER_ID) references CUSTOMER (CUSTOMER_ID)
);
```
