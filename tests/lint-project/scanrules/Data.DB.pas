unit Data.DB;

{ A small stand-in for the VCL unit: the test needs the names only. }

interface

type
  TDataSet = class;

  TField = class
  private
    FDataSet: TDataSet;
    FFieldName: string;
  protected
    function GetAsInteger: Integer; virtual;
    function GetAsDateTime: TDateTime; virtual;
    function GetAsString: string; virtual;
  public
    property AsInteger: Integer read GetAsInteger;
    property AsDateTime: TDateTime read GetAsDateTime;
    property AsString: string read GetAsString;
    property DataSet: TDataSet read FDataSet write FDataSet;
    property FieldName: string read FFieldName write FFieldName;
  end;

  TStringField = class(TField)
  end;

  TDateTimeField = class(TField)
  end;

  TBooleanField = class(TField)
  end;

  TFloatField = class(TField)
  end;

  TDataSet = class
  public
    function FieldByName(const AName: string): TField;
    function FindField(const AName: string): TField;
  end;

implementation

function TField.GetAsInteger: Integer;
begin
  Result := 0;
end;

function TField.GetAsDateTime: TDateTime;
begin
  Result := 0;
end;

function TField.GetAsString: string;
begin
  Result := '';
end;

function TDataSet.FieldByName(const AName: string): TField;
begin
  Result := nil;
end;

function TDataSet.FindField(const AName: string): TField;
begin
  Result := nil;
end;

end.
