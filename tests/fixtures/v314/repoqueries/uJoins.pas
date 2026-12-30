unit uJoins;

{ schema-join-not-on-key on the tables of db.ddl. A line that must report ends with "// FIRE"; every other line is a case that must stay silent. }

interface

uses
  FireDAC.Comp.Client;

procedure OtherColumns(Q: TFDQuery);
procedure PartOfTheKey(Q: TFDQuery);
procedure OnTheKey(Q: TFDQuery; const pFilter: string; pLine: Integer);
procedure NotKnown(Q: TFDQuery);

implementation

uses
  System.SysUtils;

const
  SQL_LISTED =
    'SELECT O.ID, C.NAME FROM ORDERS O ' +
    'LEFT JOIN CUSTOMERS C ON C.CITY = O.REGION'; // FIRE

procedure OtherColumns(Q: TFDQuery);
begin
  Q.SQL.Text := SQL_LISTED;
  Q.SQL.Text := 'SELECT O.ID FROM ORDERS O JOIN CUSTOMERS C ON O.NOTE = C.NAME'; // FIRE
  Q.SQL.Text := 'SELECT O.ID FROM ORDERS O, CUSTOMERS C WHERE O.REGION = C.CITY AND O.ID = :ID'; // FIRE
  Q.SQL.Text := 'SELECT PART FROM LINE_TESTS JOIN ORDER_LINES ON (RESULT = PART)'; // FIRE
  Q.SQL.Text := 'SELECT ID FROM ORDERS O WHERE EXISTS (SELECT 1 FROM INVOICES I JOIN CUSTOMERS C ON I.ORDER_ID = C.PHONE WHERE I.ID = O.ID)'; // FIRE
end;

procedure PartOfTheKey(Q: TFDQuery);
begin
  Q.SQL.Text := 'SELECT T.RESULT FROM LINE_TESTS T JOIN ORDER_LINES L ON T.ORDER_ID = L.ORDER_ID'; // FIRE
  Q.SQL.Text := 'SELECT T.RESULT FROM LINE_TESTS T JOIN ORDER_LINES L ON T.ORDER_ID = L.ORDER_ID AND L.QTY = 1'; // FIRE
  Q.SQL.Clear;
  Q.SQL.Add('SELECT T.RESULT');
  Q.SQL.Add('FROM LINE_TESTS T');
  Q.SQL.Add('JOIN ORDER_LINES L');
  Q.SQL.Add('ON L.LINE_NO = T.LINE_NO'); // FIRE
end;

procedure OnTheKey(Q: TFDQuery; const pFilter: string; pLine: Integer);
begin
  Q.SQL.Text := 'SELECT O.ID FROM ORDERS O JOIN CUSTOMERS C ON C.ID = O.CUSTOMER_ID';
  Q.SQL.Text := 'SELECT O.ID FROM ORDERS O JOIN CUSTOMERS C ON C.ID = O.CUSTOMER_ID AND C.CITY = O.REGION';
  Q.SQL.Text := 'SELECT O.ID FROM ORDERS O JOIN CUSTOMERS C ON C.CITY = O.REGION WHERE C.ID = O.CUSTOMER_ID';
  Q.SQL.Text := 'SELECT T.ID FROM LINE_TESTS T JOIN ORDER_LINES L ON T.ORDER_ID = L.ORDER_ID AND T.LINE_NO = L.LINE_NO';
  { the other column of the key has one value }
  Q.SQL.Text := 'SELECT T.ID FROM LINE_TESTS T JOIN ORDER_LINES L ON T.ORDER_ID = L.ORDER_ID WHERE L.LINE_NO = 1';
  Q.SQL.Text := 'SELECT T.ID FROM LINE_TESTS T JOIN ORDER_LINES L ON T.ORDER_ID = L.ORDER_ID AND T.LINE_NO = ' + IntToStr(pLine);
  { through a third table }
  Q.SQL.Text := 'SELECT L.QTY FROM LINE_TESTS T, INVOICES I, ORDER_LINES L WHERE T.ORDER_ID = L.ORDER_ID AND I.ID = T.LINE_NO AND I.ID = L.LINE_NO';
  { a unique key of one of the two }
  Q.SQL.Text := 'SELECT O.ID FROM ORDERS O JOIN CUSTOMERS C ON C.CODE = O.CUST_CODE';
  { two details of one master }
  Q.SQL.Text := 'SELECT O.ID FROM ORDERS O JOIN INVOICES I ON I.CUSTOMER_ID = O.CUSTOMER_ID';
  { the condition is not the whole truth }
  Q.SQL.Text := 'SELECT O.ID FROM ORDERS O JOIN CUSTOMERS C ON O.NOTE = C.NAME WHERE ' + pFilter;
  Q.SQL.Text := 'SELECT O.ID FROM ORDERS O JOIN CUSTOMERS C ON O.NOTE = C.NAME WHERE O.ID = 5 ' + pFilter;
  Q.SQL.Text := 'SELECT O.ID FROM ORDERS O JOIN CUSTOMERS C ON O.NOTE = C.NAME WHERE &FILTER';
  Q.SQL.Text := 'SELECT O.ID FROM ORDERS O JOIN CUSTOMERS C ON (O.CUSTOMER_ID = C.ID OR O.NOTE = C.NAME)';
end;

procedure NotKnown(Q: TFDQuery);
begin
  { no foreign key between them, a table and a column nobody knows }
  Q.SQL.Text := 'SELECT L.LINE FROM LOGS L JOIN CUSTOMERS C ON L.SOURCE = C.NAME';
  Q.SQL.Text := 'SELECT O.ID FROM ORDERS O JOIN PERSONS P ON O.NOTE = P.NAME';
  Q.SQL.Text := 'SELECT O.ID FROM ORDERS O JOIN CUSTOMERS C ON O.NOTE = C.NICKNAME';
  Q.SQL.Text := 'SELECT O.ID FROM ORDERS O JOIN (SELECT NAME FROM CUSTOMERS) C ON O.NOTE = C.NAME';
end;

end.