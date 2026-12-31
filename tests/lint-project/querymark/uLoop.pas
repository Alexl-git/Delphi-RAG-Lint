unit uLoop;

{ 2.16: marks of query-in-loop. Whether NameOf runs a query is known from the index only. }

interface

uses
  FireDAC.Comp.Client;

procedure ShowAll(const pQuery: TFDQuery; const pIds: TArray<Integer>);

implementation

uses
  uStore;

procedure ShowAll(const pQuery: TFDQuery; const pIds: TArray<Integer>);
begin
  for var Id: Integer in pIds do
    Writeln(NameOf(pQuery, Id)); // dl:ok query-in-loop -- needed: a query for each id
  pQuery.SQL.Text := 'SELECT COUNT(*) FROM ORDERS';
  pQuery.Open; // dl:ok query-in-loop -- needed by nothing: no loop
  Writeln(pQuery.Fields[0].AsInteger); // dl:ok division-by-zero-literal -- needed by nothing: a rule that needs no index
end;

end.
