unit DLT.T5as5.ExceptionHandles;

/// <summary>Twin of tests\autodoc\run_doc_exception_handles.ps1: the Catches: fact of `document` -- one entry per handler with
/// its disposition, positive controls, order and cap, the DFM Handles: line beside it, apply convergence, and the
/// docs.dialog_routines / docs.max_handles knobs read from a dotted .drag-lint.json in the cwd.</summary>
/// <remarks>27 checks -> 27 tests (one per Check line). The three fixture texts are the runner's here-strings, kept as data files
/// (fx\exc-*.txt). Every engine call is a spawned lane engine (the config arm depends on fresh-process config loading).
/// Not blocked: the scan's "LSP" is a comment and ".drag-lint" the scratch config. Category t5as5.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: DUnitX / FireDAC are not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit
  DLT.T2c4.Common;

type
  /// <summary>run_doc_exception_handles.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as5')]
  TDLT5as5ExceptionHandlesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure ExcHandlesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.T5as5.Common;

const
  CAP_DEFAULT = 8;
  CAP_CONFIG = 3;

type
  TExcRun = class
  strict private
    FRec: TC4Rec;
    FScratch: string;
    FDb: string;
    FTarget: string;
    function DocFor(const pQName: string; const pCwd: string = ''): string;
    procedure Eq(const pId, pQName, pWant: string);
    procedure ConfigArm;
  public
    constructor Create(pRec: TC4Rec);
    procedure Run;
  end;

function Flat(const pDoc: string): string;
begin
  Result:= TRegEx.Replace(TRegEx.Replace(pDoc, '\r?\n\s*///\s?', ' '), '\s+', ' ');
end;

/// <summary>The runner's CatchesOf: False is its $null.</summary>
function CatchesOf(const pDoc: string; out pVal: string): Boolean;
begin
  var M: TMatch:= TRegEx.Match(Flat(pDoc), 'Catches: ([^<]*?)\s*(?=<|$)');
  Result:= M.Success;
  pVal:= (if Result then M.Groups[1].Value.Trim else '');
end;

function Cv(const pDoc: string): string;
begin
  if not CatchesOf(pDoc, Result) then
    Result:= '<null>';
end;

function IMatch(const pText, pRx: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pRx, [roIgnoreCase]);
end;

constructor TExcRun.Create(pRec: TC4Rec);
begin
  inherited Create;
  FRec:= pRec;
end;

function TExcRun.DocFor(const pQName, pCwd: string): string;
begin
  Result:= T5S5.Eng(['document', '--qname', pQName, '--db', FDb], (if pCwd = '' then TPath.Combine(FScratch, 'cwd') else pCwd)).StdOut;
end;

procedure TExcRun.Eq(const pId, pQName, pWant: string);
begin
  var V: string;
  var Ok: Boolean:= CatchesOf(DocFor(pQName), V) and SameText(V, pWant);
  FRec.Add(pId, Ok, 'got: ''' + V + '''');
end;

procedure TExcRun.ConfigArm;
begin
  var CfgDir: string:= TPath.Combine(FScratch, 'cfg');
  TDirectory.CreateDirectory(CfgDir);
  var Cfg: string:= TPath.Combine(CfgDir, '.drag-lint.json');
  var V: string;
  T5S5.Put(Cfg, '{ "docs": { "dialog_routines": [] } }');
  V:= Cv(DocFor('exchandles.DialogHandler', CfgDir));
  FRec.Add('dialog_routines: [] is the OFF switch -- the dialog handler becomes (swallowed)', SameText(V, 'EConvertError (swallowed)'), 'got: ' + V);
  T5S5.Put(Cfg, '{ "docs": { "dialog_routines": ["Log"] } }');
  V:= Cv(DocFor('exchandles.SwallowHandler', CfgDir));
  FRec.Add('a custom list replaces the built-in one -- Log becomes the dialog witness', SameText(V, 'EFOpenError (dialog: Log)'), 'got: ' + V);
  T5S5.Put(Cfg, '{ "docs": { "dialog_routines": ["log"] } }');
  V:= Cv(DocFor('exchandles.SwallowHandler', CfgDir));
  FRec.Add('the match is case-insensitive and the witness keeps the SOURCE spelling', SameText(V, 'EFOpenError (dialog: Log)'), 'got: ' + V);
  T5S5.Put(Cfg, '{ "docs": { "max_handles": 3 } }');
  var D: string:= DocFor('exchandles.CapHandler', CfgDir);
  V:= Cv(D);
  FRec.Add('max_handles: 3 caps at three with (+7 more)', IMatch(V, '\(\+7 more\)$') and (TRegEx.Matches(V, '\(swallowed\)').Count = CAP_CONFIG), 'got: ' + V);
end;

procedure TExcRun.Run;
begin
  FScratch:= TDLWorkDir.New('t5as5exc');
  try
    TDirectory.CreateDirectory(TPath.Combine(FScratch, 'cwd'));
    FTarget:= TPath.Combine(FScratch, 'exchandles.pas');
    FDb:= TPath.Combine(FScratch, 'exchandles.sqlite');
    T5S5.PutFx('exc-exchandles.pas.txt', FTarget);
    T5S5.PutFx('exc-uCatchForm.pas.txt', TPath.Combine(FScratch, 'uCatchForm.pas'));
    T5S5.PutFx('exc-uCatchForm.dfm.txt', TPath.Combine(FScratch, 'uCatchForm.dfm'));
    T5S5.Eng(['index', FScratch, '--db', FDb], TPath.Combine(FScratch, 'cwd'));
    FRec.Add('fixture indexed', TFile.Exists(FDb));
    { THE ASK }
    Eq('dialog: on E: EConvertError do ShowMessage(..) -> EConvertError (dialog: ShowMessage)', 'exchandles.DialogHandler', 'EConvertError (dialog: ShowMessage)');
    Eq('swallowed: a handler that only logs -> EFOpenError (swallowed)', 'exchandles.SwallowHandler', 'EFOpenError (swallowed)');
    Eq('re-raise: a bare raise; in the handler -> Exception (re-raise)', 'exchandles.ReraiseHandler', 'Exception (re-raise)');
    Eq('re-raise: raise E through the handler variable -> EInOutError (re-raise)', 'exchandles.ReraiseVarHandler', 'EInOutError (re-raise)');
    Eq('empty: a bare except end is an implicit catch-all -> Exception (empty)', 'exchandles.EmptyHandler', 'Exception (empty)');
    Eq('empty: on E: EAbort do ; -> EAbort (empty)', 'exchandles.EmptyOnHandler', 'EAbort (empty)');
    Eq('else clause counts as on Exception, and keeps its own disposition', 'exchandles.ElseHandler', 'EAbort (swallowed); Exception (dialog: ShowMessage)');
    Eq('raises: a handler raising a DIFFERENT class -> EAlpha (raises EZulu)', 'exchandles.TranslateHandler', 'EAlpha (raises EZulu)');
    Eq('dialog witness keeps the dotted source spelling: Application.MessageBox', 'exchandles.DottedDialogHandler', 'Exception (dialog: Application.MessageBox)');
    Eq('a handler binding WRAPPED across lines (on E: / EConvertError do) is still seen', 'exchandles.WrappedHandler', 'EConvertError (swallowed)');
    Eq('an else that belongs to an if inside the handler is NOT an except-else', 'exchandles.IfElseHandler', 'EAlpha (swallowed)');
    { POSITIVE CONTROLS }
    var V: string;
    var D: string:= DocFor('exchandles.NoHandler');
    FRec.Add('a routine with no try..except gets NO Catches: line (fabrication control)', not CatchesOf(D, V), 'got: ' + D);
    D:= DocFor('exchandles.FinallyOnly');
    FRec.Add('a try..finally contributes nothing', not CatchesOf(D, V), 'got: ' + V);
    D:= DocFor('exchandles.CommentedHandler');
    FRec.Add('a handler inside { }, //, (* *) or a string literal is NOT reported', (not CatchesOf(D, V)) and not IMatch(Flat(D), 'EGhost'), 'got: ' + D);
    { DETERMINISM AND CAPS }
    Eq('entries are ordered by class name, case-insensitive, NOT source order', 'exchandles.OrderHandler', 'EAlpha (swallowed); EZulu (swallowed)');
    Eq('two handlers of one class with one disposition are ONE entry', 'exchandles.DupHandler', 'EDup (swallowed)');
    var CapFound: Boolean:= CatchesOf(DocFor('exchandles.CapHandler'), V);
    FRec.Add('ten handlers are capped at the default 8 with a VISIBLE (+2 more)', CapFound and IMatch(V, '\(\+2 more\)$') and
      (TRegEx.Matches(V, '\(swallowed\)').Count = CAP_DEFAULT), 'got: ' + V);
    FRec.Add('the cap keeps the FIRST eight by name (EThree and ETwo are the ones dropped)', CapFound and not IMatch(V, 'EThree') and
      not IMatch(V, 'ETwo') and IMatch(V, '^EEight'), 'got: ' + V);
    { THE DFM LINE SURVIVES }
    D:= DocFor('uCatchForm.TCatchForm.Button1Click');
    FRec.Add('the DFM event-wiring line is still there: Handles: Button1.OnClick', IMatch(Flat(D), 'Handles: Button1\.OnClick'), 'got: ' + D);
    FRec.Add('and the handler fact is beside it: Catches: Exception (dialog: ShowMessage)', CatchesOf(D, V) and SameText(V, 'Exception (dialog: ShowMessage)'), 'got: ' + V);
    { CONVERGENCE }
    var Cwd: string:= TPath.Combine(FScratch, 'cwd');
    T5S5.Eng(['document', '--unit', FTarget, '--db', FDb, '--apply'], Cwd);
    var H1: TBytes:= TFile.ReadAllBytes(FTarget);
    FRec.Add('apply #1 wrote a Catches: line into the unit', IMatch(TFile.ReadAllText(FTarget), 'Catches: EConvertError \(dialog: ShowMessage\)'),
      'the fact must reach the file, not only --qname output');
    T5S5.Eng(['index', FScratch, '--db', FDb], Cwd);
    T5S5.Eng(['document', '--unit', FTarget, '--db', FDb, '--apply'], Cwd);
    var H2: TBytes:= TFile.ReadAllBytes(FTarget);
    FRec.Add('apply #2 after a reindex is byte-identical (a non-convergent fact is definitely wrong)',
      (Length(H1) = Length(H2)) and ((Length(H1) = 0) or CompareMem(@H1[0], @H2[0], Length(H1))));
    { CONFIG CONTROLS }
    ConfigArm;
  finally
    TDLWorkDir.Drop(FScratch);
  end;
end;

procedure TDLT5as5ExceptionHandlesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var R: TExcRun:= TExcRun.Create(FRec);
  try
    R.Run;
  finally
    R.Free;
  end;
end;

procedure TDLT5as5ExceptionHandlesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as5ExceptionHandlesTest.ExcHandlesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('ExcHandlesCheck', [
    'fixture indexed',
    'dialog: on E: EConvertError do ShowMessage(..) -> EConvertError (dialog: ShowMessage)',
    'swallowed: a handler that only logs -> EFOpenError (swallowed)',
    're-raise: a bare raise; in the handler -> Exception (re-raise)',
    're-raise: raise E through the handler variable -> EInOutError (re-raise)',
    'empty: a bare except end is an implicit catch-all -> Exception (empty)',
    'empty: on E: EAbort do ; -> EAbort (empty)',
    'else clause counts as on Exception, and keeps its own disposition',
    'raises: a handler raising a DIFFERENT class -> EAlpha (raises EZulu)',
    'dialog witness keeps the dotted source spelling: Application.MessageBox',
    'a handler binding WRAPPED across lines (on E: / EConvertError do) is still seen',
    'an else that belongs to an if inside the handler is NOT an except-else',
    'a routine with no try..except gets NO Catches: line (fabrication control)',
    'a try..finally contributes nothing',
    'a handler inside { }, //, (* *) or a string literal is NOT reported',
    'entries are ordered by class name, case-insensitive, NOT source order',
    'two handlers of one class with one disposition are ONE entry',
    'ten handlers are capped at the default 8 with a VISIBLE (+2 more)',
    'the cap keeps the FIRST eight by name (EThree and ETwo are the ones dropped)',
    'the DFM event-wiring line is still there: Handles: Button1.OnClick',
    'and the handler fact is beside it: Catches: Exception (dialog: ShowMessage)',
    'apply #1 wrote a Catches: line into the unit',
    'apply #2 after a reindex is byte-identical (a non-convergent fact is definitely wrong)',
    'dialog_routines: [] is the OFF switch -- the dialog handler becomes (swallowed)',
    'a custom list replaces the built-in one -- Log becomes the dialog witness',
    'the match is case-insensitive and the witness keeps the SOURCE spelling',
    'max_handles: 3 caps at three with (+7 more)']);
  TDUnitX.RegisterTestFixture(TDLT5as5ExceptionHandlesTest);

end.
