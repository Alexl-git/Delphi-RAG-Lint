unit DLT.Ps2508.HygResults;

/// <summary>Twin of run_v166_DTEST_HYG_results.ps1 (1.66 DTEST-HYG, plan section 4 "Results"): every test that ran has exactly one results.tsv line and the RUN-END counts match the lines.</summary>
/// <remarks>Same checks as the runner, one test each (4 plus the runner's final PASS line): a sandboxed CHILD run of this exe over the categories hyg,hygplant,selftest,doccache,ported, the one of the growth twin (THygChild; DL_PS2508_RESULTS_INCLUDE names others for a run of its own) with --xml, its lines in results.tsv (selected by the runId of its RUN-START line) checked against the NUnit XML test cases; then the same checker over three doctored copies of the lines (one test line dropped, one duplicated, the RUN-END total off by one) which must each report a problem (positive controls). A run whose XML holds no test case fails (vacuous). Category ps2508.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_DTEST_HYG_results.ps1 twin.</summary>
  [TestFixture]  // dl:ok middle-man@ec01 -- REVIEWED 2026-12-23 PS25-08: the DLTester TC4Rec twin pattern: SetupFixture records every check once, each DUnitX case only asserts its recorded verdict
  [Category('ps2508')]
  TDLPs2508HygResultsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the sandboxed child once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2508HygResultsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.Ps2508.HygTempGrowth,
  DLT.Ps2508.Sandbox;

const
  ID_REAL = 'one line per test, RUN-END counts match';
  ID_DROP = 'control ''dropped line'' RED';
  ID_DUP = 'control ''duplicated line'' RED';
  ID_OFF = 'control ''RUN-END total+1'' RED';
  ID_PASS = 'PASS (4 checks: run clean, 3 controls RED)';
  ENV_INCLUDE = 'DL_PS2508_RESULTS_INCLUDE';
  RUN_TIMEOUT_MS = 1_800_000;
  COL_RUNID = 1;
  COL_TEST = 4;
  COL_OUTCOME = 5;
  COL_MESSAGE = 7;
  COLS_RUN = 8;
  COLS_TEST = 10;
  TAB = #9;
  RUN_START = 'RUN-START';
  RUN_END = 'RUN-END';
  RE_COUNTS = 'total=(\d+) pass=(\d+) fail=(\d+) skip=(\d+)';
  COUNT_NAMES: array[1..4] of string = ('total', 'pass', 'fail', 'skip');

function Cols(const pLine: string): TArray<string>;
begin
  Result:= pLine.Split([TAB]);
end;

function IsFrame(const pCols: TArray<string>): Boolean;
begin
  Result:= (Length(pCols) > COL_TEST) and ((pCols[COL_TEST] = RUN_START) or (pCols[COL_TEST] = RUN_END));
end;

/// <summary>The runner's Test-ResultLines: problems of one run's lines against the XML test keys ('Fixture.Test').</summary>
/// <param name="pLines">The run's results.tsv lines.</param>
/// <param name="pKeys">The XML test keys.</param>
/// <returns>The problems; empty = clean.</returns>
function TestResultLines(const pLines, pKeys: TArray<string>): TArray<string>;
begin
  var Pr: TList<string>:= TList<string>.Create;
  var Tests: TList<TArray<string>>:= TList<TArray<string>>.Create;
  var Ends: TList<TArray<string>>:= TList<TArray<string>>.Create;
  try
    var Starts: Integer:= 0;
    var Bad: Integer:= 0;
    for var Line: string in pLines do
    begin
      var C: TArray<string>:= Cols(Line);
      if (Length(C) <> COLS_RUN) and (Length(C) <> COLS_TEST) then
        Inc(Bad)
      else if not IsFrame(C) then
        Tests.Add(C);
      if (Length(C) > COL_TEST) and (C[COL_TEST] = RUN_START) then
        Inc(Starts);
      if (Length(C) > COL_TEST) and (C[COL_TEST] = RUN_END) then
        Ends.Add(C);
    end;
    if Bad > 0 then
      Pr.Add(Format('%d line(s) without 8 or 10 columns', [Bad]));
    if Starts <> 1 then
      Pr.Add(Format('RUN-START lines: %d (want 1)', [Starts]));
    if Ends.Count <> 1 then
      Pr.Add(Format('RUN-END lines: %d (want 1)', [Ends.Count]));
    for var K: string in pKeys do
    begin
      var N: Integer:= 0;
      for var T: TArray<string> in Tests do
        if T[COL_TEST].EndsWith('.' + K) then
          Inc(N);
      if N <> 1 then
        Pr.Add(Format('%s has %d results line(s) (want 1)', [K, N]));
    end;
    if Tests.Count <> Length(pKeys) then
      Pr.Add(Format('test lines %d <> XML test cases %d', [Tests.Count, Length(pKeys)]));
    if Ends.Count = 1 then
    begin
      var M: TMatch:= TRegEx.Match(Ends[0][COL_MESSAGE], RE_COUNTS);
      if M.Success then
      begin
        var Want: array[1..4] of Integer;
        Want[1]:= Tests.Count;
        Want[2]:= 0;
        Want[3]:= 0;
        Want[4]:= 0;
        for var T: TArray<string> in Tests do
        begin
          if T[COL_OUTCOME] = 'PASS' then
            Inc(Want[2]);
          if T[COL_OUTCOME] = 'FAIL' then
            Inc(Want[3]);
          if T[COL_OUTCOME] = 'SKIP' then
            Inc(Want[4]);
        end;
        for var I: Integer:= Low(COUNT_NAMES) to High(COUNT_NAMES) do
          if StrToInt(M.Groups[I].Value) <> Want[I] then
            Pr.Add(Format('RUN-END %s=%s but lines say %d', [COUNT_NAMES[I], M.Groups[I].Value, Want[I]]));
      end
      else
        Pr.Add('RUN-END message unreadable: ' + Ends[0][COL_MESSAGE]);
    end;
    Result:= Pr.ToArray;
  finally
    Ends.Free;
    Tests.Free;
    Pr.Free;
  end;
end;

function XmlUnescape(const pText: string): string;
begin
  Result:= pText.Replace('&lt;', '<').Replace('&gt;', '>').Replace('&quot;', '"').Replace('&apos;', '''').Replace('&amp;', '&');
end;

/// <summary>The runner's XML keys: "Suite.Case" for every test-case, Suite = its nearest enclosing test-suite.</summary>
/// <param name="pXml">The NUnit XML text.</param>
/// <returns>One key per test-case.</returns>
function XmlKeys(const pXml: string): TArray<string>;
begin
  var Keys: TList<string>:= TList<string>.Create;
  var Stack: TStack<string>:= TStack<string>.Create;
  try
    var NameRe: TRegEx:= TRegEx.Create('\bname="([^"]*)"');
    for var M: TMatch in TRegEx.Matches(pXml, '<(/?)(test-suite|test-case)\b([^>]*)>') do
    begin
      var Closing: Boolean:= M.Groups[1].Value = '/';
      var SelfClosed: Boolean:= M.Groups[3].Value.EndsWith('/');
      var Nm: TMatch:= NameRe.Match(M.Groups[3].Value);
      var Name: string:= if Nm.Success then XmlUnescape(Nm.Groups[1].Value) else '';
      if M.Groups[2].Value = 'test-suite' then
      begin
        if Closing then
          Stack.Pop
        else if not SelfClosed then
          Stack.Push(Name);
      end
      else if not Closing then
        Keys.Add((if Stack.Count > 0 then Stack.Peek else '') + '.' + Name);
    end;
    Result:= Keys.ToArray;
  finally
    Stack.Free;
    Keys.Free;
  end;
end;

procedure Control(pRec: TC4Rec; const pId: string; const pLines, pKeys: TArray<string>);
begin
  var R: TArray<string>:= TestResultLines(pLines, pKeys);
  pRec.Add(pId, Length(R) > 0, if Length(R) > 0 then 'RED: ' + R[0] else 'stayed GREEN');
end;

{ A child run over other categories than the shared one. }
function OwnRun(const pInclude: string): THygChildOutput;
begin
  Result:= Default(THygChildOutput);
  var Sb: TPs2508Sandbox:= TPs2508Sandbox.Create('ps2508res');
  try
    Result.ExitCode:= Sb.Run(['--exitbehavior:Continue', '--xml:' + Sb.Xml, '--include:' + pInclude], [], RUN_TIMEOUT_MS).ExitCode;
    if TFile.Exists(Sb.Xml) then Result.Xml:= TFile.ReadAllText(Sb.Xml, TEncoding.UTF8);
    if TFile.Exists(Sb.Results) then Result.Results:= TFile.ReadAllText(Sb.Results, TEncoding.UTF8);
  finally
    Sb.Free;
  end;
end;

procedure TDLPs2508HygResultsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Inc_: string:= GetEnvironmentVariable(ENV_INCLUDE);
  var Child: THygChildOutput:= if Inc_ = '' then THygChild.Shared else OwnRun(Inc_);
  if (Child.Xml = '') or (Child.Results = '') then
  begin
    FRec.Add(ID_REAL, False, Format('exit %d, no XML or no results.tsv', [Child.ExitCode]));
    Exit;
  end;
  var Keys: TArray<string>:= XmlKeys(Child.Xml);
  var All: TList<string>:= TList<string>.Create;
  var Lines: TList<string>:= TList<string>.Create;
  try
    var RunId: string:= '';
    for var Line: string in Child.Results.Replace(#13, '').Split([#10]) do
    begin
      if Line = '' then
        Continue;
      All.Add(Line);
      var C: TArray<string>:= Cols(Line);
      if (Length(C) > COL_TEST) and (C[COL_TEST] = RUN_START) then
        RunId:= C[COL_RUNID];
    end;
    for var Line: string in All do
    begin
      var C: TArray<string>:= Cols(Line);
      if (Length(C) > COL_RUNID) and (C[COL_RUNID] = RunId) then
        Lines.Add(Line);
    end;
    var Real: TArray<string>:= TestResultLines(Lines.ToArray, Keys);
    var Ok: Boolean:= Length(Real) = 0;
    var Detail: string:= string.Join('; ', Real);
    if Length(Keys) = 0 then
    begin
      Ok:= False;
      Detail:= 'the XML holds no test case (vacuous run)';
    end;
    FRec.Add(ID_REAL, Ok, Detail);

    var FirstTest: Integer:= -1;
    for var I: Integer:= 0 to Lines.Count - 1 do
      if not IsFrame(Cols(Lines[I])) then
      begin
        FirstTest:= I;
        Break;
      end;
    if FirstTest < 0 then
    begin
      FRec.Add(ID_DROP, False, 'the run has no test line to doctor');
      FRec.Add(ID_DUP, False, 'the run has no test line to doctor');
      FRec.Add(ID_OFF, False, 'the run has no test line to doctor');
    end
    else
    begin
      var Dropped: TList<string>:= TList<string>.Create;
      var Dup: TList<string>:= TList<string>.Create;
      var OffEnd: TList<string>:= TList<string>.Create;
      try
        var TotalRe: TRegEx:= TRegEx.Create('total=(\d+)');
        for var Line: string in Lines do
        begin
          if Line <> Lines[FirstTest] then
            Dropped.Add(Line);
          Dup.Add(Line);
          var C: TArray<string>:= Cols(Line);
          var M: TMatch:= TotalRe.Match(Line);
          if (Length(C) > COL_TEST) and (C[COL_TEST] = RUN_END) and M.Success then
            OffEnd.Add(Line.Replace(M.Value, 'total=' + IntToStr(StrToInt(M.Groups[1].Value) + 1)))
          else
            OffEnd.Add(Line);
        end;
        Dup.Add(Lines[FirstTest]);
        Control(FRec, ID_DROP, Dropped.ToArray, Keys);
        Control(FRec, ID_DUP, Dup.ToArray, Keys);
        Control(FRec, ID_OFF, OffEnd.ToArray, Keys);
      finally
        OffEnd.Free;
        Dup.Free;
        Dropped.Free;
      end;
    end;
  finally
    Lines.Free;
    All.Free;
  end;
  var Failed: string;
  var N: Integer:= FRec.Failures(Failed);
  FRec.Add(ID_PASS, N = 0, if N = 0 then '' else 'failed: ' + Failed);
end;

procedure TDLPs2508HygResultsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2508HygResultsTest.TPs2508HygResultsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2508HygResultsCheck', [ID_REAL, ID_DROP, ID_DUP, ID_OFF, ID_PASS]);
  TDUnitX.RegisterTestFixture(TDLPs2508HygResultsTest);

end.
