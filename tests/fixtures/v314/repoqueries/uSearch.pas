unit uSearch;

{ schema-search-without-index on the tables of db.ddl. A line that must report ends with "// FIRE"; every other line is a case that must stay
  silent. IX_ORDERS_CLOSED is switched off in the repository. }

interface

uses
  FireDAC.Comp.Client;

procedure Reads(Q: TFDQuery; const pName, pFilter: string);
procedure Writes(Q: TFDQuery);
procedure FirstRows(Q: TFDQuery);
procedure Served(Q: TFDQuery; const pName: string);
procedure NotKnown(Q: TFDQuery; const pFilter: string);

implementation

uses
  System.SysUtils;

procedure Reads(Q: TFDQuery; const pName, pFilter: string);
begin
  Q.SQL.Text := 'SELECT * FROM ORDERS WHERE NOTE = :NOTE'; // FIRE
  Q.SQL.Text := 'SELECT * FROM ORDERS WHERE REGION = ''North'' ORDER BY ID'; // FIRE
  Q.SQL.Text := 'SELECT * FROM ORDERS O WHERE O.CLOSED BETWEEN :A AND :B AND O.NOTE IS NULL'; // FIRE
  Q.SQL.Text := 'SELECT * FROM ORDER_LINES WHERE LINE_NO IN (1, 2)'; // FIRE
  Q.SQL.Text := 'SELECT * FROM CUSTOMERS WHERE CITY LIKE ''Tor%'''; // FIRE
  Q.SQL.Text := 'SELECT * FROM CUSTOMERS WHERE :C = CITY'; // FIRE
  Q.SQL.Text := 'SELECT * FROM CUSTOMERS WHERE CITY STARTING WITH ' + QuotedStr(pName); // FIRE
  Q.SQL.Text := 'SELECT * FROM CUSTOMERS WHERE CITY = ''' + pName + ''''; // FIRE
  Q.SQL.Text := 'SELECT * FROM CUSTOMERS WHERE CITY = ' + QuotedStr(pName) + ' ORDER BY ' + pFilter; // FIRE
  Q.SQL.Text := 'SELECT * FROM CUSTOMERS WHERE ID = 5 OR CITY = :C'; // FIRE
  Q.SQL.Text := 'SELECT O.ID FROM ORDERS O JOIN CUSTOMERS C ON C.ID = O.CUSTOMER_ID WHERE C.CITY = :C'; // FIRE
  Q.SQL.Text := 'SELECT NAME FROM CUSTOMERS C WHERE C.ID IN (SELECT CUSTOMER_ID FROM ORDERS WHERE NOTE = :N)'; // FIRE
  Q.SQL.Text := 'SELECT LINE FROM LOGS WHERE SOURCE = :S'; // FIRE
  Q.SQL.Text := 'SELECT LINE FROM LOGS WHERE SOURCE IS NOT DISTINCT FROM :S'; // FIRE
end;

procedure Writes(Q: TFDQuery);
begin
  Q.SQL.Text := 'UPDATE ORDERS SET NOTE = NULL WHERE REGION = :R'; // FIRE
  Q.SQL.Text := 'DELETE FROM LOGS WHERE AT_TIME < :T'; // FIRE
  Q.SQL.Text := 'UPDATE ORDERS SET NOTE = NULL WHERE ID = :ID';
  Q.SQL.Text := 'DELETE FROM LOGS';
end;

procedure FirstRows(Q: TFDQuery);
begin
  Q.SQL.Text := 'SELECT FIRST 10 * FROM ORDERS ORDER BY NOTE'; // FIRE
  Q.SQL.Text := 'SELECT ID FROM ORDERS ORDER BY CLOSED DESC ROWS 1'; // FIRE
  Q.SQL.Text := 'SELECT FIRST 10 * FROM ORDERS ORDER BY CREATED';
  Q.SQL.Text := 'SELECT FIRST 10 * FROM ORDERS WHERE CUSTOMER_ID = :C ORDER BY NOTE';
  { everything is read and sorted anyway }
  Q.SQL.Text := 'SELECT * FROM ORDERS ORDER BY NOTE';
end;

procedure Served(Q: TFDQuery; const pName: string);
begin
  Q.SQL.Text := 'SELECT * FROM ORDERS WHERE ID = :ID';
  Q.SQL.Text := 'SELECT * FROM ORDERS WHERE CREATED >= :T';
  Q.SQL.Text := 'SELECT * FROM ORDERS WHERE CUSTOMER_ID = :C AND NOTE = :N';
  Q.SQL.Text := 'SELECT * FROM CUSTOMERS WHERE CODE = :C';
  Q.SQL.Text := 'SELECT * FROM ORDERS WHERE CUSTOMER_ID = (SELECT ID FROM CUSTOMERS WHERE CODE = :C) AND NOTE = :N';
  Q.SQL.Text := 'SELECT * FROM ORDER_LINES WHERE ORDER_ID = :O AND LINE_NO = 1';
  Q.SQL.Text := 'SELECT O.NOTE FROM ORDERS O JOIN CUSTOMERS C ON C.ID = O.CUSTOMER_ID WHERE O.ID = :O AND C.CITY = :C';
  { an expression index }
  Q.SQL.Text := 'SELECT * FROM CUSTOMERS WHERE UPPER(NAME) = :N';
  Q.SQL.Text := 'SELECT * FROM CUSTOMERS WHERE UPPER(NAME) = :N AND CITY = :C';
end;

{ No index can serve these, or nobody knows. }
procedure NotKnown(Q: TFDQuery; const pFilter: string);
begin
  Q.SQL.Text := 'SELECT * FROM ORDERS WHERE NOTE LIKE ''%late%''';
  Q.SQL.Text := 'SELECT * FROM ORDERS WHERE NOTE LIKE :N';
  Q.SQL.Text := 'SELECT * FROM ORDERS WHERE NOT (NOTE = :N)';
  Q.SQL.Text := 'SELECT * FROM ORDERS WHERE NOTE <> :N';
  Q.SQL.Text := 'SELECT * FROM ORDERS WHERE NOTE = REGION';
  Q.SQL.Text := 'SELECT * FROM ORDERS WHERE NOTE IS NOT NULL';
  Q.SQL.Text := 'SELECT * FROM ORDERS WHERE NOTE IS DISTINCT FROM :N';
  Q.SQL.Text := 'SELECT * FROM ORDERS WHERE PAID = TRUE';
  Q.SQL.Text := 'SELECT * FROM ORDERS WHERE NOTE = :N AND NOT (ID = 5)';
  Q.SQL.Text := 'SELECT * FROM ORDERS WHERE NOTE = :N ' + pFilter;
  Q.SQL.Text := 'SELECT * FROM ORDERS WHERE NOTE = :N AND ' + pFilter;
  Q.SQL.Text := 'SELECT * FROM PERSONS WHERE NAME = :N';
  Q.SQL.Text := 'SELECT * FROM ORDERS O JOIN PERSONS P ON P.ID = O.ID WHERE O.NOTE = :N';
  Q.SQL.Text := 'SELECT * FROM ORDERS WHERE NICKNAME = :N';
end;

end.