unit uUbaStorage;

{ used-before-assignment: taking the address of a local, a cast target, SizeOf and a record of the platform library
  that starts itself are no reads (PREC28-B). }

interface

uses
  uLibRec;

type
  TStamp = record
    Year : Word;
    Month: Word;
  end;
  TSource = class
    procedure Read(var ABuffer; ACount: Integer); overload;
    procedure Read(const AText: string; ACount: Integer); overload;
    procedure Write(const ABuffer; ACount: Integer); overload;
    procedure Write(const AText: string; ACount: Integer); overload;
    procedure Skip;
    procedure Lost;
  end;
  THolder = class
    Value: Integer;
  end;
  TMethodRec = record
    Code: Pointer;
    Data: Pointer;
  end;

procedure FillBytes(ADest: Pointer; ASize: Integer);
procedure SplitDate(ADate: Integer; out AYear, AMonth: Word);
function AddressOfBuffer: Integer;
function AddressOfField: Word;
function CastInOutPosition: Word;
function CastTarget: Word;
function SystemFills: Byte;
function LibraryRecord: Integer;
function ArrayToPointer: Char;
function AddressAfterRead: Integer;
function IndexInAddress: Pointer;
function FieldOfObject: Pointer;
function ThroughPointer: Pointer;
function CastOfObject: Integer;
function LibraryRecordField: Integer;
function ArrayToString: string;

implementation

procedure FillBytes(ADest: Pointer; ASize: Integer);
begin
  FillChar(ADest^, ASize, 1);
end;

procedure SplitDate(ADate: Integer; out AYear, AMonth: Word);
begin
  AYear := Word(ADate div 100);
  AMonth:= Word(ADate mod 100);
end;

function AddressOfBuffer: Integer;
var
  Buf: array [0 .. 7] of Byte;
  P  : PByte;
begin
  P:= @Buf[0];
  FillBytes(P, 8);
  Result:= Buf[1];
end;

function AddressOfField: Word;
var
  S: TStamp;
begin
  FillBytes(@S.Year, SizeOf(S.Year));
  Result:= S.Year;
end;

function CastInOutPosition: Word;
var
  Y: SmallInt;
  M: Word;
begin
  SplitDate(202601, Word(Y), M);
  Result:= Word(Y) + M;
end;

function CastTarget: Word;
var
  V: Word;
begin
  WordRec(V).Hi:= 1;
  WordRec(V).Lo:= 2;
  Result:= V;
end;

function SystemFills: Byte;
var
  Buf: array [0 .. 3] of Byte;
  Src: Integer;
begin
  Src:= 5;
  Move(Src, Buf[0], 4);
  Result:= Buf[2];
end;

function LibraryRecord: Integer;
var
  C: TLibContext;
begin
  Result:= C.Open(3);
end;

function ArrayToPointer: Char;
var
  Name: array [0 .. 9] of Char;
  P   : PChar;
begin
  P:= Name;
  P^:= 'a';
  Result:= Name[0];
end;

function AddressAfterRead: Integer;
var
  N: Integer;
  P: PInteger;
begin
  Result:= N; // HIT
  P:= @N;
  P^:= 2;
end;

function IndexInAddress: Pointer;
var
  Buf: array [0 .. 7] of Byte;
  I  : Integer;
begin
  Result:= @Buf[I]; // HIT
end;

function FieldOfObject: Pointer;
var
  H: THolder;
begin
  Result:= @H.Value; // HIT
end;

function ThroughPointer: Pointer;
var
  P: ^TStamp;
begin
  Result:= @P^.Month; // HIT
end;

function CastOfObject: Integer;
var
  H: TObject;
begin
  THolder(H).Value:= 1;
  Result:= H.GetHashCode; // HIT
end;

function LibraryRecordField: Integer;
var
  C: TLibContext;
begin
  Result:= C.Count; // HIT
end;

function ArrayToString: string;
var
  Name: array [0 .. 9] of Char;
begin
  Result:= Name; // HIT
end;

procedure TSource.Read(var ABuffer; ACount: Integer);
begin
end;

procedure TSource.Read(const AText: string; ACount: Integer);
begin
end;

procedure TSource.Write(const ABuffer; ACount: Integer);
begin
end;

procedure TSource.Write(const AText: string; ACount: Integer);
begin
end;

procedure TSource.Skip;
var
  Bytes: array [0 .. 7] of Byte;
begin
  Read(Bytes[0], SizeOf(Bytes));
  Self.Read(Bytes[0], 4);
end;

procedure TSource.Lost;
var
  Bytes: array [0 .. 7] of Byte;
begin
  Write(Bytes[0], 4); // HIT
end;

end.
