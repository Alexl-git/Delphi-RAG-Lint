unit Data.DB;

{ Stub: the few library classes LocalTime.pas uses, so the test needs no platform library index. }

interface

type
  TField = class
  public
    AsDateTime: TDateTime;
  end;

  TDataSet = class
  public
    function FieldByName(const AName: string): TField;
  end;

  TParam = class
  public
    AsDateTime: TDateTime;
  end;

  TParams = class
  public
    function ParamByName(const AName: string): TParam;
  end;

implementation

function TDataSet.FieldByName(const AName: string): TField;
begin
  Result := nil;
end;

function TParams.ParamByName(const AName: string): TParam;
begin
  Result := nil;
end;

end.
