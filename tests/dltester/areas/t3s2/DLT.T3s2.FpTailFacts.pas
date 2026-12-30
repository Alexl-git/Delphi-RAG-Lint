unit DLT.T3s2.FpTailFacts;

/// <summary>Twin of run_v163_fp_tail_facts.ps1 (1.63 FP-TAIL163, the fact-based part, X6-1 refs.access_mode): global-formatsettings-modified also reports `Inc(FormatSettings.X)` (readwrite) and `TakeVar(FormatSettings.X)` (var argument) when the index carries access_mode, stays silent on reads, on `@FormatSettings.X` and on a LOCAL named FormatSettings; find-callers tags a member-access site [readwrite] / [var]; a pre-1.63 DB (built by an older engine) keeps the new arm silent.</summary>
/// <remarks>Same checks as the runner (G SANITY, G1-G5, G5 CONTROL, C1-C3 = 10, plus P0 = 11 tests). P0 needs an engine OLDER than 1.63 and, since 2.0 (UPGRADE20), expects lint-all to refuse that DB with the older-index sentence; it comes from DRAGLINT_OLD_EXE, or from an older release folder beside that one; without one the runner prints [SKIP] and so does the twin (Assert.Pass('SKIP...'), listed SKIP-ONLY in TWINNED.txt). The engine is the HERMETIC engine copy (the runner's Get-HermeticEngine), SPAWNED, with --library-db none as the runner; the 57-line unit fsw.pas is the runner's array of lines. Category t3s2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_fp_tail_facts.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s2')]
  TDLT3s2FpTailFactsTest = class
  strict private
    FRec: TC4Rec;
    FSkipP0: Boolean;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FpTailFactsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T3s2.Common;

const
  Rule = 'global-formatsettings-modified';
  FIRST_WITH_FACTS = '1.63.0';
  P0Id = 'P0: pre-1.63 DB (built by -OldExe): lint-all stops with the older-index sentence, exit 2 (2.0 UPGRADE20)';
  /// <summary>The runner's $pas array, line by line (lines 1-57).</summary>
  FswLines: array[0..56] of string = (
    'unit fsw;', '', 'interface', '', 'uses', '  System.SysUtils;', '',
    'procedure TakeVar(var C: Char);', 'function ReadSep: Boolean;', 'procedure IncSep;',
    'procedure WriteSep;', 'procedure PassSep;', 'function AddrSep: PChar;', 'procedure LocalSep;', '',
    'implementation', '',
    'procedure TakeVar(var C: Char);', 'begin', '  C:= ''.'';', 'end;', '',
    'function ReadSep: Boolean;', 'begin', '  Result:= FormatSettings.DecimalSeparator = '','';',
    '  if FormatSettings.ThousandSeparator <> ''.'' then Result:= False;', 'end;', '',
    'procedure IncSep;', 'begin', '  Inc(FormatSettings.DecimalSeparator);', 'end;', '',
    'procedure WriteSep;', 'begin', '  FormatSettings.DecimalSeparator:= ''.'';', 'end;', '',
    'procedure PassSep;', 'begin', '  TakeVar(FormatSettings.DecimalSeparator);', 'end;', '',
    'function AddrSep: PChar;', 'begin', '  Result:= @FormatSettings.DecimalSeparator;', 'end;', '',
    'procedure LocalSep;', 'var', '  FormatSettings: TFormatSettings;', 'begin',
    '  FormatSettings:= TFormatSettings.Create;', '  TakeVar(FormatSettings.DecimalSeparator);', 'end;', '', 'end.');

/// <summary>The unit text (LF line ends; TC4Fx.Put writes CRLF).</summary>
function FswText: string;
begin
  Result:= string.Join(#10, FswLines) + #10;
end;

/// <summary>The three numbers of the first version in pText; [0, 0, 0] when it holds none.</summary>
function VersionIn(const pText: string): TArray<Integer>;
begin
  var M: TMatch:= TRegEx.Match(pText, '(\d+)\.(\d+)\.(\d+)');
  if not M.Success then Exit(TArray<Integer>.Create(0, 0, 0));
  Result:= TArray<Integer>.Create(StrToInt(M.Groups[1].Value), StrToInt(M.Groups[2].Value), StrToInt(M.Groups[3].Value));
end;

/// <summary>True when version pA is below version pB.</summary>
function Below(const pA, pB: TArray<Integer>): Boolean;
begin
  for var I: Integer:= 0 to High(pA) do  // dl:ok index-possibly-out-of-range@c993 -- REVIEWED 2026-12-24 SELFLZ26: both are versions of three numbers, made by VersionIn
    if pA[I] <> pB[I] then Exit(pA[I] < pB[I]);
  Result:= False;
end;

/// <summary>An engine older than 1.63 for the P0 check: DRAGLINT_OLD_EXE when it is one, else the newest release below 1.63 beside it or in TDLPaths.FrozenReleases
/// (rel-<ver>\drag-lint-v<ver>-win64\drag-lint.exe); '' when there is none.</summary>
function OldExe: string;
begin
  Result:= GetEnvironmentVariable('DRAGLINT_OLD_EXE');
  if (Result = '') or not TFile.Exists(Result) then Exit('');
  var Limit: TArray<Integer>:= VersionIn(FIRST_WITH_FACTS);
  var Own: TArray<Integer>:= VersionIn(TDLProcess.Run(Result, ['--version'], '').StdOut);  // dl:ok argument-equals-default@663b -- REVIEWED 2026-12-24 SELFLZ26: an empty work folder is meant: only the version line is read
  if Below(VersionIn(''), Own) and Below(Own, Limit) then Exit;
  var Beside: string:= ExtractFileDir(ExtractFileDir(ExtractFileDir(TPath.GetFullPath(Result))));
  Result:= '';
  var Best: TArray<Integer>:= VersionIn('');
  var Dirs: TArray<string>:= TDirectory.GetDirectories(Beside, 'rel-*');
  if TDirectory.Exists(TDLPaths.FrozenReleases) then Dirs:= Dirs + TDirectory.GetDirectories(TDLPaths.FrozenReleases, 'rel-*');
  for var D: string in Dirs do
  begin
    var Name: string:= ExtractFileName(D).Substring(Length('rel-'));
    var V: TArray<Integer>:= VersionIn(Name);
    var Exe: string:= TPath.Combine(D, 'drag-lint-v' + Name + '-win64\drag-lint.exe');
    if Below(V, Limit) and Below(Best, V) and TFile.Exists(Exe) then
    begin
      Result:= Exe;
      Best:= V;
    end;
  end;
end;

procedure TDLT3s2FpTailFactsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s2fptailfacts');
  try
    Fx.Put('src\fsw.pas', FswText);  // dl:ok duplicate-code@2ead -- REVIEWED 2026-12-05 DTEST3: each twin unit is one self-contained fixture transcribed check for check from its runner, and a lane edits only its own area folder (tests\dltester\README.md, Slicing); the repeated lines are the runners own scratch / index / lint sequence
    Fx.Cwd:= Fx.P('src');
    var Db: string:= Fx.P('fsw.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db, '--library-db', 'none'], True);
    var Rows: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--library-db', 'none'], True);
    FRec.Add('G SANITY: lint-all JSON parsed and the .scm arm still fires on FormatSettings.X :=', TT3s2.CountAt(Rows, Rule, 36) >= 1, 'findings=' + IntToStr(Length(Rows)));  // dl:ok large-magic-number@727c, magic-literal@727c -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('G1: Inc(FormatSettings.DecimalSeparator) reported (access_mode readwrite)', TT3s2.CountAt(Rows, Rule, 31) = 1);  // dl:ok large-magic-number@c831, magic-literal@c831 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('G2: TakeVar(FormatSettings.DecimalSeparator) reported (access_mode var)', TT3s2.CountAt(Rows, Rule, 41) = 1);  // dl:ok large-magic-number@f71a, magic-literal@f71a -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('G3 NEG: reads (lines 25 / 26) stay silent', TT3s2.CountAt(Rows, Rule, 25) + TT3s2.CountAt(Rows, Rule, 26) = 0);  // dl:ok large-magic-number@38ea, magic-literal@38ea -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('G4 NEG: @FormatSettings.X (addr) stays silent', TT3s2.CountAt(Rows, Rule, 46) = 0);  // dl:ok large-magic-number@6017, magic-literal@6017 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('G5 NEG: a LOCAL named FormatSettings passed as var stays silent', TT3s2.CountAt(Rows, Rule, 54) = 0);  // dl:ok large-magic-number@fa09, magic-literal@fa09 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var G5: string:= TT3.Go(Fx, ['sql', '--db', Db, '--query', 'SELECT access_mode, receiver_text FROM refs WHERE kind = ''member-access'' AND start_line = 54'], True).Both;
    FRec.Add('G5 CONTROL: line 54 IS a var-mode FormatSettings member access (only the shadow check silences it)', TRegEx.IsMatch(G5, 'var\s+FormatSettings', [roIgnoreCase]), G5);
    var Fc: string:= TT3.Go(Fx, ['query', 'find-callers', '--name', 'DecimalSeparator', '--db', Db], True).Both;
    FRec.Add('C1: find-callers tags the Inc site [readwrite]', TRegEx.IsMatch(Fc, 'fsw\.pas:31:\d+\s+DecimalSeparator[^\r\n]*\[readwrite\]', [roIgnoreCase]), Fc);
    FRec.Add('C2: find-callers tags the var-argument site [var]', TRegEx.IsMatch(Fc, 'fsw\.pas:41:\d+\s+DecimalSeparator[^\r\n]*\[var\]', [roIgnoreCase]), Fc);
    FRec.Add('C3 CONTROL: the read site keeps [read]', TRegEx.IsMatch(Fc, 'fsw\.pas:25:\d+\s+DecimalSeparator[^\r\n]*\[read\]', [roIgnoreCase]), Fc);

    var Old: string:= OldExe;
    FSkipP0:= Old = '';
    if FSkipP0 then
      FRec.Add(P0Id, True, 'SKIP: no -OldExe given')
    else
    begin
      var Db0: string:= Fx.P('fsw-old.sqlite');
      TDLProcess.Run(Old, ['index', Fx.P('src'), '--db', Db0, '--library-db', 'none'], Fx.P('src'), 600000);  // dl:ok large-magic-number@c2a0, magic-literal@c2a0 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
      // 2.0 UPGRADE20 (f750a3742): an index without a table a rule lane reads (a pre-1.63 DB has no symbol_extras) stops lint-all with
      // the older-index sentence and the index command, instead of the 1.63-1.70 degraded run (fact arm silent, .scm arm firing).
      // 2.4 PROFILECERT24 (0bbd41883): lint-all no longer does the lane work of a rule the run reports nothing for, and the
      // default run's only lane that read a pre-1.63-missing table was the OFF rule variant-record-punning -- so the run
      // enables it: the contract under test is that a lane which DOES read a missing table stops the run.
      var R0: TDLProcResult:= TT3.Go(Fx, ['lint-all', '--db', Db0, '--library-db', 'none', '--enable', 'variant-record-punning'], True);
      FRec.Add(P0Id, (R0.ExitCode = 2) and R0.Both.Contains('this index was built by an older drag-lint'), 'exit=' + IntToStr(R0.ExitCode) + ' ' + R0.Both);  // dl:ok magic-literal -- REVIEWED 2026-12-20 v200: exit 2 = the documented stale-index refusal
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s2FpTailFactsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s2FpTailFactsTest.T1FpTailFactsCheck(const pId: string);
begin
  if FSkipP0 and (pId = P0Id) then
    Assert.Pass('SKIP: no -OldExe given (DRAGLINT_OLD_EXE unset or no engine older than 1.63), as the runner');
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FpTailFactsCheck', ['G SANITY: lint-all JSON parsed and the .scm arm still fires on FormatSettings.X :=', 'G1: Inc(FormatSettings.DecimalSeparator) reported (access_mode readwrite)',
    'G2: TakeVar(FormatSettings.DecimalSeparator) reported (access_mode var)', 'G3 NEG: reads (lines 25 / 26) stay silent', 'G4 NEG: @FormatSettings.X (addr) stays silent',
    'G5 NEG: a LOCAL named FormatSettings passed as var stays silent', 'G5 CONTROL: line 54 IS a var-mode FormatSettings member access (only the shadow check silences it)',
    'C1: find-callers tags the Inc site [readwrite]', 'C2: find-callers tags the var-argument site [var]', 'C3 CONTROL: the read site keeps [read]', P0Id]);
  TDUnitX.RegisterTestFixture(TDLT3s2FpTailFactsTest);

end.
