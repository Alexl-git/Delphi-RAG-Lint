unit DLT.Doc2.P3Ui;

/// <summary>Auto-Document phase 3: the UI-affinity fact ("UI thread only ...") from curated UI types and from ancestry.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_ui.ps1 (19 checks -> 19 tests). Category doc2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_doc_p3_ui.ps1 twin.</summary>
  [TestFixture]
  [Category('doc2')]
  TDLD2P3UiTest = class
  strict private
    FWork: string;
    FDb: string;
    FTarget: string;
    FIdxRc: Integer;
    FApplyRc: Integer;
    FPre: TArray<string>;
    FMd5Cycle1: string;
    FMd5Cycle2: string;
    FBlkUi: string;
    FBlkAnc: string;
    FBlkNoUi: string;
    FWhole: string;
    FStoredUi: string;
    FStoredNoUi: string;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>PRECONDITION: FPanel is typed with a CURATED name (direct arm).</summary>
    [Test] procedure PreconditionCuratedType;
    /// <summary>PRECONDITION: FDerived is typed TMyPanel, which is NOT a curated name (ancestry arm).</summary>
    [Test] procedure PreconditionAncestryType;
    /// <summary>apply exits 0.</summary>
    [Test] procedure ApplyExitsZero;
    /// <summary>de-vacuator: TouchesUi got a doc block.</summary>
    [Test] procedure TouchesUiGotBlock;
    /// <summary>de-vacuator: TouchesUiByAncestry got a doc block.</summary>
    [Test] procedure AncestryGotBlock;
    /// <summary>de-vacuator: NoUi got a doc block (so a missing UI line is a real absence).</summary>
    [Test] procedure NoUiGotBlock;
    /// <summary>1. TouchesUi renders a "UI thread only" line.</summary>
    [Test] procedure TouchesUiHasLine;
    /// <summary>1. That line names FPanel.</summary>
    [Test] procedure TouchesUiNamesFPanel;
    /// <summary>2. TouchesUiByAncestry renders a "UI thread only" line (ANCESTRY arm).</summary>
    [Test] procedure AncestryHasLine;
    /// <summary>2. That line names FDerived.</summary>
    [Test] procedure AncestryNamesFDerived;
    /// <summary>3. NoUi has NO "UI thread only" line.</summary>
    [Test] procedure NoUiHasNoLine;
    /// <summary>3. The non-UI field FCount is never named as a UI touch.</summary>
    [Test] procedure NonUiFieldNeverNamed;
    /// <summary>4. No doc text anywhere claims "thread-safe" or "thread safe".</summary>
    [Test] procedure NoThreadSafeClaim;
    /// <summary>5. symbol_facts.ui_affinity is non-empty for TouchesUi.</summary>
    [Test] procedure StoredUiNonEmpty;
    /// <summary>5. symbol_facts.ui_affinity is empty or NULL for NoUi.</summary>
    [Test] procedure StoredNoUiEmpty;
    /// <summary>6. A second apply after a reindex is byte-identical.</summary>
    [Test] procedure SecondApplyByteIdentical;
    /// <summary>ENCODING: the applied file is strict 7-bit ASCII.</summary>
    [Test] procedure EncodingAscii;
    /// <summary>ENCODING: the applied file has no bare LF (CRLF throughout).</summary>
    [Test] procedure EncodingCrlf;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.FX,
  DLT.Doc2.Util,
  DLT.WorkDir,
  DLT.Json;

const
  UI_RE = '^\s*(UI thread only.*)$';

function Stored(const pDb, pWork, pColumn, pName: string): string;
begin
  var R: TDLSqlResult:= TFX.Sql(pDb, pWork, 'SELECT f.' + pColumn + ' AS v FROM symbols s JOIN symbol_facts f ON f.symbol_id = s.id WHERE s.name = ''' + pName + '''');
  if R.RowCount = 0 then
    Result:= '<norow>'
  else
    Result:= R.Cell(0, 'v').Trim;
end;

function BlockOf(const pDb, pWork, pTarget, pName: string): string;
begin
  Result:= TD2.BlockAtLine(TFile.ReadAllLines(pTarget), TD2.DeclLine(pDb, pName, pWork));
end;

function CountLines(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if TRegEx.IsMatch(L, pPattern) then
      Inc(Result);
end;

procedure TDLD2P3UiTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('d2ui', ['tests\autodoc\fixtures\docp3\ui.pas'], Src);
  FTarget:= TPath.Combine(Src, 'ui.pas');
  FDb:= TPath.Combine(FWork, 'u.sqlite');
  FIdxRc:= TFX.Index(Src, FDb, FWork).ExitCode;
  FPre:= TFile.ReadAllLines(FTarget);
  FApplyRc:= TD2.Apply(FTarget, FDb, FWork).ExitCode;
  FMd5Cycle1:= TD2.Md5(FTarget);
  TFX.Index(Src, FDb, FWork);
  var Lines: TArray<string>:= TFile.ReadAllLines(FTarget);
  FBlkUi:= TD2.BlockAbove(Lines, '^\s*procedure TouchesUi;');
  FBlkAnc:= TD2.BlockAbove(Lines, '^\s*procedure TouchesUiByAncestry;');
  FBlkNoUi:= TD2.BlockAbove(Lines, '^\s*procedure NoUi;');
  FWhole:= TFile.ReadAllText(FTarget);
  FStoredUi:= Stored(FDb, FWork, 'ui_affinity', 'TouchesUi');
  FStoredNoUi:= Stored(FDb, FWork, 'ui_affinity', 'NoUi');
  TD2.Apply(FTarget, FDb, FWork);
  FMd5Cycle2:= TD2.Md5(FTarget);
end;

procedure TDLD2P3UiTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2P3UiTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLD2P3UiTest.PreconditionCuratedType;
begin
  Assert.AreEqual(1, CountLines(FPre, 'FPanel: TCustomPanel;'), 'fixture lines');
end;

procedure TDLD2P3UiTest.PreconditionAncestryType;
begin
  Assert.AreEqual(1, CountLines(FPre, 'FDerived: TMyPanel;'), 'fixture lines');
end;

procedure TDLD2P3UiTest.ApplyExitsZero;
begin
  Assert.AreEqual(0, FApplyRc, 'document exit');
end;

procedure TDLD2P3UiTest.TouchesUiGotBlock;
begin
  Assert.AreNotEqual('', FBlkUi, 'no block');
end;

procedure TDLD2P3UiTest.AncestryGotBlock;
begin
  Assert.AreNotEqual('', FBlkAnc, 'no block');
end;

procedure TDLD2P3UiTest.NoUiGotBlock;
begin
  Assert.AreNotEqual('', FBlkNoUi, 'no block');
end;

procedure TDLD2P3UiTest.TouchesUiHasLine;
begin
  Assert.AreNotEqual('', TD2.FactLine(FBlkUi, UI_RE), TD2.Flat(FBlkUi));
end;

procedure TDLD2P3UiTest.TouchesUiNamesFPanel;
begin
  Assert.IsTrue(TRegEx.IsMatch(TD2.FactLine(FBlkUi, UI_RE), '\bFPanel\b'), TD2.FactLine(FBlkUi, UI_RE));
end;

procedure TDLD2P3UiTest.AncestryHasLine;
begin
  Assert.AreNotEqual('', TD2.FactLine(FBlkAnc, UI_RE), TD2.Flat(FBlkAnc));
end;

procedure TDLD2P3UiTest.AncestryNamesFDerived;
begin
  Assert.IsTrue(TRegEx.IsMatch(TD2.FactLine(FBlkAnc, UI_RE), '\bFDerived\b'), TD2.FactLine(FBlkAnc, UI_RE));
end;

procedure TDLD2P3UiTest.NoUiHasNoLine;
begin
  Assert.AreEqual('', TD2.FactLine(FBlkNoUi, UI_RE), TD2.Flat(FBlkNoUi));
end;

procedure TDLD2P3UiTest.NonUiFieldNeverNamed;
begin
  Assert.IsFalse(TRegEx.IsMatch(TD2.FactLine(FBlkUi, UI_RE) + ' ' + TD2.FactLine(FBlkAnc, UI_RE), '\bFCount\b'), 'FCount named');
end;

procedure TDLD2P3UiTest.NoThreadSafeClaim;
begin
  Assert.IsFalse(TRegEx.IsMatch(FWhole, '(?i)thread[- ]safe'), 'thread-safe claim');
end;

procedure TDLD2P3UiTest.StoredUiNonEmpty;
begin
  Assert.IsTrue((FStoredUi <> '') and (FStoredUi <> '<norow>'), FStoredUi);
end;

procedure TDLD2P3UiTest.StoredNoUiEmpty;
begin
  Assert.IsTrue((FStoredNoUi = '') or (FStoredNoUi = '<norow>'), FStoredNoUi);
end;

procedure TDLD2P3UiTest.SecondApplyByteIdentical;
begin
  Assert.AreEqual(FMd5Cycle1, FMd5Cycle2, 'md5 changed');
end;

procedure TDLD2P3UiTest.EncodingAscii;
begin
  Assert.IsTrue(TD2.IsAscii(FTarget), 'non-ASCII byte');
end;

procedure TDLD2P3UiTest.EncodingCrlf;
begin
  Assert.IsTrue(TD2.IsCrlf(FTarget), 'bare LF');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2P3UiTest);

end.
