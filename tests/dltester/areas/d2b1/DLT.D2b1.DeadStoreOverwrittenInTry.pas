unit DLT.D2b1.DeadStoreOverwrittenInTry;

/// <summary>SHAPE F: a store whose only overwrite sits inside the body of a following try..EXCEPT is live
/// on the exception path, so overwrite-before-read must not report it; the four positive controls
/// (try..finally twin, never read after the try, handler that Continues, ordinary dead store) must
/// still fire.</summary>
/// <remarks>Twin of tests\autotest\run_dead_store_overwritten_in_try.ps1 (5 checks -> 5 tests, same
/// expectations; the fixture text is areas\d2b1\fixtures\uObrShapeF.pas.txt). Category d2b1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_dead_store_overwritten_in_try.ps1 twin.</summary>
  [TestFixture]
  [Category('d2b1')]
  TDLD2bDeadStoreTryTest = class
  strict private
    FWork: string;
    FHits: TArray<Integer>;
    FNames: TArray<string>;
    FRows: TArray<Integer>;
    function RowsIn(const pProc: string): string;
  public
    /// <summary>Lints the fixture once and derives the routine anchors.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The five routine anchors are distinct (the attribution is meaningful).</summary>
    [Test] procedure AnchorsDistinct;
    /// <summary>OverwrittenInTryExcept: the pre-try store is NOT reported.</summary>
    [Test] procedure ShapeFSilent;
    /// <summary>TryFinallyTwin: the finally twin STILL fires (shape F is except-only).</summary>
    [Test] procedure TryFinallyTwinFires;
    /// <summary>NeverReadAfterTry: no post-try read means no protection; STILL fires.</summary>
    [Test] procedure NeverReadAfterTryFires;
    /// <summary>HandlerContinues: an except that Continues does not fall through; STILL fires.</summary>
    [Test] procedure HandlerContinuesFires;
    /// <summary>GenuineDead: an ordinary dead store STILL fires.</summary>
    [Test] procedure GenuineDeadFires;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.D2b1.Common,
  DLT.WorkDir;

const
  PROCS: array[0..4] of string = ('OverwrittenInTryExcept', 'TryFinallyTwin', 'NeverReadAfterTry', 'HandlerContinues', 'GenuineDead');

function TDLD2bDeadStoreTryTest.RowsIn(const pProc: string): string;
begin
  var Mine: TArray<Integer>:= nil;
  for var Row: Integer in FHits do
  begin
    var Best: string:= '(none)';
    for var I: Integer:= 0 to High(FNames) do
      if Row >= FRows[I] then
        Best:= FNames[I];
    if Best = pProc then
      Mine:= Mine + [Row];
  end;
  Result:= '';
  for var R: Integer in Mine do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(R);
end;

procedure TDLD2bDeadStoreTryTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD2b.Stage('deadstoretry', ['uObrShapeF.pas.txt'], Src);
  var FileName: string:= TPath.Combine(Src, 'uObrShapeF.pas');
  var Lines: TArray<string>:= TFile.ReadAllLines(FileName);
  // LAST match: every routine is named twice (interface + implementation).
  for var Name: string in PROCS do
  begin
    var Row: Integer:= 0;
    for var I: Integer:= 0 to High(Lines) do
      if Lines[I].Contains('procedure ' + Name + '(const F: string);') then
        Row:= I + 1;
    FNames:= FNames + [Name];
    FRows:= FRows + [Row];
  end;
  FHits:= TD2b.LinesOf(TD2b.Lint(FileName, FWork, []), 'uObrShapeF.pas', 'overwrite-before-read');
end;

procedure TDLD2bDeadStoreTryTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2bDeadStoreTryTest.AnchorsDistinct;
begin
  var Seen: Integer:= 0;
  for var I: Integer:= 0 to High(FRows) do
  begin
    Assert.IsTrue(FRows[I] > 0, 'anchor found for ' + FNames[I]);
    for var J: Integer:= 0 to I - 1 do
      if FRows[I] = FRows[J] then
        Inc(Seen);
  end;
  Assert.AreEqual(0, Seen, 'anchors collapsed');
end;

procedure TDLD2bDeadStoreTryTest.ShapeFSilent;
begin
  Assert.AreEqual('', RowsIn('OverwrittenInTryExcept'), 'rows of OverwrittenInTryExcept');
end;

procedure TDLD2bDeadStoreTryTest.TryFinallyTwinFires;
begin
  Assert.AreNotEqual('', RowsIn('TryFinallyTwin'), 'TryFinallyTwin rows');
end;

procedure TDLD2bDeadStoreTryTest.NeverReadAfterTryFires;
begin
  Assert.AreNotEqual('', RowsIn('NeverReadAfterTry'), 'NeverReadAfterTry rows');
end;

procedure TDLD2bDeadStoreTryTest.HandlerContinuesFires;
begin
  Assert.AreNotEqual('', RowsIn('HandlerContinues'), 'HandlerContinues rows');
end;

procedure TDLD2bDeadStoreTryTest.GenuineDeadFires;
begin
  Assert.AreNotEqual('', RowsIn('GenuineDead'), 'GenuineDead rows');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2bDeadStoreTryTest);

end.
