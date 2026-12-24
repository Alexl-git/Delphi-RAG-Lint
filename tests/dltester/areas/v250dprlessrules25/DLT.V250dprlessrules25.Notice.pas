unit DLT.V250dprlessrules25.Notice;

/// <summary>Lane DPRLESSRULES25 (2.5). A lint-all over an index that holds no program file (.dpr) cannot run the rules
/// that start at one (unit-used-by-no-unit, init-order-hazard, finalization-after-dependency); it SAYS so in one note naming
/// them (console, report, --json note row 'program-file-rules-not-run') instead of reporting nothing.
/// An index that holds a .dpr prints no such note and the rule runs.</summary>
/// <remarks>Fixtures in a scratch folder, indexed by the spawned engine (a folder index; `index --project App.dpr`), then
/// `lint-all --db --config`. Category v250dprlessrules25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The program-file-rules note on a folder index versus a project index.</summary>
  [TestFixture]
  [Category('v250dprlessrules25')]
  TDLTV250Dprlessrules25NoticeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes / lints the fixtures once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250Dprlessrules25Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4as1.Common,
  DLT.T4ds6.Common,
  DLT.T4fs1.Common;

const
  CUnit = 'Dpr25Orphan.pas';
  CApp = 'Dpr25App.dpr';
  RULE_ROW = 'program-file-rules-not-run';
  RULE_UNUSED = 'unit-used-by-no-unit';
  NOTE_WHY = 'no program file (.dpr) in this index';  { not the project-rules note's 'no program file recorded' }
  CONFIG_ALL = '{ "enabled": ["unit-used-by-no-unit", "init-order-hazard", "finalization-after-dependency"] }';

/// <summary>Whether a finding list holds a row of one rule.</summary>
/// <param name="pAll">The findings.</param>
/// <param name="pRule">Rule id.</param>
/// <returns>True when present.</returns>
function HasRule(const pAll: TArray<TTwinFind>; const pRule: string): Boolean;
begin
  Result:= Length(TT3.LinesOf(pAll, pRule)) > 0;
end;

/// <summary>The note row's message (the first row of the note rule), or ''.</summary>
/// <param name="pAll">The findings.</param>
/// <returns>The message text.</returns>
function NoteMessage(const pAll: TArray<TTwinFind>): string;
begin
  Result:= '';
  for var F: TTwinFind in pAll do
    if SameStr(F.Rule, RULE_ROW) then
      Exit(F.Msg);
end;

procedure TDLTV250Dprlessrules25NoticeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var UnitText: string:= TT4.Ln(['unit Dpr25Orphan;', '', 'interface', '', 'procedure Q;', '', 'implementation', '', 'procedure Q;', 'begin', 'end;', '', 'end.']);
  var AppText: string:= TT4.Ln(['program Dpr25App;', '', 'uses', '  Dpr25Orphan in ''Dpr25Orphan.pas'';', '', 'begin', 'end.']);

  // a: folder index, no .dpr
  var Fa: TC4Fx:= TC4Fx.Create('v250dprlessrules25a');
  try
    Fa.Put(CUnit, UnitText);
    Fa.Put('all.json', CONFIG_ALL);
    var DbA: string:= Fa.P('a.sqlite');
    TT46.IxMust(Fa, Fa.Work, DbA);
    var Txt: string:= TT3.Go(Fa, ['lint-all', '--db', DbA, '--config', Fa.P('all.json')]).StdOut;
    FRec.Add('a1 folder index: the console names unit-used-by-no-unit as NOT RUN', Txt.Contains('NOT RUN') and Txt.Contains(RULE_UNUSED), Txt);
    FRec.Add('a2 folder index: the note names the other two program-file rules too',
      Txt.Contains('init-order-hazard') and Txt.Contains('finalization-after-dependency'), Txt);
    FRec.Add('a3 folder index: the note says why (no program file)', Txt.Contains(NOTE_WHY), Txt);
    FRec.Add('a4 folder index: the summary line counts the rules not run', Txt.Contains('program-file rule(s) not run'), Txt);
    TT3.Go(Fa, ['lint-all', '--db', DbA, '--config', Fa.P('all.json'), '--json', '--notices-file', Fa.P('n.json')]);
    var Json: TArray<TTwinFind>:= TTwinKit.FindsOf(TFile.ReadAllText(Fa.P('n.json')));
    FRec.Add('a5 folder index --json: one program-file-rules-not-run row naming the rules',
      HasRule(Json, RULE_ROW) and NoteMessage(Json).Contains(RULE_UNUSED), NoteMessage(Json));
    var Narrow: string:= TT3.Go(Fa, ['lint-all', '--db', DbA, '--rule', 'unit-used-by-no-unit']).StdOut;
    FRec.Add('a6 --rule narrows the wanted set: only the asked rule is named',
      Narrow.Contains(RULE_UNUSED) and not Narrow.Contains('init-order-hazard'), Narrow);
    var Other: string:= TT3.Go(Fa, ['lint-all', '--db', DbA, '--rule', 'missing-doc']).StdOut;
    FRec.Add('a7 control: a run that wants none of them prints no program-file note', not Other.Contains(NOTE_WHY), Other);
  finally
    Fa.Free;
  end;

  // b: project index, .dpr indexed
  var Fb: TC4Fx:= TC4Fx.Create('v250dprlessrules25b');
  try
    Fb.Put(CUnit, UnitText);
    Fb.Put(CApp, AppText);
    Fb.Put('all.json', CONFIG_ALL);
    var DbB: string:= Fb.P('b.sqlite');
    var Ix: Integer:= TT3.Go(Fb, ['index', '--project', Fb.P(CApp), '--db', DbB]).ExitCode;
    var Txt: string:= TT3.Go(Fb, ['lint-all', '--db', DbB, '--config', Fb.P('all.json')]).StdOut;
    FRec.Add('b0 control: the project index built', Ix = 0, 'exit ' + IntToStr(Ix));
    FRec.Add('b1 project index: no program-file note', not Txt.Contains(NOTE_WHY) and not Txt.Contains('program-file rule(s) not run'), Txt);
    var Json: TArray<TTwinFind>:= TT3.Finds(Fb, ['lint-all', '--db', DbB, '--config', Fb.P('all.json'), '--notices-file', Fb.P('n.json')]);
    var Notes: TArray<TTwinFind>:= TTwinKit.FindsOf(TFile.ReadAllText(Fb.P('n.json')));
    FRec.Add('b2 project index --json: no program-file-rules-not-run row', not HasRule(Json, RULE_ROW) and not HasRule(Notes, RULE_ROW), '');
    FRec.Add('b3 positive control: unit-used-by-no-unit RUNS on the project index and fires on the unit only the .dpr lists',
      HasRule(Json, RULE_UNUSED), Txt);
  finally
    Fb.Free;
  end;
end;

procedure TDLTV250Dprlessrules25NoticeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250Dprlessrules25NoticeTest.V250Dprlessrules25Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250Dprlessrules25Check', ['a1 folder index: the console names unit-used-by-no-unit as NOT RUN',
    'a2 folder index: the note names the other two program-file rules too',
    'a3 folder index: the note says why (no program file)',
    'a4 folder index: the summary line counts the rules not run',
    'a5 folder index --json: one program-file-rules-not-run row naming the rules',
    'a6 --rule narrows the wanted set: only the asked rule is named',
    'a7 control: a run that wants none of them prints no program-file note',
    'b0 control: the project index built',
    'b1 project index: no program-file note',
    'b2 project index --json: no program-file-rules-not-run row',
    'b3 positive control: unit-used-by-no-unit RUNS on the project index and fires on the unit only the .dpr lists']);
  TDUnitX.RegisterTestFixture(TDLTV250Dprlessrules25NoticeTest);

end.
