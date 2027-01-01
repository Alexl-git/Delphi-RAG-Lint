unit DLT.T4fs9.V152BkXproj;

/// <summary>Twin of run_v152_BK-XPROJ.ps1 (lane v152 BK-XPROJ, backlog B16, B19 + FPM member-could-be-private): unused-global and member-could-be-private judged ONE project at a time must still find a peer project that also compiles and uses the unit (a DB COPY beside --db: copy mode; a DB in its _D-RAG folder with the .groupproj listing the peers: groupproj mode; without the groupproj the false positive returns), and lint-all --project keeps the project-COMPOSITION findings (used-unit-not-resolvable) of a unit listed from outside the project roots while other rules stay scoped to the roots.</summary>
/// <remarks>Twin of run_v152_BK-XPROJ.ps1. 12 checks, 1:1 with the runner (U1-U5, M1-M3, B0-B3). The fixture tests\lint\xproj (App1, App2, Outside, Group.groupproj) is copied into a scratch folder, five scratch DBs are indexed there (solo, two copies, two _D-RAG DBs) and every lint-all is a spawn of the hermetic engine copy with --json; only stdout is read (the runner's 2&gt;$null). The Group.groupproj is moved away for U5 and back, as the runner does. No real database. Category t4fs9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-XPROJ.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs9')]
  TDLT4fs9V152BkXprojTest = class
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
    procedure T1V152BkXprojCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common;

type
  /// <summary>One lint-all finding of the --json array.</summary>
  TFinding = record
    Rule: string;
    Msg: string;
    FilePath: string;
  end;

function Hits(const pF: TArray<TFinding>; const pRule, pWord: string): Integer;
begin
  Result:= 0;
  for var F: TFinding in pF do
    if (F.Rule = pRule) and TRegEx.IsMatch(F.Msg, '\b' + pWord + '\b') then
      Inc(Result);
end;

function RuleList(const pF: TArray<TFinding>): string;
begin
  Result:= '';
  for var F: TFinding in pF do
    Result:= Result + (if Result = '' then '' else ',') + F.Rule;
end;

procedure TDLT4fs9V152BkXprojTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs9-xproj');
  try
    { the names stand in the interface part (2.18) }
    Fx.Put('drag-lint-lint.json', '{"params":{"unused-global":{"sections":"all"}}}');
    Fx.CopyFixture('tests\lint\xproj');
    var P1: string:= Fx.P('App1\App1.dproj');
    var P2: string:= Fx.P('App2\App2.dproj');
    { used-unit-not-resolvable judges only beside a library index (2.8): one unit is enough to know that UOut is not there }
    var LibDb: string:= Fx.P('lib.sqlite');
    Fx.Put('lib\Rtl.pas', 'unit Rtl;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    Assert.AreEqual(0, TT3.Go(Fx, ['index', Fx.P('lib'), '--db', LibDb], True).ExitCode, 'library index');
    var Lint: TFunc<string, TArray<string>, TArray<TFinding>>:= function(pDb: string; pExtra: TArray<string>): TArray<TFinding>
      begin
        var A: TArray<string>:= ['lint-all', '--db', pDb, '--project', P1, '--library-db', LibDb, '--json', '--no-stand-down'];
        A:= A + pExtra;
        var Raw: string:= TT3.Go(Fx, A, True).StdOut;
        Result:= nil;
        var J: TJSONValue:= TJSONObject.ParseJSONValue(Raw);
        try
          if J is TJSONArray then
            for var E: TJSONValue in TJSONArray(J) do
            begin
              var F: TFinding;
              F.Rule:= '';
              F.Msg:= '';
              F.FilePath:= '';
              E.TryGetValue<string>('rule', F.Rule);
              E.TryGetValue<string>('message', F.Msg);
              E.TryGetValue<string>('file_path', F.FilePath);
              Result:= Result + [F];
            end;
        finally
          J.Free;
        end;
      end;
    var Index: TProc<string, string>:= procedure(pProj, pDb: string)
      begin
        TDirectory.CreateDirectory(TPath.GetDirectoryName(pDb));
        var R: TDLProcResult:= TT3.Go(Fx, ['index', '--project', pProj, '--db', pDb], True);
        Assert.AreEqual(0, R.ExitCode, 'index failed: ' + pProj + ' ' + R.Both);
      end;
    var Solo: string:= Fx.P('solo\App1.sqlite');
    var Copy1: string:= Fx.P('copies\App1.sqlite');
    var Copy2: string:= Fx.P('copies\App2.sqlite');
    var Real1: string:= Fx.P('App1\_D-RAG\App1.sqlite');
    var Real2: string:= Fx.P('App2\_D-RAG\App2.sqlite');
    Index(P1, Solo);
    Index(P1, Copy1);
    Index(P2, Copy2);
    Index(P1, Real1);
    Index(P2, Real2);

    const UG = 'unused-global';
    const MP = 'member-could-be-private';
    var S: TArray<TFinding>:= Lint(Solo, [ '--rule', UG]);
    FRec.Add('U1 alone: UsedOnlyByApp2 + UsedNowhere fire, UsedByApp1 silent', (Hits(S, UG, 'UsedOnlyByApp2') = 1) and (Hits(S, UG, 'UsedNowhere') = 1) and (Hits(S, UG, 'UsedByApp1') = 0), 'n=' + IntToStr(Length(S)));
    var C: TArray<TFinding>:= Lint(Copy1, ['--rule', UG]);
    FRec.Add('U2 copy mode: UsedOnlyByApp2 silent (App2 copy beside --db uses it)', Hits(C, UG, 'UsedOnlyByApp2') = 0, 'hits=' + IntToStr(Hits(C, UG, 'UsedOnlyByApp2')));
    FRec.Add('U3 copy mode: UsedNowhere still fires', Hits(C, UG, 'UsedNowhere') = 1, 'hits=' + IntToStr(Hits(C, UG, 'UsedNowhere')));
    var G: TArray<TFinding>:= Lint(Real1, ['--rule', UG]);
    FRec.Add('U4 _D-RAG + groupproj: UsedOnlyByApp2 silent, UsedNowhere fires', (Hits(G, UG, 'UsedOnlyByApp2') = 0) and (Hits(G, UG, 'UsedNowhere') = 1),
      'only=' + IntToStr(Hits(G, UG, 'UsedOnlyByApp2')) + ' nowhere=' + IntToStr(Hits(G, UG, 'UsedNowhere')));

    var SM: TArray<TFinding>:= Lint(Solo, ['--rule', MP]);
    FRec.Add('M1 alone: member-could-be-private fires WriteChunk + OnlyLocal', (Hits(SM, MP, 'WriteChunk') = 1) and (Hits(SM, MP, 'OnlyLocal') = 1), 'n=' + IntToStr(Length(SM)));
    var CM: TArray<TFinding>:= Lint(Copy1, ['--rule', MP]);
    FRec.Add('M2 copy mode: WriteChunk silent, OnlyLocal fires', (Hits(CM, MP, 'WriteChunk') = 0) and (Hits(CM, MP, 'OnlyLocal') = 1),
      'wc=' + IntToStr(Hits(CM, MP, 'WriteChunk')) + ' ol=' + IntToStr(Hits(CM, MP, 'OnlyLocal')));  // dl:ok duplicate-code@aa20 -- REVIEWED 2026-12-09 DTEST4F: per-check detail strings of the runner repeated by design (1:1 with the runner lines)
    var GM: TArray<TFinding>:= Lint(Real1, ['--rule', MP]);
    FRec.Add('M3 _D-RAG + groupproj: WriteChunk silent, OnlyLocal fires', (Hits(GM, MP, 'WriteChunk') = 0) and (Hits(GM, MP, 'OnlyLocal') = 1),
      'wc=' + IntToStr(Hits(GM, MP, 'WriteChunk')) + ' ol=' + IntToStr(Hits(GM, MP, 'OnlyLocal')));

    TFile.Move(Fx.P('Group.groupproj'), Fx.P('Group.groupproj.off'));
    var NG: TArray<TFinding>:= Lint(Real1, ['--rule', UG]);
    FRec.Add('U5 _D-RAG WITHOUT groupproj: UsedOnlyByApp2 fires again', Hits(NG, UG, 'UsedOnlyByApp2') = 1, 'hits=' + IntToStr(Hits(NG, UG, 'UsedOnlyByApp2')));
    TFile.Move(Fx.P('Group.groupproj.off'), Fx.P('Group.groupproj'));

    // 1.54 OWNFILTER: an undeclared default skips nothing that is not marked as third-party, so App1 declares its root
    Fx.Put('App1\_D-RAG\drag-lint-project.json', '{ "ownRoots": ["."] }');
    const UR = 'used-unit-not-resolvable';
    var OnOut: TFunc<TArray<TFinding>, TArray<TFinding>>:= function(pFs: TArray<TFinding>): TArray<TFinding>
      begin
        Result:= nil;
        for var F: TFinding in pFs do
          if TRegEx.IsMatch(F.FilePath, 'UOut\.pas$') then
            Result:= Result + [F];
      end;
    var TP: TArray<TFinding>:= Lint(Solo, ['--lint-third-party']);
    var TpOut: TArray<TFinding>:= OnOut(TP);
    var TpUr: Integer:= 0;
    var TpOther: Integer:= 0;
    for var F: TFinding in TpOut do
      if F.Rule = UR then
        Inc(TpUr)
      else
        Inc(TpOther);
    FRec.Add('B0 --lint-third-party: used-unit-not-resolvable reports UOut', TpUr >= 1, 'rules=' + RuleList(TpOut));
    var D: TArray<TFinding>:= Lint(Solo, []);
    var DOut: TArray<TFinding>:= OnOut(D);
    var Kept: TArray<TFinding>:= nil;
    var Leak: Integer:= 0;
    var LeakRules: string:= '';
    for var F: TFinding in DOut do
    begin
      if F.Rule = UR then
        Kept:= Kept + [F];
      if IndexStr(F.Rule, [UR, 'unit-not-in-dpr', 'unit-used-by-no-unit', 'ancestor-not-in-project', 'unit-not-in-library', 'dependent-project-not-recompiled']) < 0 then
      begin
        Inc(Leak);
        LeakRules:= LeakRules + (if LeakRules = '' then '' else ',') + F.Rule;
      end;
    end;
    FRec.Add('B1 default --project run keeps used-unit-not-resolvable on UOut (outside the roots)', Length(Kept) >= 1, 'rules=' + RuleList(DOut));
    FRec.Add('B2 no non-composition finding on UOut leaks (and --lint-third-party has some)', (Leak = 0) and (TpOther >= 1), 'leak=' + LeakRules + ' tpOther=' + IntToStr(TpOther));
    var Named: Boolean:= False;
    for var F: TFinding in Kept do
      if TRegEx.IsMatch(F.Msg, 'outside the project roots') then
        Named:= True;
    FRec.Add('B3 the kept message names the project roots', Named, 'msg=' + (if Length(Kept) > 0 then Kept[0].Msg else ''));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs9V152BkXprojTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs9V152BkXprojTest.T1V152BkXprojCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V152BkXprojCheck', ['U1 alone: UsedOnlyByApp2 + UsedNowhere fire, UsedByApp1 silent', 'U2 copy mode: UsedOnlyByApp2 silent (App2 copy beside --db uses it)',
    'U3 copy mode: UsedNowhere still fires', 'U4 _D-RAG + groupproj: UsedOnlyByApp2 silent, UsedNowhere fires', 'M1 alone: member-could-be-private fires WriteChunk + OnlyLocal',
    'M2 copy mode: WriteChunk silent, OnlyLocal fires', 'M3 _D-RAG + groupproj: WriteChunk silent, OnlyLocal fires', 'U5 _D-RAG WITHOUT groupproj: UsedOnlyByApp2 fires again',
    'B0 --lint-third-party: used-unit-not-resolvable reports UOut', 'B1 default --project run keeps used-unit-not-resolvable on UOut (outside the roots)',
    'B2 no non-composition finding on UOut leaks (and --lint-third-party has some)', 'B3 the kept message names the project roots']);
  TDUnitX.RegisterTestFixture(TDLT4fs9V152BkXprojTest);

end.
