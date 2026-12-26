unit uRecursion;

{ unconditional-recursion: a call another overload takes, a parameter spelled like the routine, and an operator that calls the function of its name, are no recursion (PREC28-B). }

interface

type
  TStack = class
  public
    procedure Send(const AText: string); overload;
    procedure Send(const AText: string; ACount: Integer); overload; virtual; abstract;
    function Overlay(AIndex: Integer; out Overlay: Integer): Boolean; virtual;
    function Total(AFrom: Integer): Integer;
    procedure Reset(AAll: Boolean = True);
  end;

  TPictures = class(TStack)
  public
    function Overlay(AIndex: Integer; out Overlay: Integer): Boolean; override;
  end;

  TPair = record
    Left, Right: Integer;
    class operator Equal(const A, B: TPair): Boolean;
  end;

function Equal(const A, B: TPair): Boolean;
function Compare(A, B: Pointer): Integer; overload;
function Compare(const A, B: Integer): Integer; overload;
function Repeated(A: Integer): Integer; overload;
function Repeated(A: Pointer): Integer; overload;

implementation

function Compare(A, B: Pointer): Integer; external 'kernel32.dll' name 'CompareFileTime';

function Compare(const A, B: Integer): Integer;
begin
  Result := Compare(@A, @B);
end;

function Repeated(A: Pointer): Integer; external 'kernel32.dll' name 'lstrlenW';

function Repeated(A: Integer): Integer;
begin
  Result := Repeated(A); // HIT
end;

function Equal(const A, B: TPair): Boolean;
begin
  Result := (A.Left = B.Left) and (A.Right = B.Right);
end;

class operator TPair.Equal(const A, B: TPair): Boolean;
begin
  Result := Equal(A, B);
end;

procedure TStack.Send(const AText: string);
begin
  Send(AText, Length(AText));
end;

function TStack.Overlay(AIndex: Integer; out Overlay: Integer): Boolean;
begin
  Overlay := AIndex;
  Result := True;
end;

function TPictures.Overlay(AIndex: Integer; out Overlay: Integer): Boolean;
begin
  Result := Succ(Overlay) > AIndex;
end;

function TStack.Total(AFrom: Integer): Integer;
begin
  Result := Total(AFrom + 1); // HIT
end;

procedure TStack.Reset(AAll: Boolean);
begin
  Reset(AAll); // HIT
end;

end.
