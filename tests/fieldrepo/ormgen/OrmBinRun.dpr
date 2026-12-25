program OrmBinRun;

{$APPTYPE CONSOLE}

{ drag-lint 1.66 lane ORMT2-A (ORM redo T2) -- runs the BinWrite / BinRead that `repo gen-orm` writes (regions 18 / 19)
  for table BINALL (one column of every type the generator streams; TDate / TTime are checked as text only, see the runner) and table EN (a key and one enumeration), against
  the stub units of this folder. Contract: BinRead reads back exactly what BinWrite wrote, column for column, and
  consumes the whole stream; a list is filled in place; an enumeration is ONE byte on the wire and a byte above High(T)
  raises (1.67 ORMT3-ENUMREAD: ReadEnumByte<T>); a truncated stream raises instead of yielding a partly read object. One PASS / FAIL line per check, then "SUMMARY pass=N fail=M". }

uses
  System.SysUtils,
  System.Classes,
  System.DateUtils,
  Data.SqlTimSt,
  Data.FmtBcd,
  Vcl.Graphics,
  MSCTYPES,
  uMicBinaryStream,
  uMicObjectBase,
  uBINALL,
  uEN,
  IuMicObject in 'IuMicObject.pas',
  MStreams in 'MStreams.pas';

type
  { BinWrite / BinRead are protected, as in TMicObjectBase }
  TBinAllAccess = class(TmcBINALL);
  TEnAccess = class(TmcEN);

var
  GPass: Integer = 0;
  GFail: Integer = 0;

procedure Check(const pName: string; pOk: Boolean; const pDetail: string = '');
begin
  if pOk then
  begin
    Inc(GPass);
    Writeln('PASS ', pName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL ', pName, ' ', pDetail);
  end;
end;

const
  { the fixture row: every column off its default; the strings and the list hold characters above 127 }
  FIX_AMOUNT = '12345.678';
  FIX_BIG: Int64 = 9_000_000_000_123;
  FIX_BLOB: TBytes = [1, 2, 3, 250];
  FIX_ID = 42;
  FIX_IMAGE: TBytes = [9, 8, 7, 6, 5];
  FIX_LINES = 'first'#13#10'second '#$00E9#13#10;
  FIX_MOMENT = '2026-01-02T03:04:05.006';
  FIX_PIC_WIDTH = 3;
  FIX_PIC_HEIGHT = 2;
  FIX_RATE = 3.25;
  FIX_SMALL = -1234;
  FIX_STAMP = '2025-07-08T09:10:11';
  FIX_STAMPZ = '2024-02-29T00:00:00';
  FIX_ZONE_HOUR = 2;
  FIX_ZONE_MINUTE = 30;
  FIX_TINY = 201;
  FIX_TITLE = 'Title '#$0416#$00FC;
  { table EN: its key, and the bytes an Int32 key plus a one-byte enumeration take }
  FIX_EN_ID = 5;
  EN_WIRE_SIZE = SizeOf(Int32) + SizeOf(Byte);

procedure Fill(pObj: TmcBINALL);
var
  Bmp: TBitmap;
begin
  pObj.AMOUNT:= StrToBcd(FIX_AMOUNT, TFormatSettings.Invariant);
  pObj.BIG:= FIX_BIG;
  pObj.BLOB:= FIX_BLOB;
  pObj.FLAG:= True;
  pObj.ID:= FIX_ID;
  pObj.IMAGE.WriteBuffer(FIX_IMAGE[0], Length(FIX_IMAGE));
  pObj.LINES.Text:= FIX_LINES;
  pObj.MOMENT:= ISO8601ToDate(FIX_MOMENT, False);
  Bmp:= TBitmap.Create;
  try
    Bmp.SetSize(FIX_PIC_WIDTH, FIX_PIC_HEIGHT);
    Bmp.Canvas.Pixels[0, 0]:= clRed;
    pObj.PIC.Assign(Bmp);
  finally
    Bmp.Free;
  end;
  pObj.RATE:= FIX_RATE;
  pObj.SMALL:= FIX_SMALL;
  pObj.STAMP:= DateTimeToSQLTimeStamp(ISO8601ToDate(FIX_STAMP, False));
  pObj.STAMPZ:= DateTimeToSQLTimeStampOffset(ISO8601ToDate(FIX_STAMPZ, False), FIX_ZONE_HOUR, FIX_ZONE_MINUTE);
  pObj.STATUS:= osDone;
  pObj.TINY:= FIX_TINY;
  pObj.TITLE:= FIX_TITLE;
end;
function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

function SameStream(pA, pB: TMemoryStream): Boolean;
begin
  Result:= (pA.Size = pB.Size) and CompareMem(pA.Memory, pB.Memory, pA.Size);
end;

{ records the first column that differs }
procedure Note(var pFirst: string; pSame: Boolean; const pColumn: string);
begin
  if (pFirst = '') and not pSame then
    pFirst:= pColumn;
end;

{ the first column that differs, '' when every column is equal }
function FirstDiff(pA, pB: TmcBINALL): string;
var
  StampA, StampB: TSQLTimeStamp;
  ZoneA, ZoneB: TSQLTimeStampOffset;
begin
  Result:= '';
  StampA:= pA.STAMP;
  StampB:= pB.STAMP;
  ZoneA:= pA.STAMPZ;
  ZoneB:= pB.STAMPZ;
  Note(Result, BcdCompare(pA.AMOUNT, pB.AMOUNT) = 0, 'AMOUNT');
  Note(Result, pA.BIG = pB.BIG, 'BIG');
  Note(Result, SameBytes(pA.BLOB, pB.BLOB), 'BLOB');
  Note(Result, pA.FLAG = pB.FLAG, 'FLAG');
  Note(Result, pA.ID = pB.ID, 'ID');
  Note(Result, SameStream(pA.IMAGE, pB.IMAGE), 'IMAGE');
  Note(Result, pA.LINES.Text = pB.LINES.Text, 'LINES');
  Note(Result, pA.MOMENT = pB.MOMENT, 'MOMENT');
  Note(Result, (pA.PIC.Width = pB.PIC.Width) and (pA.PIC.Height = pB.PIC.Height) and
    ((pA.PIC.Graphic = nil) = (pB.PIC.Graphic = nil)), 'PIC');
  Note(Result, pA.RATE = pB.RATE, 'RATE');
  Note(Result, pA.SMALL = pB.SMALL, 'SMALL');
  Note(Result, CompareMem(@StampA, @StampB, SizeOf(TSQLTimeStamp)), 'STAMP');
  Note(Result, CompareMem(@ZoneA, @ZoneB, SizeOf(TSQLTimeStampOffset)), 'STAMPZ');
  Note(Result, pA.STATUS = pB.STATUS, 'STATUS');
  Note(Result, pA.TINY = pB.TINY, 'TINY');
  Note(Result, pA.TITLE = pB.TITLE, 'TITLE');
end;

procedure WriteObj(pObj: TmcBINALL; pStream: TStream);
var
  W: TMicBinaryWriter;
begin
  W:= TMicBinaryWriter.Create(pStream);
  try
    TBinAllAccess(pObj).BinWrite(W);
  finally
    W.Free;
  end;
end;

procedure ReadObj(pObj: TmcBINALL; pStream: TStream);
var
  R: TMicBinaryReader;
begin
  R:= TMicBinaryReader.Create(pStream);
  try
    TBinAllAccess(pObj).BinRead(R);
  finally
    R.Free;
  end;
end;

procedure RunBinAll;
var
  A, B, C: TmcBINALL;
  S: TMemoryStream;
  Lines: TStringList;
  Raised: Boolean;
begin
  A:= TmcBINALL.Create(nil);
  B:= TmcBINALL.Create(nil);
  C:= TmcBINALL.Create(nil);
  S:= TMemoryStream.Create;
  try
    Fill(A);
    WriteObj(A, S);
    S.Position:= 0;
    Lines:= B.LINES;
    ReadObj(B, S);
    Check('B1 BinRead reads back every column BinWrite wrote', FirstDiff(A, B) = '', 'differs at ' + FirstDiff(A, B));
    Check('B2 BinRead consumes the whole stream', S.Position = S.Size, Format('%d of %d', [S.Position, S.Size]));
    Check('B3 a list column is filled in place (same object)', B.LINES = Lines);
    { an empty object: nil bytes, empty lists, stream and picture, zero stamps }
    S.Clear;
    WriteObj(C, S);
    S.Position:= 0;
    ReadObj(B, S);
    Check('B4 an empty object round-trips too (and overwrites the columns read before)', FirstDiff(C, B) = '',
      'differs at ' + FirstDiff(C, B));
    { cut the last byte: the read must fail, never stop short silently }
    S.Clear;
    WriteObj(A, S);
    S.Size:= S.Size - SizeOf(Byte);
    S.Position:= 0;
    Raised:= False;
    try
      ReadObj(B, S);
    except
      on Exception do
        Raised:= True;
    end;
    Check('B5 a truncated stream raises', Raised);
  finally
    S.Free;
    C.Free;
    B.Free;
    A.Free;
  end;
end;

procedure RunEnum;
var
  A, B: TmcEN;
  S: TMemoryStream;
  W: TMicBinaryWriter;
  R: TMicBinaryReader;
  Msg: string;
begin
  A:= TmcEN.Create(nil);
  B:= TmcEN.Create(nil);
  S:= TMemoryStream.Create;
  try
    A.ID:= FIX_EN_ID;
    A.STATUS:= osOpen;
    W:= TMicBinaryWriter.Create(S);
    try
      TEnAccess(A).BinWrite(W);
    finally
      W.Free;
    end;
    Check('E1 an enumeration is ONE byte on the wire (Int32 key + 1)', S.Size = EN_WIRE_SIZE, IntToStr(S.Size));
    Check('E2 the byte is ToByte of the value', PByte(S.Memory)[SizeOf(Int32)] = osOpen.ToByte);
    S.Position:= 0;
    R:= TMicBinaryReader.Create(S);
    try
      TEnAccess(B).BinRead(R);
    finally
      R.Free;
    end;
    Check('E3 the enumeration and the key read back', (B.STATUS = osOpen) and (B.ID = FIX_EN_ID), Format('%d %d', [Ord(B.STATUS), B.ID]));
    { 1.67 ORMT3-ENUMREAD: a byte above High(T) raises EMicStreamError naming the column -- never a fallback value }
    PByte(S.Memory)[SizeOf(Int32)]:= Succ(Ord(High(TOrderStatus)));
    S.Position:= 0;
    Msg:= '';
    R:= TMicBinaryReader.Create(S);
    try
      try
        TEnAccess(B).BinRead(R);
      except
        on E: EMicStreamError do
          Msg:= E.Message;
      end;
    finally
      R.Free;
    end;
    Check('E4 a byte above High(T) raises EMicStreamError naming the column', Msg.StartsWith('STATUS:'), Msg);
  finally
    S.Free;
    B.Free;
    A.Free;
  end;
end;

begin
  try
    RunBinAll;
    RunEnum;
  except
    on E: Exception do
      Check('no exception', False, E.ClassName + ': ' + E.Message);
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    ExitCode := 1;
end.
