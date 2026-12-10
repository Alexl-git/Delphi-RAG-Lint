unit Data.DB;

{ Stand-in for the RTL unit Data.DB (1.68 GAPS168 G-73 fixture): only the members the
  taint catalogue names, so the fixture resolves TField / TDataSet without a library index. }

interface

type
  TField = class
  private
    function GetAsString: string;
    function GetAsInteger: Integer;
    function GetAsWideString: string;
    function GetValue: Variant;
  public
    property AsString: string read GetAsString;
    property AsInteger: Integer read GetAsInteger;
    property AsWideString: string read GetAsWideString;
    property Value: Variant read GetValue;
  end;

  TDataSet = class
  public
    function FieldByName(const AName: string): TField;
  end;

implementation

function TField.GetAsString: string;
begin
  Result:= '';
end;

function TField.GetAsInteger: Integer;
begin
  Result:= 0;
end;

function TField.GetAsWideString: string;
begin
  Result:= '';
end;

function TField.GetValue: Variant;
begin
  Result:= 0;
end;

function TDataSet.FieldByName(const AName: string): TField;
begin
  Result:= nil;
end;

end.