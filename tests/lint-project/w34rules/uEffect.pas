unit uEffect;

interface

uses
  System.Generics.Collections;

type
  TBox = class
  private
    FCache: TDictionary<string, string>;
    FHits: Integer;
    function FindArg(const S: string; out AIndex: Integer): Boolean;
    function CountsHit(const S: string): Boolean;
    function LowOf(const S: string): string;
    function IsLowA(const S: string): Boolean;
  public
    procedure Go(const S: string; B: Boolean);
  end;

implementation

uses
  System.SysUtils;

function TBox.FindArg(const S: string; out AIndex: Integer): Boolean;
begin
  AIndex := Pos('x', S);
  Result := AIndex > 0;
end;

function TBox.CountsHit(const S: string): Boolean;
begin
  Inc(FHits);
  Result := S = 'x';
end;

function TBox.LowOf(const S: string): string;
begin
  if not FCache.TryGetValue(S, Result) then
  begin
    Result := LowerCase(S);
    FCache.Add(S, Result);
  end;
end;

function TBox.IsLowA(const S: string): Boolean;
begin
  Result := LowOf(S) = 'a';
end;

procedure TBox.Go(const S: string; B: Boolean);
var
  I: Integer;
begin
  if B and FindArg(S, I) then Writeln(I); // CLEAN out parameter
  if B and IsLowA(S) then Writeln(S); // CLEAN cache
  if B and CountsHit(S) then Writeln(S); // HIT
end;

end.