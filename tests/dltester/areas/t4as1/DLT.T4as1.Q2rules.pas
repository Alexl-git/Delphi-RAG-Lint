unit DLT.T4as1.Q2rules;
// positive-control: speculative-generality
// positive-control: data-clump

/// <summary>Twin of run_q2rules.ps1 (v162 Q2RULES): the data-clump (G-58) and speculative-generality (G-59) project rules fire on exactly the `// EXPECT` lines of their positive fixtures, stay silent on the negative ones, honour --rule / --enable / the default, and lint-all prints the G-52 estimated-repair-time line.</summary>
/// <remarks>Same 22 checks as the runner (4 index exits; per rule CONTROL, RUN 1, severity, RUN 2, RUN 3, RUN 4 = 12; 2 MSG; RUN 5 x2, RUN 6, RUN 7 -> 22 tests). The fixtures are read in place from tests\lint-project\q2rules (copied to a scratch folder before indexing, as the runner does); the engine is the HERMETIC copy, SPAWNED. Category t4as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_q2rules.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as1')]
  TDLT4as1Q2rulesTest = class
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
    procedure T1Q2rulesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T4as1.Common;

const
  CFixDir = 'tests\lint-project\q2rules';
  CRules: array[0..1] of string = ('data-clump', 'speculative-generality');
  CPosFiles: array[0..1] of string = ('uClumpPos.pas', 'uSpecPos.pas');
  CMinutesClump = '~15 min over 1 finding\(s\)';
  CMinutesSpec = '~20 min over 2 finding\(s\)';

function Q2Lines(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13#10, #10).Split([#10]);
end;

function Q2Join(const pList: TArray<string>; const pSep: string): string;
begin
  Result:= string.Join(pSep, pList);
end;

function Findings(pFx: TC4Fx; const pDb, pRule: string; const pExtra: array of string): TArray<TTwinFind>;
begin
  var A: TArray<string>:= ['lint-all', '--db', pDb, '--library-db', 'none'];
  for var S: string in pExtra do
    A:= A + [S];
  A:= A + ['--format', 'json'];
  var Out: string:= TT4.Go(pFx, A, True).StdOut;
  var B: Integer:= Out.IndexOf('[');
  Result:= nil;
  if B >= 0 then
    for var F: TTwinFind in TTwinKit.FindsOf(Out.Substring(B)) do
      if F.Rule = pRule then
        Result:= Result + [F];
end;

function SortedLines(const pFinds: TArray<TTwinFind>): string;
begin
  var L: TList<Integer>:= TList<Integer>.Create;
  try
    for var F: TTwinFind in pFinds do
      L.Add(F.Line);
    L.Sort;
    Result:= '';
    for var N: Integer in L do
      Result:= (if Result = '' then IntToStr(N) else Result + ',' + IntToStr(N));
  finally
    L.Free;
  end;
end;

function ExpectedLines(const pFile, pRule: string): TArray<Integer>;
begin
  Result:= nil;
  var Lines: TArray<string>:= TFile.ReadAllLines(pFile);
  for var I: Integer:= 0 to High(Lines) do
    if TRegEx.IsMatch(Lines[I], '//\s*EXPECT\s+' + TRegEx.Escape(pRule) + '\b') then
      Result:= Result + [I + 1];
end;

function IntsText(const pList: TArray<Integer>): string;
begin
  Result:= '';
  for var N: Integer in pList do
    Result:= (if Result = '' then IntToStr(N) else Result + ',' + IntToStr(N));
end;

function IndexFixture(pFx: TC4Fx; pRec: TC4Rec; const pName: string; const pFiles: array of string): string;
begin
  for var F: string in pFiles do
    pFx.Put(pName + '\' + F, TFile.ReadAllText(TDLPaths.Repo(CFixDir + '\' + F), TEncoding.ASCII));
  Result:= pFx.P(pName + '.sqlite');
  var R: TDLProcResult:= TT4.Go(pFx, ['index', pFx.P(pName), '--db', Result], True);
  pRec.Add('index ' + pName + ' exits 0', R.ExitCode = 0);
end;

function RepairLines(pFx: TC4Fx; const pDb, pRule: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in Q2Lines(TT4.Go(pFx, ['lint-all', '--db', pDb, '--library-db', 'none', '--rule', pRule], True).Both) do
    if L.Contains('estimated repair time') then
      Result:= Result + [L];
end;

procedure TDLT4as1Q2rulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as1q2rules');
  try
    var Pos: array[0..1] of string;
    var Neg: array[0..1] of string;
    Pos[0]:= IndexFixture(Fx, FRec, 'clumppos', ['uClumpPos.pas']);
    Neg[0]:= IndexFixture(Fx, FRec, 'clumpneg', ['uClumpNeg.pas', 'uClumpMandated.pas']);
    Pos[1]:= IndexFixture(Fx, FRec, 'specpos', ['uSpecPos.pas']);
    Neg[1]:= IndexFixture(Fx, FRec, 'specneg', ['uSpecNeg.pas']);
    for var I: Integer:= 0 to High(CRules) do
    begin
      var Rule: string:= CRules[I];
      var Want: TArray<Integer>:= ExpectedLines(TDLPaths.Repo(CFixDir + '\' + CPosFiles[I]), Rule);
      var WantText: string:= IntsText(Want);
      var WantSorted: string:= '';
      var WL: TList<Integer>:= TList<Integer>.Create;
      try
        WL.AddRange(Want);
        WL.Sort;
        for var N: Integer in WL do
          WantSorted:= (if WantSorted = '' then IntToStr(N) else WantSorted + ',' + IntToStr(N));
      finally
        WL.Free;
      end;
      FRec.Add('CONTROL [' + Rule + '] the positive fixture names its expectations', Length(Want) >= 1, IntToStr(Length(Want)) + ' EXPECT line(s)');
      var Hits: TArray<TTwinFind>:= Findings(Fx, Pos[I], Rule, ['--rule', Rule]);
      var Got: string:= SortedLines(Hits);
      FRec.Add('RUN 1 [' + Rule + '] exactly the EXPECT lines fire (positive control)', Got = WantSorted, 'got [' + Got + '] want [' + WantText + ']');
      var NotHint: Integer:= 0;
      for var F: TTwinFind in Hits do
        if F.Severity <> 'hint' then
          Inc(NotHint);
      FRec.Add('RUN 1 [' + Rule + '] severity is hint', NotHint = 0);
      var Off: TArray<TTwinFind>:= Findings(Fx, Pos[I], Rule, []);
      FRec.Add('RUN 2 [' + Rule + '] plain lint-all: the rule ships OFF', Length(Off) = 0, IntToStr(Length(Off)) + ' finding(s)');
      var On: TArray<TTwinFind>:= Findings(Fx, Pos[I], Rule, ['--enable', Rule]);
      FRec.Add('RUN 3 [' + Rule + '] --enable turns it on (same lines as --rule)', (Length(On) = Length(Hits)) and (Length(On) >= 1), IntToStr(Length(On)) + ' vs ' + IntToStr(Length(Hits)));
      var NegF: TArray<TTwinFind>:= Findings(Fx, Neg[I], Rule, ['--rule', Rule]);
      FRec.Add('RUN 4 [' + Rule + '] the negative fixture stays silent', Length(NegF) = 0, IntToStr(Length(NegF)) + ' finding(s)');
    end;

    var Clump: TArray<TTwinFind>:= Findings(Fx, Pos[0], 'data-clump', ['--rule', 'data-clump']);
    FRec.Add('MSG data-clump names the three parameters and the routines', (Length(Clump) = 1) and Clump[0].Msg.Contains('pleft: integer') and Clump[0].Msg.Contains('ptop: integer') and  // dl:ok boolean-expression-complexity@e3f4 -- REVIEWED 2026-12-06 DTEST4A: one check of the runner transcribed as one expression
      Clump[0].Msg.Contains('pwidth: integer') and Clump[0].Msg.Contains('BetaBox') and Clump[0].Msg.Contains('GammaBox'), (if Length(Clump) > 0 then Clump[0].Msg else 'no finding'));
    var Spec: TArray<TTwinFind>:= Findings(Fx, Pos[1], 'speculative-generality', ['--rule', 'speculative-generality']);
    var One: Integer:= 0;
    var Lonely: Integer:= 0;
    for var F: TTwinFind in Spec do
    begin
      if F.Msg.Contains('IOnlyOne') and F.Msg.Contains('TOnlyOne') then
        Inc(One);
      if F.Msg.Contains('TLonelyBase') and F.Msg.Contains('TLonelyHeir') then
        Inc(Lonely);
    end;
    FRec.Add('MSG speculative-generality names the single heir of both kinds', (One = 1) and (Lonely = 1));

    var Line: TArray<string>:= RepairLines(Fx, Pos[0], 'data-clump');
    FRec.Add('RUN 5 data-clump: one estimated-repair-time line, ~15 min over 1 finding(s)', (Length(Line) = 1) and TRegEx.IsMatch(Line[0], CMinutesClump), Q2Join(Line, ' | '));
    FRec.Add('RUN 5 the line is worded as an estimate, not a measurement', (Length(Line) = 1) and Line[0].Contains('ESTIMATES, not a measurement'));
    FRec.Add('RUN 6 no finding, no repair-time line', Length(RepairLines(Fx, Neg[0], 'data-clump')) = 0);
    var LineSpec: TArray<string>:= RepairLines(Fx, Pos[1], 'speculative-generality');
    FRec.Add('RUN 7 speculative-generality: 2 findings x 10 min = ~20 min', (Length(LineSpec) = 1) and TRegEx.IsMatch(LineSpec[0], CMinutesSpec), Q2Join(LineSpec, ' | '));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as1Q2rulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as1Q2rulesTest.T1Q2rulesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var Ids: TArray<string>:= ['index clumppos exits 0', 'index clumpneg exits 0', 'index specpos exits 0', 'index specneg exits 0'];
  for var R: string in CRules do
  begin
    Ids:= Ids + ['CONTROL [' + R + '] the positive fixture names its expectations', 'RUN 1 [' + R + '] exactly the EXPECT lines fire (positive control)', 'RUN 1 [' + R + '] severity is hint'];
    Ids:= Ids + ['RUN 2 [' + R + '] plain lint-all: the rule ships OFF'];
    Ids:= Ids + ['RUN 3 [' + R + '] --enable turns it on (same lines as --rule)', 'RUN 4 [' + R + '] the negative fixture stays silent'];
  end;
  Ids:= Ids + ['MSG data-clump names the three parameters and the routines', 'MSG speculative-generality names the single heir of both kinds', 'RUN 5 data-clump: one estimated-repair-time line, ~15 min over 1 finding(s)',
    'RUN 5 the line is worded as an estimate, not a measurement', 'RUN 6 no finding, no repair-time line', 'RUN 7 speculative-generality: 2 findings x 10 min = ~20 min'];
  TC4Registry.Add('T1Q2rulesCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4as1Q2rulesTest);

end.
