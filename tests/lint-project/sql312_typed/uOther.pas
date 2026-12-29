unit uOther;

{ a query of the project's own: nothing of a library is needed }

interface

uses
  Classes;

type
  TQuery = class(TComponent)
  public
    SQL: TStringList;
    Filter: string;
    procedure Open;
    procedure ExecSQL;
  end;

  TADOQuery = class(TQuery);
  TFDQuery = class(TQuery);

function QuoteName(const pText: string): string;

implementation

uses
  SysUtils;

procedure TQuery.Open;
begin
end;

procedure TQuery.ExecSQL;
begin
end;

function QuoteName(const pText: string): string;
begin
  Result:= '''' + StringReplace(pText, '''', '''''', [rfReplaceAll]) + '''';
end;

end.