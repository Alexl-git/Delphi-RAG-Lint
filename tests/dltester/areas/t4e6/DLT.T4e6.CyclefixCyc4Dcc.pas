unit DLT.T4e6.CyclefixCyc4Dcc;

/// <summary>Twin of run_cyclefix_cyc4_dcc.ps1 (lane cyc4): four defects of `cycles --fix` -- D1 mutual leaves share one
/// leaf with forward declarations, D2 finalization is not initialization, D3 Unit.GVar follows its move, C5 a routine
/// passed as a whole argument -- each proved by the real compile gate (--apply), an independent msbuild and stdout compared
/// byte for byte with the untouched build.</summary>
/// <remarks>FIXDCC: every msbuild goes through TT4e6.GatedBat (the runner's own bat lines: cd + msbuild /v:minimal) and every
/// `cycles --fix --apply` (the engine compiles) through TT4eDcc.GatedRun on TDLPaths.EngineExe; plan / dry-run / index verbs run
/// in process (TT4e6Fx.Run, stdout only as the runner's 2&gt;$null) on a scratch DB per copy. Fixtures are copied (.pas/.dpr/.dproj
/// only, as New-Proj) into a TT4e6Fx scratch folder. The runner's conditional check 'pc1 the merged leaf exists' (written only
/// when no leaf exists) is NOT a test here (the runner prints it only on failure): when no leaf was written the twin fails the
/// 'pc1 without' test naming the missing leaf. 50 checks -> 50 tests. SKIP (no rsvars.bat) passes
/// every id with the runner's SKIP text; an exception (a patch anchor missing, the gate timing out) fails the rest as
/// "not reached", the runner's uncaught throw. Category t4e6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_cyc4_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6CyclefixCyc4DccTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner once (gated builds) and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6CyclefixCyc4DccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e6.Common;

const
  FIX_TIMEOUT = '1800';
  NO_EXE = '<no exe>';
  NO_CYCLE = 'No circular unit dependencies found\.';
  ERROR_RX = '(?m)^.*\b(error|fatal) [EF]\d{4}\b.*$';
  CRLF = #13#10;

type
  ECycTwin = class(Exception);

  TCycProj = record
    Root: string;
    Dproj: string;
    Db: string;
    Name: string;
  end;

  TCycFix = record
    Code: Integer;
    Out: string;
    Kinds: TArray<string>;
    Reasons: string;
    function Has(const pKind: string): Boolean;
    function Detail: string;
  end;

  TCycBuild = record
    Ok: Boolean;
    Errors: string;
  end;

  TCycLab = class  // dl:ok high-response@a4a2 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: static helper/fixture classes call many engine entry points by design
  strict private
    FFx: TT4e6Fx;
    FRec: TC4Rec;
    FIds: TArray<string>;
    FN: Integer;
  public
    constructor Create(pFx: TT4e6Fx; pRec: TC4Rec; const pIds: TArray<string>);
    function OutOnly(const pArgs: array of string): string;
    procedure Check(const pKey: string; pOk: Boolean; const pDetail: string = '');
    function NewProj(const pFix, pName: string; const pPatch: TProc<string> = nil): TCycProj;
    function RunFix(const pP: TCycProj; const pExtra: array of string): TCycFix;
    function Refused(const pP: TCycProj): TCycFix;
    function Plan(const pP: TCycProj): string;
    function Cycles(const pP: TCycProj): string;
    function Build(const pP: TCycProj): TCycBuild;
    function Prog(const pP: TCycProj): string;
    function ProveApply(const pTag, pFix, pName: string; const pPatch: TProc<string> = nil): TCycProj;
    procedure RefusedEdit(const pKey, pFix, pName, pUnit, pFrom, pTo, pRx: string);
  end;

function Crlf2(const pText: string): string;
begin
  Result:= pText.Replace(CRLF, #10).Replace(#10, CRLF);
end;

function ReadAscii(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath, TEncoding.ASCII);
end;

/// Edit-Text: replaces every occurrence of an anchor (LF written as CRLF); a missing anchor throws, as the runner.
procedure EditText(const pPath, pFrom, pTo: string);
begin
  var T: string:= ReadAscii(pPath);
  var F: string:= Crlf2(pFrom);
  if not T.Contains(F) then
    raise ECycTwin.Create('patch anchor not found in ' + pPath + ': ' + pFrom);
  TFile.WriteAllText(pPath, T.Replace(F, Crlf2(pTo)), TEncoding.ASCII);
end;

function IsSrc(const pPath: string): Boolean;
begin
  Result:= MatchText(TPath.GetExtension(pPath), ['.pas', '.dpr', '.dproj']);
end;

/// Get-SrcHash: name=SHA256 of every .pas/.dpr/.dproj of a folder, sorted by name.
function SrcHash(const pDir: string): string;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(pDir);
  TArray.Sort<string>(Files);
  var Parts: TArray<string>:= [];
  for var F: string in Files do
    if IsSrc(F) then
      Parts:= Parts + [TPath.GetFileName(F) + '=' + THashSHA2.GetHashStringFromFile(F)];
  Result:= string.Join(';', Parts);
end;

function ApplyIds(const pTag: string): TArray<string>;
begin
  Result:= [pTag + ' untouched copy builds', pTag + ' --apply: exit 0, no refusal',
    pTag + ' the applied copy builds (independent msbuild)', pTag + ' stdout is byte-identical to the untouched build'];
end;

{ TCycFix }

function TCycFix.Has(const pKind: string): Boolean;
begin
  Result:= MatchText(pKind, Kinds);
end;

function TCycFix.Detail: string;
begin
  Result:= 'exit=' + Code.ToString + ' kinds=' + string.Join(',', Kinds);
end;

{ TCycLab }

constructor TCycLab.Create(pFx: TT4e6Fx; pRec: TC4Rec; const pIds: TArray<string>);
begin
  inherited Create;
  FFx:= pFx;
  FRec:= pRec;
  FIds:= pIds;
end;

procedure TCycLab.Check(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  var I: Integer:= FRec.Count;
  if (I > High(FIds)) or not FIds[I].StartsWith(pKey) then
    raise ECycTwin.Create('twin defect: check ' + pKey + ' recorded out of order (next id #' + I.ToString + ')');
  FRec.Add(FIds[I], pOk, pDetail);
end;

function TCycLab.OutOnly(const pArgs: array of string): string;
begin
  FFx.OutOnly:= True;
  try
    Result:= FFx.Run(pArgs).Out;
  finally
    FFx.OutOnly:= False;
  end;
end;

function TCycLab.NewProj(const pFix, pName: string; const pPatch: TProc<string>): TCycProj;
begin
  Inc(FN);
  Result.Root:= FFx.P('p' + FN.ToString);
  TDirectory.CreateDirectory(Result.Root);
  var From: string:= TDLPaths.Repo('tests\fixtures\cyclefix\' + pFix);
  if not TDirectory.Exists(From) then
    From:= TDLPaths.Repo(pFix);
  for var F: string in TDirectory.GetFiles(From) do
    if IsSrc(F) then
      TFile.Copy(F, TPath.Combine(Result.Root, TPath.GetFileName(F)), True);
  if Assigned(pPatch) then
    pPatch(Result.Root);
  Result.Name:= pName;
  Result.Dproj:= TPath.Combine(Result.Root, pName + '.dproj');
  Result.Db:= Result.Root + '.sqlite';
  FFx.Run(['index', '--project', Result.Dproj, '--db', Result.Db, '--library-db', 'none']);
end;

function TCycLab.RunFix(const pP: TCycProj; const pExtra: array of string): TCycFix;
begin
  var A: TArray<string>:= ['cycles', '--fix', '--build-timeout', FIX_TIMEOUT, '--project', pP.Dproj, '--db', pP.Db,
    '--library-db', 'none', '--format', 'json'];
  var Compiles: Boolean:= False;
  for var X: string in pExtra do
  begin
    A:= A + [X];
    if X = '--apply' then
      Compiles:= True;
  end;
  if Compiles then
  begin
    var R: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, A, FFx.Work);
    Result.Code:= R.ExitCode;
    Result.Out:= R.StdOut;
  end
  else
  begin
    FFx.OutOnly:= True;
    try
      var R: TC4Res:= FFx.Run(A);
      Result.Code:= R.Code;
      Result.Out:= R.Out;
    finally
      FFx.OutOnly:= False;
    end;
  end;
  Result.Kinds:= [];
  var Why: TArray<string>:= [];
  var J: TJSONValue:= TJSONValue.ParseJSONValue(Result.Out.Trim);
  try
    if J <> nil then
    begin
      for var C: TJSONObject in C4Objs(J, 'cycles') do
        for var X: TJSONObject in C4Objs(C, 'refusals') do
        begin
          Result.Kinds:= Result.Kinds + [C4Str(X, 'kind')];
          Why:= Why + [C4Str(X, 'kind') + ': ' + C4Str(X, 'reason')];
        end;
      for var X: TJSONObject in C4Objs(J, 'refusals') do
        Result.Kinds:= Result.Kinds + [C4Str(X, 'kind')];
    end;
  finally
    J.Free;
  end;
  Result.Reasons:= string.Join(' || ', Why);
end;

function TCycLab.Refused(const pP: TCycProj): TCycFix;
begin
  Result:= RunFix(pP, ['--no-compile', '--shadow-out', pP.Root + '-shadow']);
end;

function TCycLab.Plan(const pP: TCycProj): string;
begin
  Result:= OutOnly(['cycles', '--plan', '--project', pP.Dproj, '--db', pP.Db, '--library-db', 'none']);
end;

function TCycLab.Cycles(const pP: TCycProj): string;
begin
  FFx.Run(['index', '--project', pP.Dproj, '--db', pP.Db, '--library-db', 'none']);
  Result:= OutOnly(['cycles', '--db', pP.Db, '--library-db', 'none']);
end;

function TCycLab.Build(const pP: TCycProj): TCycBuild;
begin
  var R: TDLProcResult:= TT4e6.GatedBat(FFx.Work, ['cd /d "' + pP.Root + '"',
    'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal "' + pP.Dproj + '" 2>&1']);
  var Text: string:= R.Both;
  var Errs: TArray<string>:= [];
  for var M: TMatch in TRegEx.Matches(Text, ERROR_RX) do
    if not MatchStr(M.Value.Trim, Errs) then
      Errs:= Errs + [M.Value.Trim];
  Result.Ok:= C4Rx(Text, 'BUILD_EXITCODE=0') and (Length(Errs) = 0);
  Result.Errors:= string.Join(' | ', Errs);
end;

function TCycLab.Prog(const pP: TCycProj): string;  // dl:ok method-could-be-static@53e0 -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin keeps the runner script order and shape so twin and runner read side by side
begin
  var Exe: string:= TPath.Combine(pP.Root, 'Win64\Debug\' + pP.Name + '.exe');
  if not TFile.Exists(Exe) then
    Exit(NO_EXE);
  Result:= TDLProcess.Run(Exe, [], TPath.GetDirectoryName(Exe)).StdOut;
end;

function TCycLab.ProveApply(const pTag, pFix, pName: string; const pPatch: TProc<string>): TCycProj;
begin
  var Base: TCycProj:= NewProj(pFix, pName, pPatch);
  var B0: TCycBuild:= Build(Base);
  Check(pTag, B0.Ok, B0.Errors);
  var Out0: string:= Prog(Base);
  Result:= NewProj(pFix, pName, pPatch);
  var A: TCycFix:= RunFix(Result, ['--apply']);
  Check(pTag, (A.Code = 0) and (Length(A.Kinds) = 0), A.Detail + ' ' + A.Reasons + ' ' + A.Out);
  var B1: TCycBuild:= Build(Result);
  Check(pTag, B1.Ok, B1.Errors);
  var Out1: string:= Prog(Result);
  Check(pTag, (Out0 <> NO_EXE) and (Out1 = Out0), 'before=[' + Out0 + '] after=[' + Out1 + ']');
end;

{ the runner }

const
  T_D21 = 'd2.1';
  T_D23 = 'd2.3 (empty finalization in the declaring unit)';
  T_D24 = 'd2.4 (a direct call in the finalization section)';
  T_D31 = 'd3.1';
  T_D36 = 'd3.6';
  T_C51 = 'c5.1';

function Ids: TArray<string>;
begin
  Result:= ['d1.1 both old interface entries are removed, none kept', 'd1.2 one new unit, holding a forward declaration',
    'd1.3 --apply: exit 0, no refusal (F2047 baseline accepted, the build after the edit proves it)',
    'd1.4 no cycle after a re-index', 'd1.5 builds (independent msbuild): the F2047 is gone',
    'pc1 without the forward declaration it does NOT build (the build check has teeth)', 'd1.6 --apply: exit 0, no refusal',
    'd1.7 no cycle after a re-index', 'd1.8 builds', 'd1.9 the program runs as written',
    'd1.10 a const in the mutual set refuses coupling-remains (exit 1)', 'd1.11 --apply refused too, no source written',
    'd1.12 a plan whose prediction keeps the interface coupling refuses coupling-remains'];
  Result:= Result + ApplyIds(T_D21) + ['d2.2 the routine goes through its pointer'] + ApplyIds(T_D23) + ApplyIds(T_D24) +
    ['d2.5 the declaring unit''s finalization has code: finalization-order',
    'd2.6 the declaring unit has a managed global: finalization-order',
    'd2.7 named in the real initialization section: still init-order'];
  Result:= Result + ApplyIds(T_D31) + ['d3.2 the code is rewritten to the leaf',
    'd3.3 the string, the line comment and the block comment are untouched', 'd3.4 no cycle after a re-index',
    'd3.5 a qualified ROUTINE does not move: still qualified-ref, naming it'] + ApplyIds(T_D36) +
    ['d3.7 both units name the leaf'];
  Result:= Result + ApplyIds(T_C51) + ['c5.2 the pointer is passed, to the procedural type and to the method reference',
    'c5.3 `@F` as an argument: still refused', 'c5.4 the argument on a line of its own: still refused',
    'c5.5 a parameterless function as an argument (its result): still refused'];
end;

/// The runner's d1.12 here-strings: pX = A or B (this unit), pY = the other one; no trailing line break, as a here-string.
function LcUnit(const pX, pY, pTopVal: string): string;
begin
  var Lx: string:= pX.ToLower;
  Result:= string.Join(CRLF, ['unit Lc' + pX + ';', '', 'interface', '', 'uses', '  Lc' + pY + ';', '', 'type',
    '  /// <summary>Named by Lc' + pY + '.</summary>', '  TLcKind' + pX + ' = (lk' + Lx + 'One, lk' + Lx + 'Two);', '',
    'const', '  /// <summary>Read by Lc' + pY + ', qualified.</summary>', '  CLcTop' + pX + ' = ' + pTopVal + ';',
    '  /// <summary>Stays here and keeps the uses entry.</summary>',
    '  CLcFrom' + pY + ' = Lc' + pY + '.CLcTop' + pY + ' + 1;', '', 'var',
    '  /// <summary>The need on Lc' + pY + '.</summary>', '  GLc' + pX + ': TLcKind' + pY + ';', '', 'implementation', '',
    'end.']);
end;

/// One patched copy (one Edit-Text), the dry run (Refused), and the runner's check: exit 1 and the reasons match pRx.
procedure TCycLab.RefusedEdit(const pKey, pFix, pName, pUnit, pFrom, pTo, pRx: string);
begin
  var R: TCycFix:= Refused(NewProj(pFix, pName,
    procedure(pD: string)
    begin
      EditText(TPath.Combine(pD, pUnit), pFrom, pTo);
    end));
  Check(pKey, (R.Code = 1) and C4Rx(R.Reasons, pRx), R.Detail + ' ' + R.Reasons);
end;

const
  PLAIN_CALL = 'RaApply(''plain'', RaBSay);';
  NOT_CALLED = 'routine-not-called';

procedure Steps(pLab: TCycLab);
begin
  // ---------------------------------------------------------------- D1
  var Ill: TCycProj:= pLab.NewProj('docs\examples\cycle-lab\illegal', 'IllegalLab');
  var Plan: string:= pLab.Plan(Ill);
  pLab.Check('d1.1 ', C4Rx(Plan, '(?m)^- `IllOrders\.pas` / `IllCustomers`:.*\*\*remove\*\*') and
    C4Rx(Plan, '(?m)^- `IllCustomers\.pas` / `IllOrders`:.*\*\*remove\*\*') and not C4Rx(Plan, '\*\*keep\*\*'), Plan);
  pLab.Check('d1.2 ', (C4Cnt(Plan, '(?m)^unit \S+\.Untangle;') = 1) and C4Rx(Plan, '(?m)^  TIll\w+ = class;'), Plan);
  var A: TCycFix:= pLab.RunFix(Ill, ['--apply']);
  pLab.Check('d1.3 ', (A.Code = 0) and (Length(A.Kinds) = 0), A.Detail + ' ' + A.Out);
  var Left: string:= pLab.Cycles(Ill);
  pLab.Check('d1.4 ', C4Rx(Left, NO_CYCLE), Left);
  var B: TCycBuild:= pLab.Build(Ill);
  pLab.Check('d1.5 ', B.Ok, B.Errors);
  var Leaves: TArray<string>:= TDirectory.GetFiles(Ill.Root, '*.Untangle.pas');
  var Leaf: string;
  if Length(Leaves) = 0 then
  begin
    Leaf:= TPath.Combine(Ill.Root, 'none.Untangle.pas');
    TFile.WriteAllText(Leaf, '', TEncoding.ASCII);
  end
  else
    Leaf:= Leaves[0];
  TFile.WriteAllText(Leaf, TRegEx.Replace(ReadAscii(Leaf), '(?m)^  TIll\w+ = class;\r\n', ''), TEncoding.ASCII);
  var Pc: TCycBuild:= pLab.Build(Ill);
  pLab.Check('pc1 without', (Length(Leaves) > 0) and not Pc.Ok, if Length(Leaves) = 0 then 'pc1 the merged leaf exists: no *.Untangle.pas was written' else 'it built');

  var Lm: TCycProj:= pLab.NewProj('leafmerge', 'LeafMerge');
  A:= pLab.RunFix(Lm, ['--apply']);
  pLab.Check('d1.6 ', (A.Code = 0) and (Length(A.Kinds) = 0), A.Detail + ' ' + A.Out);
  Left:= pLab.Cycles(Lm);
  pLab.Check('d1.7 ', C4Rx(Left, NO_CYCLE), Left);
  B:= pLab.Build(Lm);
  pLab.Check('d1.8 ', B.Ok, B.Errors);
  var O: string:= pLab.Prog(Lm);
  pLab.Check('d1.9 ', O.Trim = 'child3', '[' + O + ']');

  var Lc: TCycProj:= pLab.NewProj('leafmergeconst', 'LeafMergeConst');
  var H0: string:= SrcHash(Lc.Root);
  var R: TCycFix:= pLab.Refused(Lc);
  pLab.Check('d1.10 ', (R.Code = 1) and R.Has('coupling-remains'), R.Detail);
  R:= pLab.RunFix(Lc, ['--apply']);
  pLab.Check('d1.11 ', (R.Code = 1) and (SrcHash(Lc.Root) = H0), 'exit=' + R.Code.ToString);
  // the prediction guard: each unit keeps the other's entry for a qualified const that does not move
  var Lq: TCycProj:= pLab.NewProj('leafmergeconst', 'LeafMergeConst',
    procedure(pD: string)
    begin
      TFile.WriteAllText(TPath.Combine(pD, 'LcA.pas'), LcUnit('A', 'B', '1'), TEncoding.ASCII);
      TFile.WriteAllText(TPath.Combine(pD, 'LcB.pas'), LcUnit('B', 'A', '2'), TEncoding.ASCII);
    end);
  R:= pLab.Refused(Lq);
  pLab.Check('d1.12 ', (R.Code = 1) and R.Has('coupling-remains'), R.Detail + ' ' + R.Reasons);

  // ---------------------------------------------------------------- D2
  var P: TCycProj:= pLab.ProveApply(T_D21, 'finalsect', 'FinalSect');
  pLab.Check('d2.2 ', C4Rx(ReadAscii(TPath.Combine(P.Root, 'FsA.pas')), '(?m)^\s*FsBStopPtr;'), '');
  pLab.ProveApply(T_D23, 'finalsect', 'FinalSect',
    procedure(pD: string)
    begin
      EditText(TPath.Combine(pD, 'FsB.pas'), #10'end.'#10, #10'initialization'#10#10'finalization'#10#10'end.'#10);
    end);
  pLab.ProveApply(T_D24, 'finalsect', 'FinalSect',
    procedure(pD: string)
    begin
      EditText(TPath.Combine(pD, 'FsA.pas'), 'finalization'#10'  FsAShutdown;', 'finalization'#10'  FsBStop;');
    end);
  pLab.RefusedEdit('d2.5 ', 'finalsect', 'FinalSect', 'FsB.pas', #10'end.'#10,
    #10'initialization'#10#10'finalization'#10'  GFsStops:= -100;'#10#10'end.'#10, 'finalization-order: .*already run');
  pLab.RefusedEdit('d2.6 ', 'finalsect', 'FinalSect', 'FsB.pas', '  GFsStops: Integer;',
    '  GFsStops: Integer;'#10'  GFsName: string;', 'finalization-order: .*GFsName');
  pLab.RefusedEdit('d2.7 ', 'finalsect', 'FinalSect', 'FsA.pas', '  Writeln(''init a'');',
    '  Writeln(''init a'');'#10'  FsAShutdown;', 'init-order');

  // ---------------------------------------------------------------- D3
  P:= pLab.ProveApply(T_D31, 'qualglobal', 'QualGlobal');
  var Qa: string:= ReadAscii(TPath.Combine(P.Root, 'QgA.pas'));
  pLab.Check('d3.2 ', C4Rx(Qa, 'QgB\.Untangle\.GQgHook:= 7;') and
    C4Rx(Qa, 'Writeln\(''QgB\.GQgHook='', QgB\.Untangle\.GQgHook\);'), Qa);
  pLab.Check('d3.3 ', Qa.Contains('''QgB.GQgHook=''') and Qa.Contains('// QgB.GQgHook in a comment stays') and
    Qa.Contains('{ Every fact shown here comes from QgB. That separation'), Qa);
  Left:= pLab.Cycles(P);
  pLab.Check('d3.4 ', C4Rx(Left, NO_CYCLE), Left);
  R:= pLab.Refused(pLab.NewProj('qualglobal', 'QualGlobal',
    procedure(pD: string)
    begin
      EditText(TPath.Combine(pD, 'QgB.pas'), 'procedure QgBRun;'#10#10'implementation',
        'procedure QgBRun;'#10#10'/// <summary>Does nothing.</summary>'#10'procedure QgBOther;'#10#10'implementation');
      EditText(TPath.Combine(pD, 'QgB.pas'), #10'end.'#10, #10'procedure QgBOther;'#10'begin'#10'end;'#10#10'end.'#10);
      EditText(TPath.Combine(pD, 'QgA.pas'), '  QgB.GQgHook:= 7;', '  QgB.GQgHook:= 7;'#10'  QgB.QgBOther;');
    end));
  pLab.Check('d3.5 ', (R.Code = 1) and C4Rx(R.Reasons, 'qualified-ref: .*QgBOther'), R.Detail + ' ' + R.Reasons);

  P:= pLab.ProveApply(T_D36, 'qualparta', 'QualPartA');
  pLab.Check('d3.7 ', ReadAscii(TPath.Combine(P.Root, 'QpA.pas')).Contains('QpB.Untangle.CQpTop') and
    ReadAscii(TPath.Combine(P.Root, 'QpC.pas')).Contains('QpB.Untangle.CQpTop'), '');

  // ---------------------------------------------------------------- C5
  P:= pLab.ProveApply(T_C51, 'routinearg', 'RoutineArg');
  var Ra: string:= ReadAscii(TPath.Combine(P.Root, 'RaA.pas'));
  pLab.Check('c5.2 ', Ra.Contains('RaApply(''plain'', RaBSayPtr);') and Ra.Contains('RaApplyRef(''ref'', RaBSayPtr);'), Ra);
  pLab.RefusedEdit('c5.3 ', 'routinearg', 'RoutineArg', 'RaA.pas', PLAIN_CALL, 'RaApply(''plain'', @RaBSay);', NOT_CALLED);
  pLab.RefusedEdit('c5.4 ', 'routinearg', 'RoutineArg', 'RaA.pas', PLAIN_CALL, 'RaApply(''plain'','#10'    RaBSay);',
    NOT_CALLED);
  pLab.RefusedEdit('c5.5 ', 'routinearg', 'RoutineArg', 'RaA.pas', 'procedure RaAShow;'#10'begin',
    'procedure RaTake(const pN: Integer);'#10'begin'#10'  Writeln(pN);'#10'end;'#10#10'procedure RaAShow;'#10'begin'#10 +
    '  RaTake(RaBFive);', NOT_CALLED);
end;

{ TDLT4e6CyclefixCyc4DccTest }

procedure TDLT4e6CyclefixCyc4DccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')';
    Exit;
  end;
  var All: TArray<string>:= Ids;
  if TDLPaths.EngineExe = '' then
  begin
    TT4e6.NotReached(FRec, All, 0, 'FATAL: exe not found');
    Exit;
  end;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t4e6cyc4');
  try
    var Lab: TCycLab:= TCycLab.Create(Fx, FRec, All);
    try
      try
        Steps(Lab);
      except
        on E: Exception do
          TT4e6.NotReached(FRec, All, FRec.Count, 'the script stopped: ' + E.ClassName + ': ' + E.Message);
      end;
    finally
      Lab.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e6CyclefixCyc4DccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e6CyclefixCyc4DccTest.TT4e6CyclefixCyc4DccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e6CyclefixCyc4DccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e6CyclefixCyc4DccTest);

end.
