unit uTable;

interface

type
  { No dictionary: a missing name gives an empty text. }
  TTable = class
  protected
    FRows: TTable;
  strict private
    function GetText(const pName: string): string;
  public
    property Texts[const pName: string]: string read GetText; default;
  end;

implementation

function TTable.GetText(const pName: string): string; // HIT unused-parameter
begin
  Result := '';
end;

end.
