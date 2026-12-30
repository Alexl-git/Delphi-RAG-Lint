create table CUSTOMERS (
  ID bigint not null,
  NAME varchar(60),
  CITY varchar(40),
  CODE varchar(10) not null,
  PHONE varchar(20),
  constraint PK_CUSTOMERS primary key (ID),
  constraint UQ_CUSTOMERS unique (CODE)
);
create table ORDERS (
  ID bigint not null,
  CUSTOMER_ID bigint,
  REGION varchar(40),
  CUST_CODE varchar(10),
  CREATED timestamp,
  CLOSED timestamp,
  NOTE varchar(80),
  PAID boolean,
  constraint PK_ORDERS primary key (ID),
  constraint FK_ORDERS_CUSTOMERS foreign key (CUSTOMER_ID) references CUSTOMERS (ID)
);
create table ORDER_LINES (
  ORDER_ID bigint not null,
  LINE_NO integer not null,
  PART varchar(20),
  QTY integer,
  constraint PK_ORDER_LINES primary key (ORDER_ID, LINE_NO),
  constraint FK_LINES_ORDERS foreign key (ORDER_ID) references ORDERS (ID)
);
create table LINE_TESTS (
  ID bigint not null,
  ORDER_ID bigint,
  LINE_NO integer,
  RESULT varchar(20),
  constraint PK_LINE_TESTS primary key (ID),
  constraint FK_TESTS_LINES foreign key (ORDER_ID, LINE_NO) references ORDER_LINES (ORDER_ID, LINE_NO)
);
create table INVOICES (
  ID bigint not null,
  ORDER_ID bigint,
  CUSTOMER_ID bigint,
  TOTAL numeric(12,2),
  constraint PK_INVOICES primary key (ID),
  constraint FK_INVOICES_ORDERS foreign key (ORDER_ID) references ORDERS (ID),
  constraint FK_INVOICES_CUSTOMERS foreign key (CUSTOMER_ID) references CUSTOMERS (ID)
);
create table LOGS (
  AT_TIME timestamp,
  SOURCE varchar(20),
  LINE varchar(200)
);
create index IX_ORDERS_CREATED on ORDERS (CREATED, REGION);
create index IX_CUSTOMERS_NAME on CUSTOMERS computed by (upper(NAME));
create index IX_ORDERS_CLOSED on ORDERS (CLOSED);