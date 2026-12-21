unit DLT.T4e5.PpDirectives;

/// <summary>Twin of run_pp_directives.ps1: pp_directives extractor rows of U.pas and the consumer: lint-all of ifdef-undefined-symbol and platform-divergent-define gives identical findings from the table and from the scan (DRAGLINT_PP_TABLE=0), the trace names the source, a stale file falls back to the scan.</summary>
/// <remarks>14 runner checks -> 14 tests, 1:1 (one test per Check of the runner, ids in the runner's order). Part (c) of the runner (a DB indexed by a -BaseExe engine) runs only when -BaseExe is passed; without it the runner does not run it, so the twin has no test for it. Environment variables DRAGLINT_PP_TRACE / DRAGLINT_PP_TABLE are set around the spawned child and cleared after. Scratch is a TDLWorkDir folder; engine calls are spawned processes against the lane engine (DLTESTER_ENGINE_EXE), --db always on scratch. No compiler is started. Category t4e5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_pp_directives.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e5')]
  TDLT4e5PpDirectivesTest = class
  strict private
    FRec: TC4Rec;
    procedure Chk(const pKey: string; pOk: Boolean; const pDetail: string = '');
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1PpDirectivesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.DateUtils,
  System.JSON,
  System.Masks,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.TwinKit,
  DLT.T4e5.Common;

const
  KEYS: array[0..13] of string = (
  'A1',
  'A2',
  'A3',
  'IF1',
  'IF2',
  'IF3',
  'IF4',
  'IF5',
  'PD1',
  'PD2',
  'PD3',
  'PD4',
  'PD5',
  'ST');
  CHECKS: array[0..13] of string = (
  'table exists and U.pas has rows',
  'the 9 expected rows (directive, symbol, line, col, region, branch)',
  'a file with no directive has no rows',
  'ifdef-undefined-symbol : findings identical, table vs scan',
  'ifdef-undefined-symbol : U.pas read from the table',
  'ifdef-undefined-symbol : U2.pas (no rows) scanned',
  'ifdef-undefined-symbol : DRAGLINT_PP_TABLE=0 scans U.pas',
  'ifdef-undefined-symbol : the 4 expected findings at their line:col',
  'platform-divergent-define : findings identical, table vs scan',
  'platform-divergent-define : U.pas read from the table',
  'platform-divergent-define : U2.pas (no rows) scanned',
  'platform-divergent-define : DRAGLINT_PP_TABLE=0 scans U.pas',
  'platform-divergent-define : EUREKALOG at U.pas:6:1',
  'stale U.pas -> scan fallback, same findings');

type
  TLintRes = record
    Findings: TArray<string>;
    Text: string;
    Trace: string;
  end;

function LintAll(pFx: TC4Fx; const pDb, pProj, pRule: string; pTable0: Boolean): TLintRes;  // dl:ok boolean-flag-parameter@d0fc -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the flag selects the runner scenario variant, a two-case enum would add nothing
begin
  var TraceFile: string:= pFx.P('trace.txt');
  if System.IOUtils.TFile.Exists(TraceFile) then
    System.IOUtils.TFile.Delete(TraceFile);
  SetEnvironmentVariable('DRAGLINT_PP_TRACE', PChar(TraceFile));
  if pTable0 then
    SetEnvironmentVariable('DRAGLINT_PP_TABLE', '0');
  var Raw: string;
  try
    Raw:= TT3.Go(pFx, ['lint-all', '--db', pDb, '--project', pProj, '--rule', pRule, '--json']).StdOut;
  finally
    SetEnvironmentVariable('DRAGLINT_PP_TRACE', nil);
    SetEnvironmentVariable('DRAGLINT_PP_TABLE', nil);
  end;
  Result.Findings:= nil;
  Result.Trace:= (if System.IOUtils.TFile.Exists(TraceFile) then System.IOUtils.TFile.ReadAllText(TraceFile) else '');
  var J: TJSONValue:= TT5.Json(Raw, True);
  try
    if J is TJSONArray then
      for var E: TJSONValue in TJSONArray(J) do
        if SameText(C4Str(E, 'rule'), pRule) then
          Result.Findings:= Result.Findings + [Format('%s:%d:%d %s', [ExtractFileName(C4Str(E, 'file_path')), C4Int(E, 'start_line'), C4Int(E, 'start_col'), C4Str(E, 'message')])];
  finally
    J.Free;
  end;
  Result.Text:= '';
  for var F: string in Result.Findings do
    Result.Text:= Result.Text + (if Result.Text = '' then '' else #10) + F;
end;


/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e5PpDirectivesTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e5PpDirectivesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e5ppdir');
  try
    Fx.Put('app\P.dproj', TT5.L(['<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">',
      '    <PropertyGroup><MainSource>P.dpr</MainSource></PropertyGroup>',
      '    <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''"><Base>true</Base></PropertyGroup>',
      '    <PropertyGroup Condition="(''$(Platform)''==''Win32'' and ''$(Base)''==''true'') or ''$(Base_Win32)''!=''''"><Base_Win32>true</Base_Win32><CfgParent>Base</CfgParent><Base>true</Base></PropertyGroup>',
      '    <PropertyGroup Condition="(''$(Platform)''==''Win64'' and ''$(Base)''==''true'') or ''$(Base_Win64)''!=''''"><Base_Win64>true</Base_Win64><CfgParent>Base</CfgParent><Base>true</Base></PropertyGroup>',
      '    <PropertyGroup Condition="''$(Base_Win32)''!=''''"><DCC_Define>EUREKALOG;$(DCC_Define)</DCC_Define></PropertyGroup>',
      '    <ItemGroup><DCCReference Include="U.pas"/><DCCReference Include="U2.pas"/></ItemGroup>',
      '    <ProjectExtensions><BorlandProject><Platforms>',
      '        <Platform value="Win32">True</Platform>',
      '        <Platform value="Win64">True</Platform>',
      '    </Platforms></BorlandProject></ProjectExtensions>',
      '</Project>']));
    Fx.Put('app\P.dpr', TT5.L(['program P;', '', 'uses', '  U in ''U.pas'',', '  U2 in ''U2.pas'';', '', 'begin', 'end.']));
    Fx.Put('app\U.pas', TT5.L(['unit U;', '', 'interface', '', '{$I Defs.inc}', '{$IFDEF EUREKALOG}', '{$DEFINE LOCALDEF}', '{$ELSE}', '{$UNDEF GONE}', '{$ENDIF}', '',
      'implementation', '', '{$IFDEF EUREKALGO}', '{$ENDIF}', '{$IFNDEF LOCALDEF} {$ENDIF}', '{$IF defined(INCDEF) or defined(NOWHEREB)}', '{$ELSEIF defined(NOWHEREC)}', '{$IFEND}',
      'procedure X;', 'begin', '  {$IFDEF NOWHERED} {$ENDIF}', 'end;', '', 'end.']));
    Fx.Put('app\U2.pas', TT5.L(['unit U2;', '', 'interface', '', 'implementation', '', 'end.']));
    Fx.Put('app\Defs.inc', '{$DEFINE INCDEF}' + #10);
    { 2.1 STAMPHASH: a file indexed inside the second of its write time gets an unsettled stamp, and the
      table readers rightly scan such a file (its rows may not match the disk). Written a minute ago, the
      fixture looks like any file a user indexes, so the table path is what the run takes. }
    for var Src: string in TDirectory.GetFiles(Fx.P('app')) do
      System.IOUtils.TFile.SetLastWriteTime(Src, IncMinute(Now, -1));
    var Proj: string:= Fx.P('app\P.dproj');
    var Db: string:= Fx.P('p.sqlite');
    TT5.Both(Fx, ['index', '--project', Proj, '--db', Db]);
    var Rows: TTwinRows:= TT5.Sql(Fx, Db, 'SELECT d.ordinal, d.directive, d.symbol, d.line, d.col, d.region, d.branch FROM pp_directives d JOIN files f ON f.id = d.file_id WHERE f.path LIKE ''%U.pas'' ORDER BY d.ordinal');
    Chk('A1', Rows.Count > 0, 'rows=' + IntToStr(Rows.Count));
    var Got: string:= '';
    for var R: TArray<string> in Rows.Rows do
      Got:= Got + (if Got = '' then '' else ';') + string.Join('|', R);
    Chk('A2', Got = 'i||5|1|-1|-1'.Replace('i||', '0|i||') + ';1|ifdef|EUREKALOG|6|1|0|0;2|define|LOCALDEF|7|1|0|0;3|undef|GONE|9|1|0|1;4|ifdef|EUREKALGO|14|1|1|0;5|ifndef|LOCALDEF|16|1|2|0;6|if||17|1|3|0;7|elseif||18|1|3|1;8|ifdef|NOWHERED|22|3|4|0', Got);
    var U2: TTwinRows:= TT5.Sql(Fx, Db, 'SELECT COUNT(*) FROM pp_directives d JOIN files f ON f.id = d.file_id WHERE f.path LIKE ''%U2.pas''');
    Chk('A3', (U2.Count = 1) and (U2.Rows[0][0] = '0'));
    var Exp: TArray<string>:= ['U.pas:14:1 *EUREKALGO*EUREKALOG*', 'U.pas:17:1 *NOWHEREB*', 'U.pas:18:1 *NOWHEREC*', 'U.pas:22:3 *NOWHERED*'];
    var IfdefText: string:= '';
    for var Rule: string in ['ifdef-undefined-symbol', 'platform-divergent-define'] do
    begin
      var T: TLintRes:= LintAll(Fx, Db, Proj, Rule, False);
      var S: TLintRes:= LintAll(Fx, Db, Proj, Rule, True);
      var P: string:= (if Rule = 'ifdef-undefined-symbol' then 'IF' else 'PD');
      Chk(P + '1', (T.Text = S.Text) and (Length(T.Findings) > 0), 'n=' + IntToStr(Length(T.Findings)));
      Chk(P + '2', C4Rx(T.Trace, 'pp-directives: table \S*U\.pas rows=9'), T.Trace);
      Chk(P + '3', C4Rx(T.Trace, 'pp-directives: scan \S*U2\.pas rows=0'), T.Trace);
      Chk(P + '4', C4Rx(S.Trace, 'pp-directives: scan \S*U\.pas') and not C4Rx(S.Trace, 'pp-directives: table'), S.Trace);
      if Rule = 'ifdef-undefined-symbol' then
      begin
        var Ok: Boolean:= Length(T.Findings) = Length(Exp);
        for var K: Integer:= 0 to Length(Exp) - 1 do
          if Ok then
            Ok:= MatchesMask(T.Findings[K], Exp[K]);
        Chk('IF5', Ok, T.Text);
        IfdefText:= T.Text;
      end
      else
        Chk('PD5', (Length(T.Findings) = 1) and MatchesMask(T.Findings[0], 'U.pas:6:1 *EUREKALOG*'), T.Text);
    end;
    System.IOUtils.TFile.SetLastWriteTime(Fx.P('app\U.pas'), Now + 5 / 1440);  // dl:ok magic-literal@194c, large-magic-number@194c -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    var St: TLintRes:= LintAll(Fx, Db, Proj, 'ifdef-undefined-symbol', False);
    Chk('ST', C4Rx(St.Trace, 'pp-directives: scan \S*U\.pas') and (St.Text = IfdefText), St.Trace);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e5PpDirectivesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e5PpDirectivesTest.T1PpDirectivesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var C: string in CHECKS do
    Result:= Result + [C];
end;

initialization
  TC4Registry.Add('T1PpDirectivesCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e5PpDirectivesTest);

end.
