program OrmOwnedRun;

{$APPTYPE CONSOLE}

{ drag-lint 2.0 lane GENOWNED -- who owns the list, the picture and the stream of a generated ORM object. Compiled against
  uORMFIX twice by DLT.V200genowned.Owned: the form older generators wrote (the setter and Assign(Imc) keep the caller's
  object) and the same unit after repo update-orm (they copy the content). A probe class counts its own Destroy, so a
  shared object is seen before the second Free would corrupt the heap. One PASS / FAIL line per check, then
  "SUMMARY pass=N fail=M". }

uses
  System.SysUtils,
  System.Classes,
  Vcl.Graphics,
  MStreams,
  iORMFIX,
  uORMFIX;

type
  TProbeList = class(TStringList)
  public
    destructor Destroy; override;
  end;

  TProbeStream = class(TABZMemoryStream)
  public
    destructor Destroy; override;
  end;

  TProbePicture = class(TPicture)
  public
    destructor Destroy; override;
  end;

const
  ROUNDS = 200;
  SLACK = 4096;

var
  GPass: Integer = 0;
  GFail: Integer = 0;
  GFreed: Integer = 0;

destructor TProbeList.Destroy;
begin
  Inc(GFreed);
  inherited;
end;

destructor TProbeStream.Destroy;
begin
  Inc(GFreed);
  inherited;
end;

destructor TProbePicture.Destroy;
begin
  Inc(GFreed);
  inherited;
end;

procedure Check(const pName: string; pCond: Boolean);
begin
  if pCond then
    Inc(GPass)
  else
    Inc(GFail);
  Writeln(if pCond then 'PASS ' else 'FAIL ', pName);
end;

{ bytes the memory manager holds allocated now }
function HeapUsed: NativeUInt;
var
  State: TMemoryManagerState;
begin
  GetMemoryManagerState(State);
  Result := State.TotalAllocatedMediumBlockSize + State.TotalAllocatedLargeBlockSize;
  for var I: Integer := Low(State.SmallBlockTypeStates) to High(State.SmallBlockTypeStates) do
    Result := Result + State.SmallBlockTypeStates[I].UseableBlockSize * State.SmallBlockTypeStates[I].AllocatedBlockCount;
end;

{ the caller passes its own object to a setter and frees it itself: the row must not free it first }
procedure TestSetterOwner;
begin
  var Row: TmcORMFIX := TmcORMFIX.Create(nil);
  var List: TStringList := TProbeList.Create;
  var Stream: TABZMemoryStream := TProbeStream.Create;
  var Pic: TPicture := TProbePicture.Create;
  List.Text := 'given';
  Stream.WriteBuffer(PAnsiChar('abc')^, 3);
  Stream.Position := 1;
  Row.MEMO := List;
  Row.STRM := Stream;
  Row.PIC := Pic;
  Check('D1 the setters took the content', (Row.MEMO.Text = List.Text) and (Row.STRM.Size = 3));
  Check('D2 the caller''s stream keeps its position', Stream.Position = 1);
  GFreed := 0;
  Row.Free;
  Check('D3 no double free: the row frees none of the caller''s three objects, freed=' + IntToStr(GFreed), GFreed = 0);
  if GFreed = 0 then
  begin
    List.Free;
    Stream.Free;
    Pic.Free;
  end;
end;

{ Assign(Imc): two rows, each must free its own objects }
procedure TestCopyOwner;
begin
  var Src: TmcORMFIX := TmcORMFIX.Create(nil);
  var SrcI: ImcORMFIX := Src;
  var Dst: TmcORMFIX := TmcORMFIX.Create(nil);
  var DstI: ImcORMFIX := Dst;
  Src.MEMO.Text := 'source';
  Dst.Assign(SrcI);
  var Shared: Boolean := (Dst.MEMO = Src.MEMO) or (Dst.STRM = Src.STRM) or (Dst.PIC = Src.PIC);
  Check('C1 no double free: the copy shares no object with its source', not Shared);
  Check('C2 the copy has the content', Dst.MEMO.Text = Src.MEMO.Text);
  if Shared then
  begin
    { keep the process alive in the old form: the copy lets go of the shared objects }
    Dst.MEMO := nil;
    Dst.STRM := nil;
    Dst.PIC := nil;
  end;
end;

{ a setter call must not lose the object the constructor made }
procedure TestLeak;
begin
  var List: TStringList := TStringList.Create;
  var Stream: TABZMemoryStream := TABZMemoryStream.Create;
  var Pic: TPicture := TPicture.Create;
  try
    var Before: NativeUInt := HeapUsed;
    for var I: Integer := 1 to ROUNDS do
    begin
      var Row: TmcORMFIX := TmcORMFIX.Create(nil);
      Row.MEMO := List;
      Row.STRM := Stream;
      Row.PIC := Pic;
      { nil: the old form lets go of the caller's object here, so that Free below is safe in both forms }
      Row.MEMO := nil;
      Row.STRM := nil;
      Row.PIC := nil;
      Row.Free;
    end;
    var Used: NativeUInt := HeapUsed;
    Check('L1 no leak over ' + IntToStr(ROUNDS) + ' rows with set columns', Used <= Before + SLACK);
  finally
    Pic.Free;
    Stream.Free;
    List.Free;
  end;
end;

begin
  try
    TestLeak;
    TestSetterOwner;
    TestCopyOwner;
  except
    on E: Exception do
      Check('no exception: ' + E.ClassName + ': ' + E.Message, False);
  end;
  Writeln('SUMMARY pass=', GPass, ' fail=', GFail);
end.