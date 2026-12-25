unit DLT.T4ds6.V152Rtti5;

/// <summary>Twin of run_v152_RTTI5.ps1: rtti-unavailable sub-kind anonymous-field-type -- exactly the lines tagged EXPECT carry one warning finding (message starts "anonymous-field-type:"), the rule ships ON without a config (catalogue since 1.67, really run unasked since 2.7), and the project path (lint-all --rule / --enable / plain) agrees.</summary>
/// <remarks>All 10 checks (1:1). Fixture tests\lint\rtti-unavailable.pas and its config, linted in place with the repository root as the working directory (as the runner's Set-Location); RUN 4 indexes a one-unit copy into a scratch DB. Hermetic engine (no machine drag-lint.json), as the runner's Get-HermeticEngine. Spawned engine, stdout only. Category t4ds6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_RTTI5.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds6')]
  TDLT4ds6V152Rtti5Test = class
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
    procedure T1V152Rtti5Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  CRule = 'rtti-unavailable';
  CExpects = 9;

/// <summary>The sorted "line kind severity" keys of the findings of the rule.</summary>
function KeysOf(const pAll: TArray<TTwinFind>): string;
begin
  var L: TStringList:= TStringList.Create;
  try
    for var F: TTwinFind in pAll do
      if F.Rule = CRule then
        L.Add(Format('%d %s %s', [F.Line, F.Msg.Split([':'])[0], F.Severity]));
    L.Sort;
    L.Delimiter:= '|';
    L.StrictDelimiter:= True;
    Result:= L.DelimitedText;
  finally
    L.Free;
  end;
end;

/// <summary>Number of findings of the rule.</summary>
function RuleCount(const pAll: TArray<TTwinFind>): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if F.Rule = CRule then
      Inc(Result);
end;

procedure TDLT4ds6V152Rtti5Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds6rtti5');
  try
    Fx.Cwd:= TDLPaths.RepoRoot;
    var Fixture: string:= TDLPaths.Repo('tests\lint\rtti-unavailable.pas');
    var Cfg: string:= TDLPaths.Repo('tests\lint\rtti-unavailable.config.json');
    var Lines: TArray<string>:= TFile.ReadAllLines(Fixture);
    var Want: TStringList:= TStringList.Create;
    try
      for var I: Integer:= 0 to High(Lines) do
        if C4Rx(Lines[I], '//\s*EXPECT') then
        begin
          var N: Integer:= I + 1;
          while not Lines[N - 1].Contains(':') do
            Dec(N);
          Want.Add(Format('%d anonymous-field-type warning', [N]));
        end;
      Want.Sort;
      Want.Delimiter:= '|';
      Want.StrictDelimiter:= True;
      var W: string:= Want.DelimitedText;
      FRec.Add('CONTROL the fixture names expectations', Want.Count = CExpects, IntToStr(Want.Count) + ' EXPECT');
      var R1: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Fixture, '--config', Cfg], True);
      FRec.Add('RUN 1 exactly the EXPECT lines fire, with sub-kind and severity', KeysOf(R1) = W, 'got [' + KeysOf(R1) + '] want [' + W + ']');
      var Named: Integer:= 0;
      for var F: TTwinFind in R1 do
        if (F.Rule = CRule) and F.Msg.Contains('FBad') and F.Msg.Contains('named type') then
          Inc(Named);
      FRec.Add('RUN 1 the message names the field and the named-type fix', Named = 1, 'n=' + IntToStr(Named));
      var PubOpen: Integer:= 0;
      var PubLead: Integer:= 0;
      for var F: TTwinFind in R1 do
        if F.Rule = CRule then
        begin
          if F.Msg.StartsWith('anonymous-field-type: public field FOpen ') then Inc(PubOpen);
          if F.Msg.StartsWith('anonymous-field-type: public field FLead ') and F.Msg.Contains('no visibility section') then Inc(PubLead);
        end;
      FRec.Add('RUN 1 a public field and a section-less lead field say public (1.68 G-68)', (PubOpen = 1) and (PubLead = 1), Format('open=%d lead=%d', [PubOpen, PubLead]));
      var R2: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Fixture], True);
      FRec.Add('RUN 2 no config: the rule ships ON', KeysOf(R2) = W, IntToStr(RuleCount(R2)) + ' finding(s)');
      var R3: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Fixture, '--rule', CRule], True);
      FRec.Add('RUN 3 --rule: the same lines', KeysOf(R3) = W, 'got ' + IntToStr(RuleCount(R3)));
      var Txt: string:= TFile.ReadAllText(Fixture, TEncoding.ASCII).Replace('unit rtti-unavailable;', 'unit uRttiAnon;');
      Fx.Put('src\uRttiAnon.pas', Txt);
      var Db: string:= Fx.P('rtti5.sqlite');
      FRec.Add('RUN 4 index exits 0', TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db], True).ExitCode = 0, 'index exit');
      var R4: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--library-db', 'none', '--rule', CRule, '--format', 'json'], True);
      FRec.Add('RUN 4 lint-all --rule: the same lines', KeysOf(R4) = W, 'got ' + IntToStr(RuleCount(R4)));
      var R5: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--library-db', 'none', '--enable', CRule, '--format', 'json'], True);
      FRec.Add('RUN 4 lint-all --enable: the same lines', KeysOf(R5) = W, 'got ' + IntToStr(RuleCount(R5)));
      var R6: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--library-db', 'none', '--format', 'json'], True);
      FRec.Add('RUN 4 plain lint-all: the same lines', KeysOf(R6) = W, IntToStr(RuleCount(R6)) + ' finding(s)');
    finally
      Want.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds6V152Rtti5Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds6V152Rtti5Test.T1V152Rtti5Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V152Rtti5Check', ['CONTROL the fixture names expectations',
    'RUN 1 exactly the EXPECT lines fire, with sub-kind and severity',
    'RUN 1 the message names the field and the named-type fix',
    'RUN 1 a public field and a section-less lead field say public (1.68 G-68)',
    'RUN 2 no config: the rule ships ON',
    'RUN 3 --rule: the same lines',
    'RUN 4 index exits 0',
    'RUN 4 lint-all --rule: the same lines',
    'RUN 4 lint-all --enable: the same lines',
    'RUN 4 plain lint-all: the same lines']);
  TDUnitX.RegisterTestFixture(TDLT4ds6V152Rtti5Test);

end.
