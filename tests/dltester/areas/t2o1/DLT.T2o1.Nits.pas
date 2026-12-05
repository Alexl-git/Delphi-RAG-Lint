unit DLT.T2o1.Nits;

/// <summary>Twin of run_v161_nits.ps1 (1.61 lane NITS): the 1.60 review nits. Shape 1 hardcoded-connection-string fires on a doubled-quote password and stays quiet on a concatenation, a placeholder and a bare keyword; shape 2 duplicate-global-decl compares a type that names only LIBRARY names as identical and still says "NOT compared" for a project record without signature; shape 3 a legacy (1.51.0) marker hash recorded a little higher still verifies while one recorded far higher does not (floor span 8, proportional span metric div 8, both edges); shape 4 the viewhost stage runner leaves no dl-viewstage-* folder behind when it dies.</summary>
/// <remarks>Same checks and expectations as the runner. The shape 1 and 2 units are the runner's here-strings, kept verbatim as tests\dltester\areas\t2o1\fixtures\nits_*.txt. The engine runs in-process (TDLEngine), stdout only (the JSON verbs), --rules-dir is the repo rules folder as the runner's -Rules default; shape 4 runs the stage runner in a pwsh child through TDLProcess with its temp variables pointed at a scratch folder inside the child. Category t2o1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v161_nits.ps1 twin.</summary>
  [TestFixture]
  [Category('t2o1')]
  TDLT2o1NitsTest = class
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
    procedure O1NitsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit;

const
  HashChars = 4;
  FirstParams = 40;
  SecondParams = 96;
  SpanFloor = 8;
  RecordedSmallDrop = 44;
  RecordedFar = 60;

/// <summary>A fixture text of this runner.</summary>
function FixText(pN: Integer): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t2o1\fixtures\nits_' + IntToStr(pN) + '.txt'), TEncoding.ASCII);
end;

/// <summary>The legacy (1.51.0) hash: sha256(sha256(normalized header)[0..4] + '|' + metric)[0..4].</summary>
function LegacyHash(const pHeader: string; pMetric: Integer): string;
begin
  var Norm: string:= pHeader.Replace(' ', '').Replace(#9, '').ToLower;
  var H1: string:= THashSHA2.GetHashString(Norm);
  Result:= THashSHA2.GetHashString(H1.Substring(0, HashChars) + '|' + IntToStr(pMetric)).Substring(0, HashChars);
end;

/// <summary>The 40- or 96-parameter header of the probe.</summary>
function ManyHeader(pCount: Integer): string;
begin
  Result:= 'procedure Many(';
  for var I: Integer:= 1 to pCount do
    Result:= Result + (if I = 1 then '' else '; ') + 'A' + IntToStr(I) + ': Integer';
  Result:= Result + ');';
end;

/// <summary>What one lint run of the span probe reported.</summary>
type
  TSpanRun = record
    Finding, Stale: Boolean;
    function Text: string;
  end;

function TSpanRun.Text: string;
begin
  Result:= 'finding=' + BoolToStr(Finding, True) + ' stale=' + BoolToStr(Stale, True);
end;

/// <summary>Writes the span probe unit with an optional legacy marker on the implementation header.</summary>
procedure WriteProbe(pFx: TC4Fx; const pHeader, pMarker: string);
begin
  var Hdr: string:= pHeader;
  if pMarker <> '' then
    Hdr:= Hdr + '  // dl:ok too-many-parameters@' + pMarker + ' -- probe';
  pFx.Put('s3\uSpan.pas', 'unit uSpan;'#10'interface'#10 + pHeader + #10'implementation'#10#10 + Hdr + #10'begin'#10'end;'#10'end.');
end;

/// <summary>Lints the span probe for too-many-parameters.</summary>
function LintProbe(pFx: TC4Fx): TSpanRun;
begin
  var Txt: string:= TDLEngine.Run(['lint', pFx.P('s3\uSpan.pas'), '--db', pFx.P('span.sqlite'), '--rule', 'too-many-parameters'], pFx.Work).StdOut;
  Result.Finding:= TRegEx.IsMatch(Txt, '\[\w+\] too-many-parameters:');
  Result.Stale:= Txt.Contains('review-marker-stale');
end;

/// <summary>The message of the duplicate-global-decl findings that start with a type name, joined.</summary>
function DupMsg(const pAll: TArray<TTwinFind>; const pName: string): string;
begin
  Result:= '';
  for var F: TTwinFind in pAll do
    if (F.Rule = 'duplicate-global-decl') and TRegEx.IsMatch(F.Msg, '^' + TRegEx.Escape(pName) + '\b') then
      Result:= Result + (if Result = '' then '' else ' | ') + F.Msg;
end;

procedure TDLT2o1NitsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2onits');
  try
    var Rules: string:= TDLPaths.Repo('rules');
    // ---- 1 hardcoded-connection-string, doubled-quote value
    var F1: string:= 'uConnQuote.pas';
    Fx.Put(F1, FixText(1));
    var Want: string:= '';
    var Ls: TArray<string>:= TFile.ReadAllLines(Fx.P(F1), TEncoding.ASCII);
    for var I: Integer:= 0 to High(Ls) do
      if TRegEx.IsMatch(Ls[I], '//\s*TP\b') then
        Want:= Want + (if Want = '' then '' else ',') + IntToStr(I + 1);
    var Got: string:= '';
    var Seen: TList<Integer>:= TList<Integer>.Create;
    try
      for var F: TTwinFind in TTwinKit.FindsOf(TDLEngine.Run(['lint', Fx.P(F1), '--json', '--quiet', '--rules-dir', Rules, '--rule', 'hardcoded-connection-string'], Fx.Work).StdOut) do
        if (F.Rule = 'hardcoded-connection-string') and (Seen.IndexOf(F.Line) < 0) then
          Seen.Add(F.Line);
      Seen.Sort;
      for var L: Integer in Seen do
        Got:= Got + (if Got = '' then '' else ',') + IntToStr(L);
    finally
      Seen.Free;
    end;
    FRec.Add('hardcoded-connection-string fires exactly on the TP lines', Got = Want, 'want [' + Want + '] got [' + Got + ']');

    // ---- 2 duplicate-global-decl, library names
    for var U: string in ['uLibA', 'uLibB'] do
      Fx.Put('c2\' + U + '.pas', FixText(2).Replace('UNITNAME', U));
    Fx.Put('empty.json', '{ }');
    var Db2: string:= Fx.P('c2.sqlite');
    TDLEngine.Run(['index', Fx.P('c2'), '--db', Db2, '--quiet'], Fx.Work);
    FRec.Add('shape 2 scratch index built', TFile.Exists(Db2), '');
    var All2: TArray<TTwinFind>:= TTwinKit.FindsOf(TDLEngine.Run(['lint-all', '--db', Db2, '--config', Fx.P('empty.json'), '--json', '--quiet', '--rules-dir', Rules, '--library-db', 'none'], Fx.Work).StdOut);
    var M: string:= DupMsg(All2, 'TLibColors');
    FRec.Add('TLibColors (array of the library type TColor) is reported and says identical', (M <> '') and M.Contains('identical,') and not M.Contains('NOT compared'), M);
    M:= DupMsg(All2, 'TLibNames');
    FRec.Add('TLibNames (array of the library type TStrings) says identical', (M <> '') and M.Contains('identical,') and not M.Contains('NOT compared'), M);
    M:= DupMsg(All2, 'TProjArr');
    FRec.Add('CONTROL: TProjArr (names the project record TProjRec, no signature compare) still says NOT compared', (M <> '') and M.Contains('NOT compared'), M);

    // ---- 3 legacy marker span
    var Hdr: string:= ManyHeader(FirstParams);
    WriteProbe(Fx, Hdr, '');
    TDLEngine.Run(['index', Fx.P('s3'), '--db', Fx.P('span.sqlite')], Fx.Work);
    var R: TSpanRun:= LintProbe(Fx);
    FRec.Add('3.1 too-many-parameters fires on the unmarked 40-parameter probe (positive control)', R.Finding, R.Text);
    WriteProbe(Fx, Hdr, LegacyHash(Hdr, RecordedSmallDrop));
    R:= LintProbe(Fx);
    FRec.Add('3.2 legacy @44, measures 40 (small recount drop): suppressed', not R.Finding and not R.Stale, R.Text);
    WriteProbe(Fx, Hdr, LegacyHash(Hdr, RecordedFar));
    R:= LintProbe(Fx);
    FRec.Add('3.3 legacy @60, measures 40 (far higher): stale, finding stays', R.Stale and R.Finding, R.Text);
    // metric 40 -> span 8 (the floor): @48 is the last suppressed value, @49 the first stale one.
    WriteProbe(Fx, Hdr, LegacyHash(Hdr, FirstParams + SpanFloor));
    R:= LintProbe(Fx);
    FRec.Add('3.4 legacy @48 = 40 + 8 (span floor edge): suppressed', not R.Finding and not R.Stale, R.Text);
    WriteProbe(Fx, Hdr, LegacyHash(Hdr, FirstParams + SpanFloor + 1));
    R:= LintProbe(Fx);
    FRec.Add('3.5 legacy @49 = one past the floor span: stale', R.Stale and R.Finding, R.Text);
    // metric 96 -> span 96 div 8 = 12 (the proportional part): @108 suppressed, @109 stale.
    Hdr:= ManyHeader(SecondParams);
    WriteProbe(Fx, Hdr, '');
    TDLEngine.Run(['index', Fx.P('s3'), '--db', Fx.P('span.sqlite')], Fx.Work);
    WriteProbe(Fx, Hdr, LegacyHash(Hdr, SecondParams + SecondParams div SpanFloor));
    R:= LintProbe(Fx);
    FRec.Add('3.6 legacy @108 = 96 + 96 div 8 (proportional edge): suppressed', not R.Finding and not R.Stale, R.Text);
    WriteProbe(Fx, Hdr, LegacyHash(Hdr, SecondParams + SecondParams div SpanFloor + 1));
    R:= LintProbe(Fx);
    FRec.Add('3.7 legacy @109 = one past the proportional span: stale', R.Stale and R.Finding, R.Text);

    // ---- 4 viewhost stage runner leak
    var Pwsh: string:= FileSearch('pwsh.exe', GetEnvironmentVariable('PATH'));
    var Tmp4: string:= Fx.P('tmp4');
    TDirectory.CreateDirectory(Tmp4);
    TDirectory.CreateDirectory(Fx.P('bare-repo'));   // no build\stage-engine.ps1: Copy-Item throws under Stop
    var Cmd: string:= '$ErrorActionPreference=''Stop''; $env:TEMP=''' + Tmp4 + '''; $env:TMP=''' + Tmp4 + '''; try { & ''' +
      TDLPaths.Repo('tests\autotest\run_v160_viewhost_stage.ps1') + ''' -Repo ''' + Fx.P('bare-repo') + ''' } catch { }';
    TDLProcess.Run(Pwsh, ['-NoProfile', '-Command', Cmd], Fx.Work);
    var Left: TArray<string>:= TDirectory.GetDirectories(Tmp4, 'dl-viewstage-*');
    FRec.Add('no dl-viewstage-* work dir is left behind after the runner dies', Length(Left) = 0, 'left: ' + string.Join(', ', Left));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2o1NitsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2o1NitsTest.O1NitsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('O1NitsCheck', ['hardcoded-connection-string fires exactly on the TP lines', 'shape 2 scratch index built',
    'TLibColors (array of the library type TColor) is reported and says identical', 'TLibNames (array of the library type TStrings) says identical',
    'CONTROL: TProjArr (names the project record TProjRec, no signature compare) still says NOT compared',
    '3.1 too-many-parameters fires on the unmarked 40-parameter probe (positive control)', '3.2 legacy @44, measures 40 (small recount drop): suppressed',
    '3.3 legacy @60, measures 40 (far higher): stale, finding stays', '3.4 legacy @48 = 40 + 8 (span floor edge): suppressed', '3.5 legacy @49 = one past the floor span: stale',
    '3.6 legacy @108 = 96 + 96 div 8 (proportional edge): suppressed', '3.7 legacy @109 = one past the proportional span: stale',
    'no dl-viewstage-* work dir is left behind after the runner dies']);
  TDUnitX.RegisterTestFixture(TDLT2o1NitsTest);

end.
