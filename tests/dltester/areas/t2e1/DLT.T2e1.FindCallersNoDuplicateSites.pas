unit DLT.T2e1.FindCallersNoDuplicateSites;

/// <summary>`query find-callers --name Run` prints each call site once (a qualified call is one row, not a call + member-access pair), two real calls on one line stay two rows, and the store still holds both refs at the qualified site.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (7 Checks -> 7 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_find_callers_no_duplicate_sites.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e1')]
  TDLT2eFindCallersNoDuplicateSitesTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>All three fixture lines located.</summary>
    [Test] procedure FixtureLinesLocated;
    /// <summary>Control: the unqualified call is still listed.</summary>
    [Test] procedure ControlUnqualifiedListed;
    /// <summary>Control: the qualified call is still listed.</summary>
    [Test] procedure ControlQualifiedListed;
    /// <summary>The qualified call is listed EXACTLY ONCE.</summary>
    [Test] procedure QualifiedListedExactlyOnce;
    /// <summary>No file:line:col is printed more than once.</summary>
    [Test] procedure NoPositionPrintedTwice;
    /// <summary>Positive control: the line with TWO real calls reports TWO rows.</summary>
    [Test] procedure PositiveControlTwoCallsTwoRows;
    /// <summary>Control: the store still holds BOTH refs at the qualified site.</summary>
    [Test] procedure ControlStoreHoldsBothRefs;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I + 1);
end;

procedure TDLT2eFindCallersNoDuplicateSitesTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('fcdup');
  var U: string:= TPath.Combine(FWork, 'uProbe.pas');
  TT2e.Put(U, '''
    unit uProbe;
    interface
    type
      TWorker = class
      public
        procedure Run;
        procedure Start;
      end;
    procedure Go;
    implementation
    procedure TWorker.Run;
    begin
    end;
    procedure TWorker.Start;
    begin
      Run;
    end;
    procedure Go;
    var
      A: TWorker;
      B: TWorker;
    begin
      A := TWorker.Create;
      B := TWorker.Create;
      A.Run;
      A.Run; B.Run;
    end;
    end.
    ''');
  TT2e.Put(TPath.Combine(FWork, 'App.dpr'), 'program App;' + sLineBreak + 'uses' + sLineBreak + '  uProbe in ''uProbe.pas'';' + sLineBreak + 'begin' + sLineBreak + 'end.' + sLineBreak);
  var Db: string:= TPath.Combine(FWork, '_D-RAG\App.sqlite');
  TDirectory.CreateDirectory(TPath.Combine(FWork, '_D-RAG'));
  TT2e.Eng(['index', '--project', TPath.Combine(FWork, 'App.dpr'), '--db', Db], FWork);
  var Src: TArray<string>:= TFile.ReadAllLines(U);
  var LnBare: Integer:= LineOf(Src, '  Run;');
  var LnQual: Integer:= LineOf(Src, '  A.Run;');
  var LnTwo: Integer:= LineOf(Src, 'A.Run; B.Run;');
  FO.Rec('FixtureLinesLocated', (LnBare > 0) and (LnQual > 0) and (LnTwo > 0) and (LnQual <> LnTwo), Format('bare=%d qualified=%d twocalls=%d', [LnBare, LnQual, LnTwo]));
  var Sites: TList<string>:= TList<string>.Create;
  try
    for var L: string in TT2e.Eng(['query', 'find-callers', '--name', 'Run', '--db', Db], FWork).Both.Split([#10]) do
    begin
      var M: TMatch:= TRegEx.Match(L, 'uProbe\.pas:(\d+):(\d+)');
      if M.Success then
        Sites.Add(M.Groups[1].Value + ':' + M.Groups[2].Value);
    end;
    var OnLine: TFunc<Integer, Integer>:=
      function(pN: Integer): Integer
      begin
        Result:= 0;
        for var S: string in Sites do
          if S.StartsWith(IntToStr(pN) + ':') then
            Inc(Result);
      end;
    FO.Rec('ControlUnqualifiedListed', OnLine(LnBare) >= 1, 'post-filter removed a genuine unqualified call');
    FO.Rec('ControlQualifiedListed', OnLine(LnQual) >= 1, 'post-filter removed a genuine qualified call');
    FO.Rec('QualifiedListedExactlyOnce', OnLine(LnQual) = 1, 'listed ' + IntToStr(OnLine(LnQual)) + ' time(s)');
    var Uniq: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      for var S: string in Sites do
        Uniq.AddOrSetValue(S, True);
      FO.Rec('NoPositionPrintedTwice', Sites.Count = Uniq.Count, Format('rows=%d unique=%d', [Sites.Count, Uniq.Count]));
    finally
      Uniq.Free;
    end;
    FO.Rec('PositiveControlTwoCallsTwoRows', OnLine(LnTwo) = 2, 'reported ' + IntToStr(OnLine(LnTwo)) + ' row(s)');
  finally
    Sites.Free;
  end;
  var Q: string:= TT2e.Eng(['sql', '--query', 'SELECT kind FROM refs WHERE name_text=''Run'' AND start_line=' + IntToStr(LnQual) + ' AND start_col=5', '--db', Db, '--json'], FWork).Both;
  var N: Integer:= TRegEx.Matches(Q, '"call"|"member-access"').Count;
  FO.Rec('ControlStoreHoldsBothRefs', N = 2, 'the refs table holds ' + IntToStr(N) + ' ref(s)');
end;

procedure TDLT2eFindCallersNoDuplicateSitesTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2eFindCallersNoDuplicateSitesTest.FixtureLinesLocated;
begin
  FO.Expect('FixtureLinesLocated');
end;

procedure TDLT2eFindCallersNoDuplicateSitesTest.ControlUnqualifiedListed;
begin
  FO.Expect('ControlUnqualifiedListed');
end;

procedure TDLT2eFindCallersNoDuplicateSitesTest.ControlQualifiedListed;
begin
  FO.Expect('ControlQualifiedListed');
end;

procedure TDLT2eFindCallersNoDuplicateSitesTest.QualifiedListedExactlyOnce;
begin
  FO.Expect('QualifiedListedExactlyOnce');
end;

procedure TDLT2eFindCallersNoDuplicateSitesTest.NoPositionPrintedTwice;
begin
  FO.Expect('NoPositionPrintedTwice');
end;

procedure TDLT2eFindCallersNoDuplicateSitesTest.PositiveControlTwoCallsTwoRows;
begin
  FO.Expect('PositiveControlTwoCallsTwoRows');
end;

procedure TDLT2eFindCallersNoDuplicateSitesTest.ControlStoreHoldsBothRefs;
begin
  FO.Expect('ControlStoreHoldsBothRefs');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2eFindCallersNoDuplicateSitesTest);

end.
