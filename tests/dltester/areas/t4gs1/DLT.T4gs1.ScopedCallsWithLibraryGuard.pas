unit DLT.T4gs1.ScopedCallsWithLibraryGuard;

/// <summary>Twin of run_scoped_calls_with_library_guard.ps1 (149 IC): the calls pass may be SCOPED with a library extra store attached exactly when the library is the one the DB was bound to. S1 unchanged library + comment edit = SCOPED with rows (refs, call edges, ref_types, ref_element_types, ref_receivers) identical to a whole-DB run (DRAGLINT_NO_SCOPED_RESOLVE=1); S5 the same without a library; S2 a re-indexed library = WHOLE ("the library changed"); S3 a new declared type name = WHOLE (type-name gate); S4 a scoped no-library pass followed by the library again = WHOLE (external_stores partial).</summary>
/// <remarks>Same 15 checks as the runner (one test per Check line; the S1 / S5 identity checks keep their positive controls). The "library" is a scratch DB indexed from fixtures\uLib.pas.txt and passed with --library-db; no real library DB is touched. Fixtures: uLib / uCaller / uEdit / uUser (*.pas.txt) and the two dump queries (scopedDump.sql.txt, scopedDerived.sql.txt), the runner here-strings verbatim; the five uFill units are generated. DRAGLINT_NO_SCOPED_RESOLVE is set around each whole-DB index run. One 2 s pause (indexed_at has 1-second resolution). The engine is SPAWNED (DLT.T3s1.Common). Category t4gs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_scoped_calls_with_library_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4gs1')]
  TDLT4gs1ScopedCallsWithLibraryGuardTest = class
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
    procedure T1ScopedCallsWithLibraryGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.T4gs1.Common;

const
  CEnvWhole = 'DRAGLINT_NO_SCOPED_RESOLVE';
  CFillUnit = 'unit uFill%0:d;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TFill%0:d = class'#13#10'  public'#13#10'    procedure Work%0:d;'#13#10'  end;'#13#10#13#10 +
    'implementation'#13#10#13#10'procedure TFill%0:d.Work%0:d;'#13#10'begin'#13#10'end;'#13#10#13#10 +
    '{ a LOCAL call edge per filler: CallEdgesNeedRebuild declines a DB with no edges at all }'#13#10'procedure Drive%0:d;'#13#10'var'#13#10'  F: TFill%0:d;'#13#10'begin'#13#10 +
    '  F := TFill%0:d.Create;'#13#10'  F.Work%0:d;'#13#10'end;'#13#10#13#10'end.';

type
  /// <summary>The scratch layout and engine calls of one run: lib\, src\ and the DB files in the fixture folder.</summary>
  TScopedLab = class
  strict private
    FFx: TC4Fx;
    FLibText: string;
    FEditText: string;
    function PutSrc(const pName, pText: string): string;
  public
    /// <summary>Creates the lab on a scratch folder (not owned).</summary>
    /// <param name="pFx">The scratch folder.</param>
    constructor Create(pFx: TC4Fx);
    /// <summary>The runner's Lane-Index: indexes src into a DB, with or without the library, scoped or whole-DB.</summary>
    /// <param name="pDb">The DB file.</param>
    /// <param name="pWithLib">Pass --library-db.</param>
    /// <param name="pWhole">Set DRAGLINT_NO_SCOPED_RESOLVE=1 for the run.</param>
    /// <returns>stdout and stderr of the run.</returns>
    function LaneIndex(const pDb: string; pWithLib, pWhole: Boolean): string;
    /// <summary>The runner's Lane-Touch: rewrites uEdit with a trailing comment.</summary>
    /// <param name="pTag">The comment text.</param>
    procedure Touch(const pTag: string);
    /// <summary>Rewrites uEdit with the given text.</summary>
    /// <param name="pText">The unit text.</param>
    procedure PutEdit(const pText: string);
    /// <summary>Rewrites the library unit with a trailing comment and re-indexes it into the library DB.</summary>
    procedure ReindexLib;
    /// <summary>Indexes the library folder into the library DB.</summary>
    procedure IndexLib;
    /// <summary>Runs one of the dump queries and returns its first column joined by newlines, the scratch folder replaced by "&lt;S&gt;".</summary>
    /// <param name="pDb">The DB file.</param>
    /// <param name="pQueryFixture">Fixture file of the query.</param>
    /// <returns>The dump.</returns>
    function Dump(const pDb, pQueryFixture: string): string;
    /// <summary>Path of a DB file in the scratch folder.</summary>
    /// <param name="pName">File name.</param>
    /// <returns>The full path.</returns>
    function DbPath(const pName: string): string;
    /// <summary>The unit uEdit as the runner's $editText (no trailing newline).</summary>
    property EditText: string read FEditText;
  end;

constructor TScopedLab.Create(pFx: TC4Fx);
begin
  inherited Create;
  FFx:= pFx;
  FLibText:= TT4g.Fix('uLib.pas.txt').TrimRight;
  FEditText:= TT4g.Fix('uEdit.pas.txt').TrimRight;
  FFx.Put('lib\uLib.pas', FLibText);
  PutSrc('uCaller.pas', TT4g.Fix('uCaller.pas.txt').TrimRight);
  PutEdit(FEditText);
  PutSrc('uUser.pas', TT4g.Fix('uUser.pas.txt').TrimRight);
  for var N: Integer:= 1 to 5 do  // dl:ok magic-literal@815f -- REVIEWED 2026-12-06 DTEST4G: expected count, fixture line number or field index copied from the runner check
    PutSrc(Format('uFill%d.pas', [N]), Format(CFillUnit, [N]));
end;

function TScopedLab.PutSrc(const pName, pText: string): string;
begin
  FFx.Put('src\' + pName, pText);
  Result:= FFx.P('src\' + pName);
end;

function TScopedLab.DbPath(const pName: string): string;
begin
  Result:= FFx.P(pName);
end;

function TScopedLab.LaneIndex(const pDb: string; pWithLib, pWhole: Boolean): string;  // dl:ok boolean-flag-parameter@050a -- REVIEWED 2026-12-06 DTEST4G: mirrors the runner Lane-Index parameters (WithLib / Whole)
begin
  if pWhole then
    SetEnvironmentVariable(CEnvWhole, '1')
  else
    SetEnvironmentVariable(CEnvWhole, nil);
  try
    var A: TArray<string>:= ['index', FFx.P('src'), '--db', pDb];
    if pWithLib then
      A:= A + ['--library-db', DbPath('lib.sqlite')];
    Result:= TT3.Go(FFx, A).Both;
  finally
    SetEnvironmentVariable(CEnvWhole, nil);
  end;
end;

procedure TScopedLab.Touch(const pTag: string);
begin
  PutEdit(FEditText + '{ ' + pTag + ' }'#10);
end;

procedure TScopedLab.PutEdit(const pText: string);
begin
  PutSrc('uEdit.pas', pText);
end;

procedure TScopedLab.IndexLib;
begin
  TT3.Go(FFx, ['index', FFx.P('lib'), '--db', DbPath('lib.sqlite')]);
end;

procedure TScopedLab.ReindexLib;
begin
  FFx.Put('lib\uLib.pas', FLibText + '{ re-indexed }'#10);
  IndexLib;
end;

function TScopedLab.Dump(const pDb, pQueryFixture: string): string;
begin
  Result:= '';
  var Q: string:= TT4g.Fix(pQueryFixture).Replace(#13#10, ' ').Replace(#10, ' ').Trim;
  var Txt: string:= TT3.Go(FFx, ['sql', '--query', Q, '--db', pDb, '--json', '--limit', '1000000']).StdOut;
  var B: Integer:= Txt.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    var Rs: TJSONValue:= (if J = nil then nil else J.FindValue('rows'));
    if Rs is TJSONArray then
      for var R: TJSONValue in TJSONArray(Rs) do
        if R is TJSONArray then
          Result:= Result + (if Result = '' then '' else #10) + TJSONArray(R).Items[0].Value;
  finally
    J.Free;
  end;
  Result:= StringReplace(Result, FFx.Work, '<S>', [rfReplaceAll, rfIgnoreCase]);
end;

/// <summary>Whether any line of the text matches the pattern (PowerShell Where-Object over the split lines).</summary>
function AnyLine(const pText, pPattern: string): Boolean;
begin
  Result:= False;
  for var L: string in pText.Split([#10]) do
    if TT4g.Rx(L, pPattern) then
      Exit(True);
end;

/// <summary>The lines of the text that mention the calls pass (the runner's Select-String detail).</summary>
function CallsDetail(const pText: string): string;
begin
  Result:= '';
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if TT4g.Rx(L, 'calls +(starting|\.\.\. whole)') then
      Result:= Result + L + ' / ';
end;

procedure TDLT4gs1ScopedCallsWithLibraryGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4gs1scoped');
  var Lab: TScopedLab:= TScopedLab.Create(Fx);
  try
    Lab.IndexLib;
    var Base: string:= Lab.DbPath('base.sqlite');
    var O0: string:= Lab.LaneIndex(Base, True, False);
    FRec.Add('SETUP: the first run with the library binds it (library: + resolve ran)', TT4g.Rx(O0, 'library-db'), O0);

    var S1: string:= Lab.DbPath('s1.sqlite');
    var W1: string:= Lab.DbPath('w1.sqlite');
    TFile.Copy(Base, S1, True);
    TFile.Copy(Base, W1, True);
    Lab.Touch('s1');
    var OS1: string:= Lab.LaneIndex(S1, True, False);
    var OW1: string:= Lab.LaneIndex(W1, True, True);
    FRec.Add('S1: unchanged library + comment edit takes the SCOPED pass', TT4g.Rx(OS1, 'starting SCOPED pass'), CallsDetail(OS1));
    FRec.Add('S1 CONTROL: the A side really ran WHOLE', TT4g.Rx(OW1, 'WHOLE-DB pass'));
    var DS1: string:= Lab.Dump(S1, 'scopedDump.sql.txt');
    var DW1: string:= Lab.Dump(W1, 'scopedDump.sql.txt');
    FRec.Add('S1 POSITIVE CONTROL: the whole-DB dump holds the library binding of X.Ping', AnyLine(DW1, 'uCaller\.pas\|\d+\|\d+\|Ping\|[^|]*TLibThing'), DW1);
    FRec.Add('S1: scoped rows IDENTICAL to the whole-DB rows', DS1 = DW1, Format('scoped=%d whole=%d', [Length(DS1), Length(DW1)]));
    var XS1: string:= Lab.Dump(S1, 'scopedDerived.sql.txt');
    var XW1: string:= Lab.Dump(W1, 'scopedDerived.sql.txt');
    FRec.Add('S1 POSITIVE CONTROL: the whole-DB ref_types type uUser.Thing by the LIVE TEditThing id',
      AnyLine(XW1, '^RT\|<S>\\src\\uUser\.pas\|\d+\|\d+\|Thing\|uEdit\.TEditThing\|'), XW1);
    FRec.Add('S1 POSITIVE CONTROL: the whole-DB ref_receivers join uUser Bump to its receiver Thing',
      AnyLine(XW1, '^RR\|<S>\\src\\uUser\.pas\|\d+\|\d+\|Bump\|\d+\|\d+\|Thing$'));
    FRec.Add('S1: scoped ref_types / ref_element_types / ref_receivers IDENTICAL to the whole-DB rows', XS1 = XW1, Format('scoped=%d whole=%d', [Length(XS1), Length(XW1)]));

    var B5: string:= Lab.DbPath('b5.sqlite');
    Lab.LaneIndex(B5, False, False);
    var S5: string:= Lab.DbPath('s5.sqlite');
    var W5: string:= Lab.DbPath('w5.sqlite');
    TFile.Copy(B5, S5, True);
    TFile.Copy(B5, W5, True);
    Lab.Touch('s5');
    var OS5: string:= Lab.LaneIndex(S5, False, False);
    Lab.LaneIndex(W5, False, True);
    FRec.Add('S5 CONTROL: the no-library run took the SCOPED pass', TT4g.Rx(OS5, 'starting SCOPED pass'), CallsDetail(OS5));
    var XS5: string:= Lab.Dump(S5, 'scopedDerived.sql.txt');
    var XW5: string:= Lab.Dump(W5, 'scopedDerived.sql.txt');
    FRec.Add('S5: scoped ref_types / ref_element_types / ref_receivers IDENTICAL to the whole-DB rows', XS5 = XW5, Format('scoped=%d whole=%d', [Length(XS5), Length(XW5)]));

    var S2: string:= Lab.DbPath('s2.sqlite');
    TFile.Copy(S1, S2, True);
    Sleep(2000);  // dl:ok large-magic-number@8843, magic-literal@8843 -- REVIEWED 2026-12-06 DTEST4G: expected fixture line number or timeout copied from the runner; REVIEWED 2026-12-06 DTEST4G: expected count, fixture line number or field index copied from the runner check
    Lab.ReindexLib;
    Lab.Touch('s2');
    var OS2: string:= Lab.LaneIndex(S2, True, False);
    FRec.Add('S2: a re-indexed library sends the pass WHOLE, naming the library change',
      TT4g.Rx(OS2, 'WHOLE-DB pass') and TT4g.Rx(OS2, 'the library changed since'), CallsDetail(OS2));

    var S3: string:= Lab.DbPath('s3.sqlite');
    TFile.Copy(S2, S3, True);
    var E3: string:= Lab.EditText.Replace(#13#10, #10).Replace('procedure Touch;'#10#10'implementation',
      'procedure Touch;'#10#10'type'#10'  TNewThing = class'#10'  end;'#10#10'implementation');
    FRec.Add('S3 CONTROL: the edit really declares a new type', TT4g.Rx(E3, 'TNewThing'));
    Lab.PutEdit(E3);
    var OS3: string:= Lab.LaneIndex(S3, True, False);
    FRec.Add('S3: a run that adds a type name goes WHOLE on the type-name gate',
      TT4g.Rx(OS3, 'WHOLE-DB pass') and TT4g.Rx(OS3, 'changed the set of declared type names'), CallsDetail(OS3));

    var S4: string:= Lab.DbPath('s4.sqlite');
    TFile.Copy(S3, S4, True);
    Lab.Touch('s4a');
    var OS4a: string:= Lab.LaneIndex(S4, False, False);
    FRec.Add('S4 CONTROL: the no-library run took the SCOPED pass', TT4g.Rx(OS4a, 'starting SCOPED pass'), CallsDetail(OS4a));
    Lab.Touch('s4b');
    var OS4b: string:= Lab.LaneIndex(S4, True, False);
    FRec.Add('S4: after a scoped no-library pass, the next library run goes WHOLE (external_stores partial)',
      TT4g.Rx(OS4b, 'WHOLE-DB pass') and TT4g.Rx(OS4b, 'the library changed since'), CallsDetail(OS4b));
  finally
    Lab.Free;
    Fx.Free;
  end;
end;

procedure TDLT4gs1ScopedCallsWithLibraryGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4gs1ScopedCallsWithLibraryGuardTest.T1ScopedCallsWithLibraryGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ScopedCallsWithLibraryGuardCheck', ['SETUP: the first run with the library binds it (library: + resolve ran)',
    'S1: unchanged library + comment edit takes the SCOPED pass',
    'S1 CONTROL: the A side really ran WHOLE',
    'S1 POSITIVE CONTROL: the whole-DB dump holds the library binding of X.Ping',
    'S1: scoped rows IDENTICAL to the whole-DB rows',
    'S1 POSITIVE CONTROL: the whole-DB ref_types type uUser.Thing by the LIVE TEditThing id',
    'S1 POSITIVE CONTROL: the whole-DB ref_receivers join uUser Bump to its receiver Thing',
    'S1: scoped ref_types / ref_element_types / ref_receivers IDENTICAL to the whole-DB rows',
    'S5 CONTROL: the no-library run took the SCOPED pass',
    'S5: scoped ref_types / ref_element_types / ref_receivers IDENTICAL to the whole-DB rows',
    'S2: a re-indexed library sends the pass WHOLE, naming the library change',
    'S3 CONTROL: the edit really declares a new type',
    'S3: a run that adds a type name goes WHOLE on the type-name gate',
    'S4 CONTROL: the no-library run took the SCOPED pass',
    'S4: after a scoped no-library pass, the next library run goes WHOLE (external_stores partial)']);
  TDUnitX.RegisterTestFixture(TDLT4gs1ScopedCallsWithLibraryGuardTest);

end.
