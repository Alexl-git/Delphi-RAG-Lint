unit DLT.V169FormsReach2.Poly;

/// <summary>v169 lane FORMS-REACH-2 (P1026-2h slice 2): forms-csv algo v11 proves a polymorphic launch when the index
/// settles it. The fixture tests\fixtures\v169\forms-reach-2 has seven launch shapes from one main form:
/// an interface call with ONE implementation (frmSole, PROVED), an interface call with TWO implementations
/// (frmMulti, UNPROVED, reason names the count), an abstract virtual call with ONE override (frmAbs, PROVED),
/// a class literal handed to a `class of` parameter (frmMeta2, PROVED), a class literal handed over through a
/// local (frmVar, PROVED from data_flows), a local assigned under a condition (frmCond, UNPROVED: not certain)
/// and a class held in a field (frmField, UNPROVED: a class value the index does not tie to a Create). The
/// slice-1 fixture dispatch-forms keeps frmA UNPROVED: its virtual base has a body of its own and two overrides.</summary>
/// <remarks>Every engine call is a SPAWNED engine (DLT.T3s1.Common) on scratch copies of the repo fixtures; no real DB.
/// Category v169formsreach2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>FORMS-REACH-2 polymorphic launch proof checks.</summary>
  [TestFixture]
  [Category('v169formsreach2')]
  TDLV169FormsReach2PolyTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes both fixtures and runs forms-csv once per fixture.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FormsReach2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs7.Common,
  DRagLint.Report.FormsReach;

const
  COL_PROOF = 'Launch proof';
  COL_PATH = 'Proved launch path';
  COL_REASON = 'Unproved reason';
  PROVED = 'PROVED';
  UNPROVED = 'UNPROVED';
  SLICE1_DEFERRAL = 'deferred to FORMS-REACH-2';
  FORMS_REACH2 = 8;
  UNPROVED_REACH2 = 3;

/// The data lines of an --unproved file (header and blank lines dropped).
function UnprovedRows(const pPath: string): TArray<string>;
begin
  Result:= nil;
  if not TFile.Exists(pPath) then Exit;
  var Lines: TArray<string>:= TFile.ReadAllLines(pPath);
  for var I: Integer:= 1 to High(Lines) do
    if Trim(Lines[I]) <> '' then Result:= Result + [Lines[I]];
end;

/// The whole text of a file (UTF-8), '' when it is missing.
function TextOf(const pPath: string): string;
begin
  Result:= if TFile.Exists(pPath) then TFile.ReadAllText(pPath, TEncoding.UTF8) else '';
end;

/// Records the PROVED checks of one form: proof cell, path contains every needle, reason empty.
procedure CheckProved(pRec: TC4Rec; pCsv: TT7Csv; const pForm: string; const pNeedles: array of string);
begin
  pRec.Add(pForm + ' is PROVED', pCsv.CellIs(pForm, COL_PROOF, PROVED), '[' + pCsv.Got(pForm, COL_PROOF) + '] reason [' + pCsv.Got(pForm, COL_REASON) + ']');
  var Path: string:= pCsv.Got(pForm, COL_PATH);
  var Miss: string:= '';
  for var S: string in pNeedles do
    if not ContainsText(Path, S) then Miss:= Miss + ' [' + S + ']';
  pRec.Add(pForm + ' proved path names its evidence', (Path <> '') and (Miss = ''), 'missing' + Miss + ' in [' + Path + ']');
end;

/// Records the UNPROVED checks of one form: proof cell, reason contains every needle and no slice-1 deferral.
procedure CheckUnproved(pRec: TC4Rec; pCsv: TT7Csv; const pForm: string; const pNeedles: array of string);
begin
  var R: string:= pCsv.Got(pForm, COL_REASON);
  pRec.Add(pForm + ' is UNPROVED', pCsv.CellIs(pForm, COL_PROOF, UNPROVED), '[' + pCsv.Got(pForm, COL_PROOF) + ']');
  var Miss: string:= '';
  for var S: string in pNeedles do
    if not ContainsText(R, S) then Miss:= Miss + ' [' + S + ']';
  pRec.Add(pForm + ' reason names what the index lacks', (Miss = '') and not ContainsText(R, SLICE1_DEFERRAL), 'missing' + Miss + ' in [' + R + ']');
end;

procedure TDLV169FormsReach2PolyTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v169formsreach2');
  try
    { 1. the forms-reach-2 fixture }
    var Dir: string:= TT4s7.PrepFixture(Fx, 'tests\fixtures\v169\forms-reach-2', 'fx', '');
    var Db: string:= TT4fDb.Guard(Fx.P('reach2.sqlite'));
    var Out: string:= Fx.P('reach2.csv');
    var Unp: string:= Fx.P('reach2-unproved.csv');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Dir, '--db', Db]);
    FRec.Add('index forms-reach-2 exits 0', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    var Fc: TDLProcResult:= TT3.Go(Fx, ['forms-csv', '--project', Dir + '\FormsReach2.dproj', '--db', Db, '--output', Out, '--unproved', Unp]);
    FRec.Add('forms-csv forms-reach-2 exits 0', Fc.ExitCode = 0, 'exit=' + IntToStr(Fc.ExitCode) + ' ' + Fc.StdErr);
    var Csv: TT7Csv:= TT7Csv.Create(TextOf(Out));
    try
      FRec.Add('8 data rows', Csv.RowCount = FORMS_REACH2, 'got ' + IntToStr(Csv.RowCount));
      FRec.Add('footer says forms-csv algorithm v11', ContainsText(Csv.Footer, '# forms-csv algorithm v11 |'), Csv.Footer);
      CheckProved(FRec, Csv, 'frmSole', ['TfrmMain.btnSoleClick', 'TSoleOpener.OpenSole', 'ISoleOpener.OpenSole', 'sole implementation', 'FR2.Openers.pas:']);
      CheckProved(FRec, Csv, 'frmAbs', ['TfrmMain.btnAbsClick', 'TLauncherImpl.Launch', 'TLauncherBase.Launch', 'sole override', 'abstract']);
      CheckProved(FRec, Csv, 'frmMeta2', ['TfrmMain.btnMetaClick', 'TfrmMain.OpenChild', 'TfrmMeta2', 'TfrmMeta2 handed over at FR2.Main.pas:84']);
      CheckProved(FRec, Csv, 'frmVar', ['TfrmMain.btnVarClick', 'TfrmMain.OpenChild', 'TfrmVar handed over at FR2.Main.pas:92']);
      CheckUnproved(FRec, Csv, 'frmMulti', ['IMultiOpener.OpenMulti', '2 implementations']);
      CheckUnproved(FRec, Csv, 'frmCond', ['metaclass hand-over', 'FR2.Main.pas:102', 'certainty']);
      CheckUnproved(FRec, Csv, 'frmField', ['FR2.Main.pas:59', 'class variable']);
      FRec.Add('existing columns unchanged: frmSole How to open', Csv.CellIs('frmSole', 'How to open', 'Open Sole'), '[' + Csv.Got('frmSole', 'How to open') + ']');
    finally
      Csv.Free;
    end;
    var Rows: TArray<string>:= UnprovedRows(Unp);
    FRec.Add('--unproved lists exactly frmCond, frmField, frmMulti', (Length(Rows) = UNPROVED_REACH2) and StartsText('"frmCond",', Rows[0]) and
      StartsText('"frmField",', Rows[1]) and StartsText('"frmMulti",', Rows[2]), '[' + string.Join(' | ', Rows) + ']');
    FRec.Add('stderr summary counts 5 proved, 3 unproved', ContainsText(Fc.StdErr, 'forms-csv: launch proof: 5 proved, 3 unproved'), '[' + Fc.StdErr + ']');
    { 2. dispatch-forms: the virtual base has a body and two overrides, so frmA stays UNPROVED }
    var Dir2: string:= TT4s7.PrepFixture(Fx, 'tests\fixtures\dispatch-forms', 'fx2', '');
    var Db2: string:= TT4fDb.Guard(Fx.P('dispatch.sqlite'));
    var Out2: string:= Fx.P('dispatch.csv');
    var Ix2: TDLProcResult:= TT3.Go(Fx, ['index', Dir2, '--db', Db2]);
    FRec.Add('index dispatch-forms exits 0', Ix2.ExitCode = 0, 'exit=' + IntToStr(Ix2.ExitCode));
    var Fc2: TDLProcResult:= TT3.Go(Fx, ['forms-csv', '--project', Dir2 + '\DispatchForms.dproj', '--db', Db2, '--output', Out2]);
    FRec.Add('forms-csv dispatch-forms exits 0', Fc2.ExitCode = 0, 'exit=' + IntToStr(Fc2.ExitCode));
    var Csv2: TT7Csv:= TT7Csv.Create(TextOf(Out2));
    try
      CheckUnproved(FRec, Csv2, 'frmA', ['TPlanBase.EditForm']);
      CheckProved(FRec, Csv2, 'frmC', ['TfrmC', 'handed over']);
    finally
      Csv2.Free;
    end;
    { 3. white box: a dispatch hop is provable exactly when it carries its proof }
    var Reach: TFormsReach:= TFormsReach.Create('');
    try
      var H: TReachHop:= Default(TReachHop);
      H.Handler := 'TfrmMain.btnXClick';
      H.OpenedBy:= 'TImpl.Open';
      H.ToClass := 'TfrmX';
      H.Kind    := rskDirect;
      H.SitePath:= 'X.pas';
      H.SiteLine:= 1;
      H.Via     := 'via U.IOpen.Open (interface dispatch)';
      H.ViaGap  := 'U.IOpen.Open has 2 implementations';
      var R1: string:= Reach.HopRefusal(H);
      FRec.Add('HopRefusal: unproved dispatch names its gap', ContainsText(R1, 'has 2 implementations'), '[' + R1 + ']');
      H.ViaProof:= 'sole implementation of U.IOpen.Open';
      H.ViaGap  := '';
      FRec.Add('HopRefusal: proved dispatch is provable', Reach.HopRefusal(H) = '', '[' + Reach.HopRefusal(H) + ']');
    finally
      Reach.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLV169FormsReach2PolyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV169FormsReach2PolyTest.T1FormsReach2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FormsReach2Check', [
    'index forms-reach-2 exits 0',
    'forms-csv forms-reach-2 exits 0',
    '8 data rows',
    'footer says forms-csv algorithm v11',
    'frmSole is PROVED', 'frmSole proved path names its evidence',
    'frmAbs is PROVED', 'frmAbs proved path names its evidence',
    'frmMeta2 is PROVED', 'frmMeta2 proved path names its evidence',
    'frmVar is PROVED', 'frmVar proved path names its evidence',
    'frmMulti is UNPROVED', 'frmMulti reason names what the index lacks',
    'frmCond is UNPROVED', 'frmCond reason names what the index lacks',
    'frmField is UNPROVED', 'frmField reason names what the index lacks',
    'existing columns unchanged: frmSole How to open',
    '--unproved lists exactly frmCond, frmField, frmMulti',
    'stderr summary counts 5 proved, 3 unproved',
    'index dispatch-forms exits 0',
    'forms-csv dispatch-forms exits 0',
    'frmA is UNPROVED', 'frmA reason names what the index lacks',
    'frmC is PROVED', 'frmC proved path names its evidence',
    'HopRefusal: unproved dispatch names its gap',
    'HopRefusal: proved dispatch is provable']);
  TDUnitX.RegisterTestFixture(TDLV169FormsReach2PolyTest);

end.