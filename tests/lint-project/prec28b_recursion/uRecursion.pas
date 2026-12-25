unit uRecursion;

{ unconditional-recursion: a call another overload takes, and a parameter spelled like the routine, are no recursion (PREC28-B). }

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

implementation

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
