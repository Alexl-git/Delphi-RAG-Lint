unit uParam;

interface

type
  IStore = interface
    ['{0C6B2B0E-7E0B-4F0D-9C43-1B5B5B0F1A12}']
    procedure Save(const AName: string; AFlag: Integer);
  end;
  IOther = interface
    ['{0C6B2B0E-7E0B-4F0D-9C43-1B5B5B0F1A13}']
    procedure Count(AFlag: Integer);
  end;

  TStore = class(TInterfacedObject, IStore)
  private
    procedure Save(const AName: string; AFlag: Integer);
    procedure Count(AFlag: Integer);
  public
    procedure Run;
  end;

  TColors = class
  private
    FAll: array[0..1] of Integer;
    function GetColor(AIndex: Integer): Integer;
  public
    property Red: Integer index 0 read GetColor;
  end;

  TPlain = class
  private
    function GetColor(AIndex: Integer): Integer;
  public
    procedure Run;
  end;

  TWork = procedure(A, B: Integer);

procedure Total(ACount, AUnused: Integer);
procedure Handler(A, B: Integer);
procedure Start;

implementation

procedure TStore.Save(const AName: string; AFlag: Integer); // OK unused-parameter
begin
  Writeln(AName);
end;

procedure TStore.Count(AFlag: Integer); // HIT unused-parameter
begin
  Writeln('count');
end;

procedure TStore.Run;
begin
  Count(1);
end;

function TColors.GetColor(AIndex: Integer): Integer; // OK unused-parameter
begin
  Result:= FAll[0];
end;

function TPlain.GetColor(AIndex: Integer): Integer; // HIT unused-parameter
begin
  Result:= 5;
end;

procedure TPlain.Run;
begin
  Writeln(GetColor(1));
end;

procedure Total(ACount, AUnused: Integer);
begin
  Writeln(ACount);
end;

procedure Handler(A, B: Integer); // OK unused-parameter
begin
  Writeln(A);
end;

procedure RunIt(AWork: TWork);
begin
  AWork(1, 2);
end;

procedure Start;
var
  Total: Integer;
begin
  Total:= 5;
  Writeln(Total, 1);
  uParam.Total(1, 2);
  RunIt(Handler);
end;

end.
