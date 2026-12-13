unit DLT.V169FormsReach1.Proof;

/// <summary>v169 lane FORMS-REACH-1 (P1026-2h slice 1): forms-csv appends three columns after Notes -- Launch proof
/// (PROVED / UNPROVED), Proved launch path, Unproved reason -- and --unproved writes the UNPROVED list with its reason.
/// The fixture tests\fixtures\v169\forms-reach has a direct Create (frmDirect), a factory that creates the form the
/// main form then ShowModals (frmReport), an Application.CreateForm in the .dpr shown through its global (frmAuto) and
/// a metaclass hand-over OpenChild(TfrmMeta) that slice 1 must NOT prove (reason names FORMS-REACH-2). The
/// dispatch-forms fixture adds an interface-dispatch launch (frmA) and a class reference through a variable (frmD).</summary>
/// <remarks>Every engine call is a SPAWNED engine (DLT.T3s1.Common) on scratch copies of the repo fixtures; no real DB.
/// Category v169formsreach1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>FORMS-REACH-1 launch proof checks.</summary>
  [TestFixture]
  [Category('v169formsreach1')]
  TDLV169FormsReach1ProofTest = class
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
    procedure T1FormsReachCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs7.Common,
  DRagLint.Charts.Adapter.FormsCsv,
  DRagLint.Report.FormsReach;

const
  OLD_HEADER = '#,Form,Unit,How to open,Click,Control type,Handler,Opened by,Modal,Before you start,Other ways in,Confidence,Tester result,Notes';
  NEW_COLS = ',Launch proof,Proved launch path,Unproved reason';
  COL_PROOF = 'Launch proof';
  COL_PATH = 'Proved launch path';
  COL_REASON = 'Unproved reason';
  PROVED = 'PROVED';
  UNPROVED = 'UNPROVED';
  UNPROVED_HEADER = 'Form,Unit,Unproved reason,Evidence';
  FORMS_REACH = 5;
  FORMS_DISPATCH = 4;
  DPR_MAIN_LINE = 4; // the live CreateForm line of the inline .dpr text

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

/// The first line of a file, '' when it is missing.
function FirstLine(const pPath: string): string;
begin
  Result:= '';
  if not TFile.Exists(pPath) then Exit;
  var Lines: TArray<string>:= TFile.ReadAllLines(pPath);
  if Length(Lines) > 0 then Result:= Lines[0];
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
  pRec.Add(pForm + ' has no unproved reason', pCsv.Got(pForm, COL_REASON) = '', '[' + pCsv.Got(pForm, COL_REASON) + ']');
end;

procedure TDLV169FormsReach1ProofTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v169formsreach1');
  try
    { 1. the forms-reach fixture }
    var Dir: string:= TT4s7.PrepFixture(Fx, 'tests\fixtures\v169\forms-reach', 'fx', '');
    var Db: string:= TT4fDb.Guard(Fx.P('reach.sqlite'));
    var Out: string:= Fx.P('reach.csv');
    var Unp: string:= Fx.P('reach-unproved.csv');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Dir, '--db', Db]);
    FRec.Add('index forms-reach exits 0', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    { No --root: the .dpr auto-creates TfrmMain then TfrmAuto; the VCL main form is the FIRST form CreateForm of the main block. }
    var Fc: TDLProcResult:= TT3.Go(Fx, ['forms-csv', '--project', Dir + '\FormsReach.dproj', '--db', Db, '--output', Out, '--unproved', Unp]);
    FRec.Add('forms-csv --unproved exits 0', Fc.ExitCode = 0, 'exit=' + IntToStr(Fc.ExitCode) + ' ' + Fc.StdErr);
    var Csv: TT7Csv:= TT7Csv.Create(TextOf(Out));
    try
      FRec.Add('header keeps the 14 columns and appends the 3 proof columns', Csv.Header = OLD_HEADER + NEW_COLS, Csv.Header);
      FRec.Add('footer stays in the Notes column', TRegEx.IsMatch(Csv.Footer, '^,{13}"# forms-csv algorithm v\d+ \|'), Csv.Footer);
      FRec.Add('root auto-detected as the first CreateForm (frmMain is the main form)', Csv.CellIs('frmMain', 'How to open', 'Main form (opens at startup)'), '[' + Csv.Got('frmMain', 'How to open') + ']');
      FRec.Add('frmAuto is reached from frmMain, not taken as the root', Csv.CellIs('frmAuto', 'How to open', 'Open Auto'), '[' + Csv.Got('frmAuto', 'How to open') + ']');
      FRec.Add('5 data rows', Csv.RowCount = FORMS_REACH, 'got ' + IntToStr(Csv.RowCount));
      CheckProved(FRec, Csv, 'frmMain', ['Application.CreateForm(TfrmMain', 'FormsReach.dpr:']);
      CheckProved(FRec, Csv, 'frmDirect', ['TfrmMain.btnDirectClick', 'FR.Main.pas:']);
      CheckProved(FRec, Csv, 'frmReport', ['TfrmMain.btnReportClick', 'NewReport', 'FR.Factory.pas:']);
      CheckProved(FRec, Csv, 'frmAuto', ['TfrmMain.btnAutoClick', 'Application.CreateForm(TfrmAuto', 'FormsReach.dpr:']);
      FRec.Add('frmMeta is UNPROVED', Csv.CellIs('frmMeta', COL_PROOF, UNPROVED), '[' + Csv.Got('frmMeta', COL_PROOF) + ']');
      var R: string:= Csv.Got('frmMeta', COL_REASON);
      FRec.Add('frmMeta reason: metaclass hand-over deferred to FORMS-REACH-2', ContainsText(R, 'metaclass hand-over') and ContainsText(R, 'FORMS-REACH-2'), '[' + R + ']');
      FRec.Add('frmMeta reason names the hand-over site', ContainsText(R, 'FR.Main.pas:'), '[' + R + ']');
      FRec.Add('frmMeta has no proved path', Csv.Got('frmMeta', COL_PATH) = '', '[' + Csv.Got('frmMeta', COL_PATH) + ']');
      FRec.Add('existing columns unchanged: frmDirect How to open', Csv.CellIs('frmDirect', 'How to open', 'Open Direct'), '[' + Csv.Got('frmDirect', 'How to open') + ']');
      FRec.Add('existing columns unchanged: frmMeta Confidence', TRegEx.IsMatch(Csv.Got('frmMeta', 'Confidence'), '^(traced|handler-only|unresolved)$'), '[' + Csv.Got('frmMeta', 'Confidence') + ']');
    finally
      Csv.Free;
    end;
    var Cf: TArray<TDprCreateForm>:= ParseDprCreateForms('begin'#13#10'  { Application.CreateForm(TfrmOld, frmOld); }'#13#10'  // Application.CreateForm(TfrmOff, frmOff);'#13#10'  Application.CreateForm(TfrmMain, frmMain);'#13#10'  Application.Run;'#13#10'end.');
    FRec.Add('dpr reader skips commented-out CreateForm statements', (Length(Cf) = 1) and (Cf[0].FormClass = 'TfrmMain') and (Cf[0].VarName = 'frmMain') and (Cf[0].Line = DPR_MAIN_LINE), 'got ' + IntToStr(Length(Cf)));
    FRec.Add('compare reads the extended header as a forms CSV', IsFormsCsv(OLD_HEADER + NEW_COLS + #13#10 + '1,a'), OLD_HEADER + NEW_COLS);
    FRec.Add('--unproved file header', FirstLine(Unp) = UNPROVED_HEADER, '[' + FirstLine(Unp) + ']');
    var Rows: TArray<string>:= UnprovedRows(Unp);
    FRec.Add('--unproved lists exactly frmMeta', (Length(Rows) = 1) and StartsText('"frmMeta","FR.Meta",', Rows[0]), '[' + string.Join(' | ', Rows) + ']');
    FRec.Add('--unproved row carries the reason', (Length(Rows) = 1) and ContainsText(Rows[0], 'metaclass hand-over'), '[' + string.Join(' | ', Rows) + ']');
    FRec.Add('stderr summary counts 4 proved, 1 unproved', ContainsText(Fc.StdErr, 'forms-csv: launch proof: 4 proved, 1 unproved'), '[' + Fc.StdErr + ']');
    { 2. the dispatch-forms fixture: polymorphic launches stay UNPROVED in slice 1 }
    var Dir2: string:= TT4s7.PrepFixture(Fx, 'tests\fixtures\dispatch-forms', 'fx2', '');
    var Db2: string:= TT4fDb.Guard(Fx.P('dispatch.sqlite'));
    var Out2: string:= Fx.P('dispatch.csv');
    var Ix2: TDLProcResult:= TT3.Go(Fx, ['index', Dir2, '--db', Db2]);
    FRec.Add('index dispatch-forms exits 0', Ix2.ExitCode = 0, 'exit=' + IntToStr(Ix2.ExitCode));
    var Fc2: TDLProcResult:= TT3.Go(Fx, ['forms-csv', '--project', Dir2 + '\DispatchForms.dproj', '--db', Db2, '--output', Out2]);
    FRec.Add('forms-csv dispatch-forms exits 0', Fc2.ExitCode = 0, 'exit=' + IntToStr(Fc2.ExitCode));
    var Csv2: TT7Csv:= TT7Csv.Create(TextOf(Out2));
    try
      FRec.Add('dispatch-forms: 4 data rows', Csv2.RowCount = FORMS_DISPATCH, 'got ' + IntToStr(Csv2.RowCount));
      var RA: string:= Csv2.Got('frmA', COL_REASON);
      FRec.Add('frmA (interface dispatch) is UNPROVED with a dispatch reason', Csv2.CellIs('frmA', COL_PROOF, UNPROVED) and ContainsText(RA, 'dispatch'), '[' + Csv2.Got('frmA', COL_PROOF) + '] [' + RA + ']');
      FRec.Add('frmC (class reference argument) is UNPROVED as a metaclass hand-over', Csv2.CellIs('frmC', COL_PROOF, UNPROVED) and ContainsText(Csv2.Got('frmC', COL_REASON), 'metaclass hand-over'), '[' + Csv2.Got('frmC', COL_REASON) + ']');
      FRec.Add('frmD (class through a variable) is UNPROVED with a reason', Csv2.CellIs('frmD', COL_PROOF, UNPROVED) and (Csv2.Got('frmD', COL_REASON) <> ''), '[' + Csv2.Got('frmD', COL_REASON) + ']');
      FRec.Add('frmMain of dispatch-forms is PROVED by its CreateForm', Csv2.CellIs('frmMain', COL_PROOF, PROVED), '[' + Csv2.Got('frmMain', COL_PROOF) + ']');
    finally
      Csv2.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLV169FormsReach1ProofTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV169FormsReach1ProofTest.T1FormsReachCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FormsReachCheck', [
    'index forms-reach exits 0',
    'forms-csv --unproved exits 0',
    'header keeps the 14 columns and appends the 3 proof columns',
    'footer stays in the Notes column',
    'root auto-detected as the first CreateForm (frmMain is the main form)',
    'frmAuto is reached from frmMain, not taken as the root',
    '5 data rows',
    'frmMain is PROVED', 'frmMain proved path names its evidence', 'frmMain has no unproved reason',
    'frmDirect is PROVED', 'frmDirect proved path names its evidence', 'frmDirect has no unproved reason',
    'frmReport is PROVED', 'frmReport proved path names its evidence', 'frmReport has no unproved reason',
    'frmAuto is PROVED', 'frmAuto proved path names its evidence', 'frmAuto has no unproved reason',
    'frmMeta is UNPROVED',
    'frmMeta reason: metaclass hand-over deferred to FORMS-REACH-2',
    'frmMeta reason names the hand-over site',
    'frmMeta has no proved path',
    'existing columns unchanged: frmDirect How to open',
    'existing columns unchanged: frmMeta Confidence',
    'compare reads the extended header as a forms CSV',
    'dpr reader skips commented-out CreateForm statements',
    '--unproved file header',
    '--unproved lists exactly frmMeta',
    '--unproved row carries the reason',
    'stderr summary counts 4 proved, 1 unproved',
    'index dispatch-forms exits 0',
    'forms-csv dispatch-forms exits 0',
    'dispatch-forms: 4 data rows',
    'frmA (interface dispatch) is UNPROVED with a dispatch reason',
    'frmC (class reference argument) is UNPROVED as a metaclass hand-over',
    'frmD (class through a variable) is UNPROVED with a reason',
    'frmMain of dispatch-forms is PROVED by its CreateForm']);
  TDUnitX.RegisterTestFixture(TDLV169FormsReach1ProofTest);

end.