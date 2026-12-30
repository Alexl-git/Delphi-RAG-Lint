unit uCare;

{ object-leak: a number read from the object is not the object. enum-bare-read-scoped: a type with arguments is no enum value. }

interface

{$SCOPEDENUMS ON}

type
  TArr = (None, TArray);

  TBox = class
  public
    /// <summary>Creates an empty box.</summary>
    constructor Create; // OK doc-drift
  end;

  TCrate = class
  public
    /// <summary>The usual way to a crate.</summary> // HIT doc-drift
    constructor Create;
  end;

function First: string;
function Bare: TArr;
procedure ShowCount;
procedure FreeCount;
procedure HandOver;

implementation

uses
  System.SysUtils, System.Classes, System.Generics.Collections;

var
  Kept: TList;

constructor TBox.Create;
begin
  inherited Create;
end;

constructor TCrate.Create;
begin
  inherited Create;
end;

function First: string;
begin
  Result := '';
  for var S: string in TArray<string>.Create('a', 'b') do // OK enum-bare-read-scoped
    if Result = '' then
      Result := S;
end;

function Bare: TArr;
begin
  Result := TArray; // HIT enum-bare-read-scoped
end;

procedure ShowCount;
var
  Open: TObjectList<TObject>;
begin
  Open := TObjectList<TObject>.Create(False); // HIT object-leak
  Writeln(Open.Count);
end;

procedure FreeCount;
var
  Open: TObjectList<TObject>;
begin
  Open := TObjectList<TObject>.Create(False); // OK object-leak
  Writeln(Open.Count);
  Open.Free;
end;

procedure HandOver;
var
  Open: TStringList;
begin
  Open := TStringList.Create; // OK object-leak
  Kept.Add(Open);
  Writeln(Open.Count);
end;

end.