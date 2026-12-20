unit System.Classes;

{ COPYBIND-167 fixture (1.67): a library-like unit named like the RTL one that declares the NON-generic
  TList (default Items[Index]: Pointer), copied into ProjG's index too (PROJ_G). With it the project
  holds two TList types, as YADF does since 1.67 copies System.Classes and System.Generics.Collections. }

interface

type
  TList = class
  private
    function Get(Index: Integer): Pointer;
  public
{$IFDEF PROJ_G}
    procedure GOnly;
{$ENDIF}
    property Items[Index: Integer]: Pointer read Get; default;
  end;

  { two overloads one Integer argument fits alike: a chain through them is typed by neither (DLTester twin DLT.T4bs6.Copybind A2) }
  TBuilder = class
  public
    function Add(I: Integer): TBuilder; overload;
    function Add(I: Int64): TBuilder; overload;
  end;

{ declared in BOTH builds, and by the project's GUtil too (DLTester twin DLT.T4bs6.Copybind R1 / R2) }
function GText(B: Boolean): string;
function GYear: Word;

{$IFDEF PROJ_G}
procedure GClassesOnly;
{$ENDIF}

implementation

function TList.Get(Index: Integer): Pointer;
begin
  Result:= nil;
end;

function TBuilder.Add(I: Integer): TBuilder;
begin
  Result:= Self;
end;

function TBuilder.Add(I: Int64): TBuilder;
begin
  Result:= Self;
end;

function GText(B: Boolean): string;
begin
  Result:= '';
end;

function GYear: Word;
begin
  Result:= 0;
end;

{$IFDEF PROJ_G}
procedure TList.GOnly;
begin
end;

procedure GClassesOnly;
begin
end;
{$ENDIF}

end.