unit uOldStyle;

interface

uses
  System.Classes, System.SysUtils;

type
  TBox = class(TObject)
  strict private
    function GetItem(AIndex: Integer): string;
  public
    Width: Integer;
    Height: Integer;
    property Items[AIndex: Integer]: string read GetItem; default;
  end;

function Describe(ABox: TBox; const AName: string; AFound: Boolean): string;
function Twice(AValue: Integer): Integer;

implementation

uses
  uRates;

function TBox.GetItem(AIndex: Integer): string;
begin
  Result := 'Item' + Char(Ord('0') + AIndex);
end;

function Twice(AValue: Integer): Integer;
asm
  add eax, eax
end;

function Total(ACount: Integer): Integer;
begin
  Total := ((ACount * RATE_3));
end;

procedure Resize(ABox: TBox);
begin
  with ABox do
  begin
    Width := Total(1);
    Height := 20;
  end;
end;

function Joined: string;
var
  Names: TStringList;
var
  I: Integer;
begin
  Result := '';
  Names := TStringList.Create;
  Names.Add('one');
  for I := 0 to Names.Count - 1 do
    Result := Result + Names[I];
  Names.Free;
end;

procedure Sample;
var
  Box: TBox;
begin
  Box := TBox.Create;
  Box.Width := 1;
  Box.Free;
  Box := nil;
end;

function Describe(ABox: TBox; const AName: string; AFound: Boolean): string;
begin
  Sample;
  Resize(ABox);
  Result := ABox.Items[0];
  if Length(AName) = 0 then
    Result := Joined;
  if Pos('box', AName) > 0 then
    Result := 'box';
  if not AFound then
    Result := Result + ' missing'
  else
    Result := Result + ' found';
end;

end.
