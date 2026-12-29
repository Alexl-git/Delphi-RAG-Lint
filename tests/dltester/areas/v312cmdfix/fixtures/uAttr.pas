unit uAttr;
interface
type
  TKeepAttribute = class(TCustomAttribute)
  end;
  TBox = record
    [TKeep]
    FName: string;
    [TKeep] FSame: string;
    [TKeep, // one [of] two
     TKeep]
    { the first }
    FFirst, FOther: Integer;
    [TKeep]
    procedure Go;
    [TKeep]
    property Name: string read FName write FName;
  end;
implementation
procedure TBox.Go;
begin
  FName := 'x';
  FOther := FFirst;
  FSame := Name;
end;
end.
