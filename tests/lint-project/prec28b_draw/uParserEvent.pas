unit uParserEvent;

{ PREC28-B: found when 20 findings of the rule were read again over all code bases. }

interface

uses
  System.Classes;

type
  TGetValue = function(const AName: string): Integer of object;
  TParser = class
  private
    FOnGetValue: TGetValue;
  public
    property OnGetValue: TGetValue read FOnGetValue write FOnGetValue;
  end;
  TSheet = class
  private
    FParser: TParser;
    FRows: Integer;
  public
    constructor Create; overload;
    constructor Create(RowCount: Integer); overload;
    function GetValue(const AName: string): Integer; virtual;
    function RowCount: Integer; virtual;
  end;

implementation

constructor TSheet.Create;
begin
  inherited Create;
  FParser := TParser.Create;
  FParser.OnGetValue := GetValue;
  FRows := RowCount;  // HIT
end;

{ silent: the word is the parameter here }
constructor TSheet.Create(RowCount: Integer);
begin
  inherited Create;
  FRows := RowCount;
end;

function TSheet.GetValue(const AName: string): Integer;
begin
  Result := Length(AName);
end;

function TSheet.RowCount: Integer;
begin
  Result := 1;
end;

end.
