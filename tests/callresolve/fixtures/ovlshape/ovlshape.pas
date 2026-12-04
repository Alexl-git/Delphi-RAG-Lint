unit ovlshape;

interface

type
  TMsgKind = (mkInfo, mkError);
  TMyInt = Integer;

  ILogger = interface
    ['{6A1C2D3E-1111-4222-8333-444455556666}']
    procedure Log(const AKind: TMsgKind; const AFmt: string; const Args: array of const; const ALevel: Cardinal = 4); overload;
    procedure Log(const AKind: TMsgKind; const AFmt: string; const ALevel: Cardinal = 4); overload;
  end;

procedure Put(const A: Integer); overload;
procedure Put(const A: array of Integer); overload;
procedure Put(const A: string); overload;
procedure Put(const A: Double); overload;

procedure Tag(const A: TMyInt); overload;
procedure Tag(const A: string); overload;

function GetLevel: Cardinal;

procedure DriveFloat;
procedure DriveNegFloat;
procedure DriveStr;
procedure DriveSet;
procedure DriveInt;
procedure DriveHex;
procedure DriveIntVar;
procedure DriveStrVar;
procedure DriveFloatVar;
procedure DriveUnknown;
procedure DriveNamedInt;
procedure DriveNamedStr;
procedure DriveLogInt(const L: ILogger);
procedure DriveLogSet(const L: ILogger);
procedure DriveLogMultiline(const L: ILogger);
procedure DriveLogUnknown(const L: ILogger);

implementation

procedure Put(const A: Integer);
begin
end;

procedure Put(const A: array of Integer);
begin
end;

procedure Put(const A: string);
begin
end;

procedure Put(const A: Double);
begin
end;

procedure Tag(const A: TMyInt);
begin
end;

procedure Tag(const A: string);
begin
end;

function GetLevel: Cardinal;
begin
  Result := 2;
end;

procedure DriveFloat;
begin
  Put(1.5);
end;

procedure DriveNegFloat;
begin
  Put(-2.5e3);
end;

procedure DriveStr;
begin
  Put('abc');
end;

procedure DriveSet;
begin
  Put([1, 2]);
end;

procedure DriveInt;
begin
  Put(5);
end;

procedure DriveHex;
begin
  Put($FF);
end;

procedure DriveIntVar;
var
  N: Integer;
begin
  N := 3;
  Put(N);
end;

procedure DriveStrVar;
var
  S: string;
begin
  S := 'q';
  Put(S);
end;

procedure DriveFloatVar;
var
  D: Double;
begin
  D := 0.5;
  Put(D);
end;

procedure DriveUnknown;
var
  N: Integer;
begin
  N := 3;
  Put(Ord(N));
end;

procedure DriveNamedInt;
begin
  Tag(5);
end;

procedure DriveNamedStr;
begin
  Tag('abc');
end;

procedure DriveLogInt(const L: ILogger);
begin
  L.Log(mkInfo, 'level %d', 3);
end;

procedure DriveLogSet(const L: ILogger);
begin
  L.Log(mkInfo, 'level %d', [GetLevel]);
end;

procedure DriveLogMultiline(const L: ILogger);
begin
  L.Log(mkError,
        'two %d %s',
        [1, 'x']);
end;

procedure DriveLogUnknown(const L: ILogger);
begin
  L.Log(mkInfo, 'level', GetLevel + 1);
end;

end.
