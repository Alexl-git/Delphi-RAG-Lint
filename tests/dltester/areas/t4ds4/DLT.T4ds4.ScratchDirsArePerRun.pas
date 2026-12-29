unit DLT.T4ds4.ScratchDirsArePerRun;

/// <summary>Twin of run_scratch_dirs_are_per_run.ps1: static guard: no run_*.ps1 under tests, sdk or tools names a FIXED scratch path directly under a temp root (C:\TEMP, $env:TEMP, $env:TMP) unless the line carries a per-run component ($PID, a GUID, Get-Random, a to-the-second stamp); comments, block comments, verbatim here-string bodies and a path nested inside another string are text, not paths; a planted runner (12 fixed shapes, 15 safe shapes, one fixed path after a here-string) proves the scan.</summary>
/// <remarks>4 runner checks -> 4 tests, 1:1 (ids = the runner Check names). Pure file-system scan of the folders tests, sdk and tools of this worktree with the runner own regexes and comment / here-string / nested-quote state machine, in Delphi; the planted control file lives in the scratch folder. No engine call. Category t4ds4. Category t4ds4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_scratch_dirs_are_per_run.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds4')]
  TDLT4ds4ScratchDirsArePerRunTest = class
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
    procedure T1ScratchCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

const
  IDS: array[0..3] of string = (
    'every planted fixed shape is flagged',
    'no planted safe shape is flagged',
    'the runner scan found runners at all (vacuity)',
    'no run_*.ps1 names a fixed scratch path under a temp root');
  // dl-hyg:ok fixture TEXT: the planted runner lines carry the temp-root spellings the guard hunts; they are written to a scratch file, never used as a path
  CT = 'C:\' + 'TEMP\' + 'draglint_';  // dl:ok hardcoded-absolute-path@bea1 -- REVIEWED 2026-12-06 DTEST4D: fixture TEXT of the planted runner, written to a scratch file and never used as a path
  ET = '$env:' + 'TEMP\' + 'drag-lint-';
  CR = 'C:\' + 'TEMP\';  // dl:ok hardcoded-absolute-path@e350 -- REVIEWED 2026-12-06 DTEST4D: fixture TEXT of the planted runner, written to a scratch file and never used as a path
  ER = '$env:' + 'TEMP\';
  TEMP_ROOT = '(?:C:\\TEMP|\$env:TEMP|\$env:TMP)';
  NAME_START = '[A-Za-z0-9_]';
  LITERAL_RE = TEMP_ROOT + '\\' + NAME_START;
  JOIN_RE = 'Join-Path\s+' + TEMP_ROOT + '\s+\(?\s*[''"]' + NAME_START;
  PER_RUN_RE = '\$PID\b|\$\{PID\}|Guid|GetRandomFileName|Get-Random|Get-Date -Format ''[^'']*HHmmss';
  BACKTICK = '`';

/// <summary>The runner's Test-NestedLiteral: whether the literal at pAt sits in a quote nested inside another string (a character run of the outer string, not a path value).</summary>
function NestedLiteral(const pLine: string; pAt: Integer): Boolean;
begin
  var St: Char:= #0;
  var I: Integer:= 0;
  while I < pAt do
  begin
    var C: Char:= pLine[I + 1];
    if St = '"' then
    begin
      if C = BACKTICK then
      begin
        Inc(I, 2);
        Continue;
      end;
      if C = '"' then
        St:= #0;
    end
    else if St = '''' then
    begin
      if C = '''' then
        St:= #0;
    end
    else if (C = '"') or (C = '''') then
      St:= C;
    Inc(I);
  end;
  if pAt = 0 then
    Exit(False);
  var Prev: Char:= pLine[pAt];
  Result:= ((St = '"') and (Prev = '''')) or ((St = '''') and (Prev = '"'));
end;

/// <summary>The runner's Find-FixedScratch: "relative-file:line: text" for every flagged line of every run_*.ps1 under pRoot.</summary>
function FindFixedScratch(const pRoot: string): TArray<string>;
begin
  Result:= nil;
  var Joined: TRegEx:= TRegEx.Create(JOIN_RE, [roIgnoreCase]);
  var Literal: TRegEx:= TRegEx.Create(LITERAL_RE, [roIgnoreCase]);
  var PerRun: TRegEx:= TRegEx.Create(PER_RUN_RE, [roIgnoreCase]);
  for var F: string in TDirectory.GetFiles(pRoot, 'run_*.ps1', TSearchOption.soAllDirectories) do
  begin
    var InBlock: Boolean:= False;
    var InVerbatim: Boolean:= False;
    var N: Integer:= 0;
    for var Line: string in TFile.ReadAllLines(F, TEncoding.UTF8) do
    begin
      Inc(N);
      if InVerbatim then
      begin
        if TRegEx.IsMatch(Line, '^''@') then
          InVerbatim:= False;
        Continue;
      end;
      if InBlock then
      begin
        if Line.Contains('#>') then
          InBlock:= False;
        Continue;
      end;
      if TRegEx.IsMatch(Line, '^\s*<#') then
      begin
        if not Line.Contains('#>') then
          InBlock:= True;
        Continue;
      end;
      if TRegEx.IsMatch(Line, '^\s*#') then
        Continue;
      if TRegEx.IsMatch(Line, '@''\s*$') then
        InVerbatim:= True;
      var IsLiteral: Boolean:= False;
      for var M: TMatch in Literal.Matches(Line) do
        if not NestedLiteral(Line, M.Index - 1) then
        begin
          IsLiteral:= True;
          Break;
        end;
      if not (IsLiteral or Joined.IsMatch(Line)) then
        Continue;
      if PerRun.IsMatch(Line) then
        Continue;
      Result:= Result + [Format('%s:%d: %s', [F.Substring(Length(pRoot)).TrimLeft(['\']), N, Line.Trim])];
    end;
  end;
end;

/// <summary>The planted runner lines of the positive control: 12 fixed shapes, 15 safe shapes, 1 fixed path after the here-string.</summary>
function PlantedLines(out pBad, pGood: Integer): TArray<string>;
begin
  Result:= [
    '[string]$WorkDir = "' + CT + 'planted_literal"',
    '$w = ''' + CT + 'planted_single''',
    '$s = Join-Path C:\TEMP ''draglint_planted_join''',
    '[string]$WorkDir = "' + ET + 'planted-env"',
    '$w = "$env:TEMP\draglint_planted_underscore"',
    '$w = Join-Path $env:TEMP ''drag-lint-planted-envjoin''',
    '$d = Join-Path C:\TEMP (''draglint_planted_built_'' + $name)',
    '[string]$WorkDir = "' + ER + 'plantedflush"',
    '$db = Join-Path $env:TEMP "planted_plain.sqlite"',
    '$db = Join-Path $env:TEMP ("lintstore_" + $case.Name + ".sqlite")',
    '$sb = "' + ER + 'planted_text"; Remove-Item $sb -Recurse',
    '& $exe index $dir "--db=' + CR + 'planted_mid.sqlite"'];
  pBad:= Length(Result);
  Result:= Result + [
    '[string]$WorkDir = "' + CT + 'planted_ok_$PID"',
    '[string]$WorkDir = "' + ET + 'planted-ok-$PID"',
    '$s = Join-Path C:\TEMP "draglint_planted_ok_$PID"',
    '$s = Join-Path C:\TEMP ([guid]::NewGuid().ToString())',
    '$d = Join-Path C:\TEMP (''draglint_planted_built_'' + $name + "_$PID")',
    '$d = Join-Path $env:TEMP (''draglint_planted_stamp_'' + (Get-Date -Format ''yyyyMMdd-HHmmss''))',
    '$db = Join-Path $env:TEMP ("lintstore_" + $case.Name + "_$PID.sqlite")',
    '# $w = "' + CT + 'planted_in_comment"',
    '<#',
    '  ' + CT + 'planted_in_block',
    '#>',
    '$codeLine = LineOf "S := ''' + CR + 'x.txt'';"',
    '$body = @''',
    '  S := ''' + CR + 'x.txt'';',
    '''@'];
  pGood:= Length(Result) - pBad;
  Result:= Result + ['$w2 = "' + ER + 'planted_after_heredoc"'];
end;

procedure TDLT4ds4ScratchDirsArePerRunTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds4scratchguard');
  try
    var Bad, Good: Integer;
    var Planted: TArray<string>:= PlantedLines(Bad, Good);
    TFile.WriteAllText(Fx.P('run_planted_fixture.ps1'), string.Join(#13#10, Planted) + #13#10, TEncoding.ASCII);
    var Ctl: TArray<string>:= FindFixedScratch(Fx.Work);
    var Flagged: TArray<Integer>:= nil;
    for var H: string in Ctl do
      Flagged:= Flagged + [StrToInt(H.Split([':'])[1])];
    var FirstAfter: Integer:= Bad + Good + 1;
    var Expected: TArray<Integer>:= nil;
    for var I: Integer:= 1 to Bad do
      Expected:= Expected + [I];
    Expected:= Expected + [FirstAfter];
    var Missing: Boolean:= False;
    var Lines: string:= '';
    for var L: Integer in Flagged do
      Lines:= Lines + IntToStr(L) + ',';
    for var E: Integer in Expected do
    begin
      var Hit: Boolean:= False;
      for var L: Integer in Flagged do
        Hit:= Hit or (L = E);
      Missing:= Missing or not Hit;
    end;
    FRec.Add(IDS[0], not Missing, 'flagged lines: ' + Lines);
    FRec.Add(IDS[1], Length(Flagged) = Length(Expected), 'flagged ' + IntToStr(Length(Flagged)) + ', expected ' + IntToStr(Length(Expected)));
    { 2.11 removed the last runner under tests, 2.12 those of the SDK; the ones left are under tools. }
    var Runners: Integer:= 0;
    var Found: TArray<string>:= nil;
    for var Dir: string in ['tests', 'sdk', 'tools'] do
    begin
      Runners:= Runners + Length(TDirectory.GetFiles(TDLPaths.Repo(Dir), 'run_*.ps1', TSearchOption.soAllDirectories));
      Found:= Found + FindFixedScratch(TDLPaths.Repo(Dir));
    end;
    FRec.Add(IDS[2], Runners > 0, 'runners: ' + IntToStr(Runners));
    var Detail: string:= '';
    for var H: string in Found do
      Detail:= Detail + ' fixed: ' + H;
    FRec.Add(IDS[3], Length(Found) = 0, IntToStr(Length(Found)) + ' line(s)' + Detail);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds4ScratchDirsArePerRunTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds4ScratchDirsArePerRunTest.T1ScratchCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ScratchCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds4ScratchDirsArePerRunTest);

end.
