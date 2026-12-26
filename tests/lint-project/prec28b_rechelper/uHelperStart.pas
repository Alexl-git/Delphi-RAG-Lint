unit uHelperStart;

{ used-before-assignment: a routine of a record helper starts the record, and an alias names a record too (PREC28-B). }

interface

uses
  uLibArea;

type
  TOwnArea = record
    Width: Integer;
  end;
  TOwnAreaHelper = record helper for TOwnArea
    procedure Clear;
  end;

function LibraryHelper: Integer;
function OwnHelper: Integer;
function AliasInWith: Integer;
function LibraryField: Integer;
function OwnField: Integer;
function AliasField: Integer;

implementation

procedure TOwnAreaHelper.Clear;
begin
  Width:= 0;
end;

function LibraryHelper: Integer;
var
  A: TLibArea;
begin
  A.Init(1, 2);
  Result:= A.Right;
end;

function OwnHelper: Integer;
var
  A: TOwnArea;
begin
  A.Clear;
  Result:= A.Width;
end;

function AliasInWith: Integer;
var
  B: TLibBox;
begin
  with B do
  begin
    Left := 1;
    Right:= 2;
  end;
  Result:= B.Right;
end;

function LibraryField: Integer;
var
  A: TLibArea;
begin
  Result:= A.Right; // HIT
end;

function OwnField: Integer;
var
  A: TOwnArea;
begin
  Result:= A.Width; // HIT
end;

function AliasField: Integer;
var
  B: TLibBox;
begin
  Result:= B.Right; // HIT
end;

end.
