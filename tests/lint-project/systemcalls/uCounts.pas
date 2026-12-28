unit uCounts;

interface

uses
  System.Classes, System.Generics.Collections;

type
  TBox = class
  private
    FNames: TStringList;
  public
    function HasNames: Boolean;
  end;

  { this class says -1 for "not known yet" }
  TLazy = class
  public
    Count: Integer;
  end;

implementation

function TBox.HasNames: Boolean;
begin
  Result := FNames.Count >= 0; // HIT
end;

function IsShort(const S: string): Boolean;
begin
  Result := Length(S) < 0; // HIT
end;

function Known(AList: TList<Integer>): Boolean;
begin
  Result := -1 < AList.Count; // HIT
end;

function IsMissing(AList: TStrings): Boolean;
begin
  Result := AList.Count = -1; // HIT
end;

function Right(AList: TStrings): Boolean;
begin
  Result := (AList.Count > 0) and (Length(AList[0]) >= 1) and (AList.Count <> 0) and (0 = Length(AList[0]));
end;

function Lazy(ALazy: TLazy): Boolean;
begin
  Result := ALazy.Count >= 0;
end;

end.
