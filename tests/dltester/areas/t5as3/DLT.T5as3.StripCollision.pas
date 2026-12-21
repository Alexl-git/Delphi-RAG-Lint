unit DLT.T5as3.StripCollision;

/// <summary>document --strip: consecutive-line overloads sharing one doc region are not double-deleted, and a qname that resolves across two files strips only the first and names the rest (run_doc_p3_strip_collision.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_strip_collision.ps1 (36 tests, one per Check). The runner's "every emitted /// line is 7-bit ASCII" check only reports on failure (it never prints a PASS), so it has no test here. Category t5as3.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T5as3.Common;

type
  /// <summary>Part A (Combine overloads) and part B (dup.Widget in two files) of the strip collision runner (run_doc_p3_strip_collision.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as3')]
  TDLT5as3StripCollisionTest = class
  strict private
    FWorkA: string;
    FWorkB: string;
    FRec: TT53Rec;
    procedure PartA;
    procedure PartB;
  public
    /// <summary>Runs both parts once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [TestCase('A: index exits 0', 'a01')]
    [TestCase('A: query --name Combine exits 0', 'a02')]
    [TestCase('A FIXTURE: strip_collision.Combine resolves to exactly TWO rows', 'a03')]
    [TestCase('A: document --qname --apply exits 0', 'a04')]
    [TestCase('A FIXTURE: both overload declarations are present after --apply', 'a05')]
    [TestCase('A FIXTURE: the two declarations are on CONSECUTIVE lines', 'a06')]
    [TestCase('A FIXTURE: an engine-owned comment sits directly above the FIRST overload', 'a07')]
    [TestCase('A FIXTURE: the SECOND overload has NO comment line directly above it', 'a08')]
    [TestCase('A: re-index before strip exits 0', 'a09')]
    [TestCase('A: document --qname --strip --apply exits 0', 'a10')]
    [TestCase('A CRITICAL: reports the NON-DOUBLED counts (tagsRemoved:2, blocksRemoved:1, edits:1)', 'a11')]
    [TestCase('A: skippedCount/skippedFiles are ALWAYS present in --json, even when 0/empty', 'a12')]
    [TestCase('A CRITICAL: the FIRST overload declaration SURVIVES intact', 'a13')]
    [TestCase('A CRITICAL: the SECOND overload declaration SURVIVES intact', 'a14')]
    [TestCase('A CRITICAL: the implementation keyword SURVIVES', 'a15')]
    [TestCase('A CRITICAL: both implementation bodies SURVIVE', 'a16')]
    [TestCase('A ROUND-TRIP: file is BYTE-IDENTICAL to the pre-apply pristine fixture', 'a17')]
    [TestCase('A IDEMPOTENT: re-index before the second strip exits 0', 'a18')]
    [TestCase('A IDEMPOTENT: the second strip --apply itself exits 0', 'a19')]
    [TestCase('A IDEMPOTENT: a second strip --apply is byte-identical (no further change)', 'a20')]
    [TestCase('B: index exits 0', 'b01')]
    [TestCase('B FIXTURE: dup.Widget resolves across exactly TWO files', 'b02')]
    [TestCase('B: document --unit (X) --apply exits 0', 'b03')]
    [TestCase('B: document --unit (Y) --apply exits 0', 'b04')]
    [TestCase('B FIXTURE: BOTH files independently gained an engine marker', 'b05')]
    [TestCase('B: re-index before strip exits 0', 'b06')]
    [TestCase('B: query --name Widget (pre-strip ordering probe) exits 0', 'b07')]
    [TestCase('B FIXTURE: the ordering probe returned at least one row with a non-empty file property', 'b08')]
    [TestCase('B: document --qname --strip --apply exits 0', 'b09')]
    [TestCase('B: the summary line names exactly ONE file path', 'b10')]
    [TestCase('B IMPORTANT: a note names how many OTHER matches in how many OTHER files were skipped', 'b11')]
    [TestCase('B IMPORTANT 2: the NAMED file was stripped back to pristine', 'b12')]
    [TestCase('B IMPORTANT 2: the OTHER file was NOT touched', 'b13')]
    [TestCase('B: the JSON-mode re-check of the same strip exits 0', 'b14')]
    [TestCase('B IMPORTANT: --json also reports skippedCount:1', 'b15')]
    [TestCase('B IMPORTANT: --json skippedFiles names the OTHER file', 'b16')]
    [Test]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.FX,
  DLT.Doc1.Util;

const
  DUP_UNIT = 'unit dup;' + #10 + 'interface' + #10 + 'function Widget: Integer;' + #10 + 'implementation' + #10 +
    'function Widget: Integer;' + #10 + 'begin' + #10 + '  Result := 1;' + #10 + 'end;' + #10 + 'end.' + #10;

procedure TDLT5as3StripCollisionTest.PartA;
begin
  var Src: string;
  FWorkA:= TFX.Stage('t5stripcolla', ['tests\autodoc\fixtures\docp3\strip_collision.pas'], Src);
  var Target: string:= Src + '\strip_collision.pas';
  var Db: string:= FWorkA + '\a.sqlite';
  var Pristine: TBytes:= TFile.ReadAllBytes(Target);
  FRec.Note('a01', TD1.Idx(Src, Db, FWorkA) = 0);
  var Q: TDLProcResult:= TD1.Spawn(['query', '--name', 'Combine', '--db', Db, '--json'], FWorkA);
  FRec.Note('a02', Q.ExitCode = 0);
  FRec.Note('a03', TT53.Count(Q.StdOut, '"qualified_name"\s*:\s*"strip_collision\.Combine"') = 2, Q.StdOut);
  FRec.Note('a04', TD1.Spawn(['document', '--qname', 'strip_collision.Combine', '--db', Db, '--apply', '--json'], FWorkA).ExitCode = 0);
  var Tmp: TArray<string>:= TD1.Lines(TD1.Get(Target));
  var Ia, Ib: Integer;
  Ia:= -1;
  Ib:= -1;
  for var I: Integer:= 0 to High(Tmp) do
  begin
    if TD1.M(Tmp[I], '^function Combine\(A: Integer\): Integer; overload;') then Ia:= I;
    if TD1.M(Tmp[I], '^function Combine\(A, B: Integer\): Integer; overload;') then Ib:= I;
  end;
  if (Ia >= 0) and (Ib > Ia + 1) then
  begin
    var Keep: string:= '';
    var Last: Integer:= High(Tmp);
    if (Last >= 0) and (Tmp[Last] = '') then Dec(Last);
    for var I: Integer:= 0 to Ia do
      Keep:= Keep + Tmp[I] + #13#10;
    for var I: Integer:= Ib to Last do
      Keep:= Keep + Tmp[I] + #13#10;
    TFile.WriteAllText(Target, Keep, TEncoding.ASCII);
    TD1.Idx(Src, Db, FWorkA);
  end;
  var After: TArray<string>:= TD1.Lines(TD1.Get(Target));
  var DeclA, DeclB: Integer;
  DeclA:= -1;
  DeclB:= -1;
  for var I: Integer:= 0 to High(After) do
  begin
    if TD1.M(After[I], '^function Combine\(A: Integer\): Integer; overload;') then DeclA:= I;
    if TD1.M(After[I], '^function Combine\(A, B: Integer\): Integer; overload;') then DeclB:= I;
  end;
  var Why: string:= 'declAIx=' + DeclA.ToString + ' declBIx=' + DeclB.ToString;
  FRec.Note('a05', (DeclA >= 0) and (DeclB >= 0), Why);
  FRec.Note('a06', (DeclA >= 0) and (DeclB = DeclA + 1), Why);
  FRec.Note('a07', (DeclA >= 1) and After[DeclA - 1].TrimLeft.StartsWith('///'));
  FRec.Note('a08', (DeclB >= 1) and not After[DeclB - 1].TrimLeft.StartsWith('///'));
  FRec.Note('a09', TD1.Idx(Src, Db, FWorkA) = 0);
  var S: TDLProcResult:= TD1.Spawn(['document', '--qname', 'strip_collision.Combine', '--db', Db, '--strip', '--apply', '--json'], FWorkA);
  var Out1: string:= S.StdOut.Replace(#10, ' ');
  FRec.Note('a10', S.ExitCode = 0);
  FRec.Note('a11', TD1.M(Out1, '"tagsRemoved":2[,}]') and TD1.M(Out1, '"blocksRemoved":1[,}]') and TD1.M(Out1, '"edits":1[,}]'), Out1);
  FRec.Note('a12', TD1.M(Out1, '"skippedCount":0[,}]') and TD1.M(Out1, '"skippedFiles":\[\]'), Out1);
  var Text: string:= TD1.Get(Target);
  FRec.Note('a13', Text.Contains('function Combine(A: Integer): Integer; overload;'));
  FRec.Note('a14', Text.Contains('function Combine(A, B: Integer): Integer; overload;'));
  FRec.Note('a15', Text.Contains('implementation'));
  FRec.Note('a16', Text.Contains('Result := A;') and Text.Contains('Result := A + B;'));
  var AfterStrip: TBytes:= TFile.ReadAllBytes(Target);
  FRec.Note('a17', TT53.BytesEqual(Pristine, Target));
  FRec.Note('a18', TD1.Idx(Src, Db, FWorkA) = 0);
  FRec.Note('a19', TD1.Spawn(['document', '--qname', 'strip_collision.Combine', '--db', Db, '--strip', '--apply', '--json'], FWorkA).ExitCode = 0);
  FRec.Note('a20', TT53.BytesEqual(AfterStrip, Target));
end;

procedure TDLT5as3StripCollisionTest.PartB;
begin
  FWorkB:= TDLWorkDir.New('t5stripcollb');
  var DirX: string:= FWorkB + '\projX';
  var DirY: string:= FWorkB + '\projY';
  TDirectory.CreateDirectory(DirX);
  TDirectory.CreateDirectory(DirY);
  var PasX: string:= DirX + '\dup.pas';
  var PasY: string:= DirY + '\dup.pas';
  TD1.Put(PasX, DUP_UNIT);
  TD1.Put(PasY, DUP_UNIT);
  var PristineX: TBytes:= TFile.ReadAllBytes(PasX);
  var PristineY: TBytes:= TFile.ReadAllBytes(PasY);
  var Db: string:= FWorkB + '\b.sqlite';
  FRec.Note('b01', TD1.Idx(FWorkB, Db, FWorkB) = 0);
  var Q: TDLProcResult:= TD1.Spawn(['query', '--name', 'Widget', '--db', Db, '--json'], FWorkB);
  FRec.Note('b02', TT53.Count(Q.StdOut, '"qualified_name"\s*:\s*"dup\.Widget"') = 2, Q.StdOut);
  FRec.Note('b03', TD1.Spawn(['document', '--unit', PasX, '--db', Db, '--stubs', '--apply', '--json'], FWorkB).ExitCode = 0);
  FRec.Note('b04', TD1.Spawn(['document', '--unit', PasY, '--db', Db, '--stubs', '--apply', '--json'], FWorkB).ExitCode = 0);
  var XApply: TBytes:= TFile.ReadAllBytes(PasX);
  var YApply: TBytes:= TFile.ReadAllBytes(PasY);
  FRec.Note('b05', TD1.Get(PasX).Contains('drag-lint:auto') and TD1.Get(PasY).Contains('drag-lint:auto'));
  FRec.Note('b06', TD1.Idx(FWorkB, Db, FWorkB) = 0);
  var P: TDLProcResult:= TD1.Spawn(['query', '--name', 'Widget', '--db', Db, '--json'], FWorkB);
  FRec.Note('b07', P.ExitCode = 0);
  var FirstFile: string:= '';
  var Arr: TJSONValue:= TJSONObject.ParseJSONValue(P.StdOut);
  try
    if (Arr is TJSONArray) and (TJSONArray(Arr).Count > 0) then
      FirstFile:= TJSONArray(Arr).Items[0].GetValue<string>('file', '');
  finally
    Arr.Free;
  end;
  FRec.Note('b08', FirstFile <> '', P.StdOut);
  var StrippedIsX: Boolean:= TRegEx.IsMatch(FirstFile, 'projX', [roIgnoreCase]);
  var SB: TDLProcResult:= TD1.Spawn(['document', '--qname', 'dup.Widget', '--db', Db, '--strip', '--apply'], FWorkB);
  FRec.Note('b09', SB.ExitCode = 0);
  FRec.Note('b10', TT53.Count(SB.StdOut, TRegEx.Escape('dup.pas')) = 1, SB.StdOut);
  FRec.Note('b11', TD1.M(SB.StdOut, 'note:\s*1\s*other match\(es\)\s*for\s*dup\.Widget\s*in\s*1\s*other file\(s\)\s*were NOT touched'), SB.StdOut);
  if StrippedIsX then
  begin
    FRec.Note('b12', TT53.BytesEqual(PristineX, PasX));
    FRec.Note('b13', TT53.BytesEqual(YApply, PasY));
  end
  else
  begin
    FRec.Note('b12', TT53.BytesEqual(PristineY, PasY));
    FRec.Note('b13', TT53.BytesEqual(XApply, PasX));
  end;
  var SJ: TDLProcResult:= TD1.Spawn(['document', '--qname', 'dup.Widget', '--db', Db, '--strip', '--apply', '--json'], FWorkB);
  FRec.Note('b14', SJ.ExitCode = 0);
  var SkipCount: Integer:= -1;
  var SkipFiles: TArray<string>:= nil;
  var Obj: TJSONValue:= TJSONObject.ParseJSONValue(SJ.StdOut);
  try
    if Obj is TJSONObject then
    begin
      SkipCount:= Obj.GetValue<Integer>('skippedCount', -1);
      var Files: TJSONArray:= Obj.GetValue<TJSONArray>('skippedFiles');
      if Files <> nil then
        for var E: TJSONValue in Files do
          SkipFiles:= SkipFiles + [E.Value];
    end;
  finally
    Obj.Free;
  end;
  FRec.Note('b15', SkipCount = 1, SJ.StdOut);
  FRec.Note('b16', (Length(SkipFiles) = 1) and TRegEx.IsMatch(SkipFiles[0], (if StrippedIsX then 'projY' else 'projX'), [roIgnoreCase]), SJ.StdOut);
end;

procedure TDLT5as3StripCollisionTest.SetupFixture;
begin
  FRec:= TT53Rec.Create;
  PartA;
  PartB;
end;

procedure TDLT5as3StripCollisionTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWorkB);
  TDLWorkDir.Drop(FWorkA);
  FRec.Free;
end;

procedure TDLT5as3StripCollisionTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as3StripCollisionTest);

end.
