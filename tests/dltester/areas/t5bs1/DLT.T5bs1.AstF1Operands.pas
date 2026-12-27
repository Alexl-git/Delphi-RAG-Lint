unit DLT.T5bs1.AstF1Operands;

/// <summary>Twin of tests\lint-project\ast-f1-operands\run_ast_f1_operands.ps1: the type-aware AST rules use index fact F1 (ref_types): per rule exactly the TRIGGER lines fire with the index, none of them without the table or without an index, the TODAY-FLOAT line fires in all three runs; concat-in-loop, dataset-open-without-close, interface-object-mixing and mutable-global-variable add their facts-vs-today lines.</summary>
/// <remarks>Every Check of the runner is one test (ids = its names, built from the rule names by the same strings; 8 rules x 4-5, 3 TODAY, 3 + 4 + 3 + 3 + the 2 DB checks = 56 tests). The fixture is copied to a scratch folder; the runner's DlSqlite DROP TABLE / UPDATE become FireDAC statements on DB copies (TT5.Exec). Spawned engine. Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_ast_f1_operands.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1AstF1OperandsTest = class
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
    procedure T1AstF1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common;

const
  RULES: array[0..7] of string = ('float-equality-comparison', 'length-zero-compare', 'freeandnil-on-interface', 'win64-pointer-cast', 'nativeint-truncation', 'lossy-cast', 'string-equality-comparison', 'exhaustive-enum-case');
  TAGS: array[0..7] of string = ('FLOAT', 'LENZ', 'FANI', 'W64', 'NINT', 'LOSSY', 'STREQ', 'ENUM');
  RUN_NAMES: array[0..2] of string = ('with the table', 'without the table', 'without an index');
  ENABLE = 'lossy-cast,string-equality-comparison,exhaustive-enum-case,interface-object-mixing,mutable-global-variable';

/// <summary>Marker lines "// PREFIX-[A-Z0-9-]+" of a fixture text, ascending.</summary>
function Markers(const pText, pPrefix: string): TArray<Integer>;
begin
  Result:= TT5.Marks(pText, '// ' + pPrefix + '-[A-Z0-9-]+');
end;

/// <summary>The ids of the checks, in the runner's order (also used to register the test cases).</summary>
function AllIds: TArray<string>;
begin
  Result:= ['the control DB really has no ref_types', 'the fixture DB has the ref_types table'];
  for var I: Integer:= 0 to High(RULES) do
  begin
    Result:= Result + [RULES[I] + ' fires on exactly the TRIGGER-' + TAGS[I] + ' lines', RULES[I] + ' has a trigger and a control in the fixture',
      'no ref_types table: ' + RULES[I] + ' answers no TRIGGER line'];
    if RULES[I] <> 'string-equality-comparison' then
      Result:= Result + ['no index: ' + RULES[I] + ' answers no TRIGGER line'];
  end;
  for var N: string in RUN_NAMES do
    Result:= Result + ['today''s logic stands ' + N + ': TODAY-FLOAT still fires'];
  Result:= Result + ['concat-in-loop with the table: only the TRIGGER-CONCAT lines remain', 'concat-in-loop has a trigger and a control in the fixture',
    'concat-in-loop without the table: today, the CONTROL-CONCAT lines are reported too',
    'dataset-open with the table: only the TRIGGER-DSOPEN lines', 'dataset-open has a trigger and a control in the fixture',
    'dataset-open without the table: today, the CONTROL lines are reported too', 'dataset-open without an index: today, the CONTROL lines are reported too',
    'interface-object-mixing with the table: only the TRIGGER-MIX line', 'interface-object-mixing has a trigger and a control in the fixture',
    'interface-object-mixing without the table: today, the CONTROL line is reported too',
    'mutable-global-variable with the index: only the TRIGGER-GLOB lines', 'mutable-global-variable has a trigger and a control in the fixture',
    'mutable-global-variable with no section attribution (enclosing_symbol_id NULL): today, the CONTROL line is reported too'];
end;

procedure TDLT5bs1AstF1OperandsTest.SetupFixture;  // dl:ok duplicate-code@4850 -- REVIEWED 2026-12-07 LINT168: twin of a runner script: the repeated block is the runner check shape transcribed 1:1, extracting it would break the map to the runner and couple unrelated twins
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs1astf1');
  try
    TT5.Stage(Fx, 'tests\lint-project\ast-f1-operands', 'src');
    var Host: string:= Fx.Text('src\uAfHost.pas');
    var Db: string:= Fx.P('af.sqlite');
    var Old: string:= Fx.P('old.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    TFile.Copy(Db, Old, True);
    TT5.Exec(Old, 'DROP TABLE ref_types');
    var Gone: string:= TT3.Go(Fx, ['sql', '--db', Old, '--query', 'SELECT name FROM sqlite_master WHERE name = ''ref_types'''], False).Both;
    FRec.Add('the control DB really has no ref_types', C4Rx(Gone, '\b0 row'), Gone);
    var Have: string:= TT3.Go(Fx, ['sql', '--db', Db, '--query', 'SELECT name FROM sqlite_master WHERE name = ''ref_types'''], False).Both;
    FRec.Add('the fixture DB has the ref_types table', C4Rx(Have, '\b1 row'), Have);
    var On: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--enable', ENABLE]);
    var Off: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Old, '--enable', ENABLE]);
    var Nod: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Fx.P('src\uAfHost.pas'), '--enable', ENABLE]);
    for var I: Integer:= 0 to High(RULES) do
    begin
      var R: string:= RULES[I];
      var Tag: string:= TAGS[I];
      var Today: TArray<Integer>:= Markers(Host, 'TODAY-' + Tag);
      var Got: TArray<Integer>:= nil;
      for var L: Integer in TT5.LinesOf(On, R, 'uAfHost') do
        if not TT5.Has(Today, L) then
          Got:= Got + [L];
      var Want: TArray<Integer>:= Markers(Host, 'TRIGGER-' + Tag);
      FRec.Add(R + ' fires on exactly the TRIGGER-' + Tag + ' lines', TT5.Same(Got, Want), 'got [' + TT5.J(Got) + '] want [' + TT5.J(Want) + ']');
      FRec.Add(R + ' has a trigger and a control in the fixture', (Length(Want) > 0) and (Length(Markers(Host, 'CONTROL-' + Tag)) > 0));
      var GotOld: TArray<Integer>:= TT5.LinesOf(Off, R, 'uAfHost');
      var Leak: Integer:= 0;
      for var L: Integer in GotOld do
        if TT5.Has(Want, L) then
          Inc(Leak);
      FRec.Add('no ref_types table: ' + R + ' answers no TRIGGER line', Leak = 0, 'got [' + TT5.J(GotOld) + ']');
      if R <> 'string-equality-comparison' then
      begin
        var GotNod: TArray<Integer>:= TT5.LinesOf(Nod, R, 'uAfHost');
        Leak:= 0;
        for var L: Integer in GotNod do
          if TT5.Has(Want, L) then
            Inc(Leak);
        FRec.Add('no index: ' + R + ' answers no TRIGGER line', Leak = 0, 'got [' + TT5.J(GotNod) + ']');
      end;
    end;
    var TodayF: TArray<Integer>:= Markers(Host, 'TODAY-FLOAT');
    var Runs: array[0..2] of TArray<TTwinFind>;
    Runs[0]:= On;
    Runs[1]:= Off;
    Runs[2]:= Nod;
    for var K: Integer:= 0 to 2 do
    begin
      var G: TArray<Integer>:= TT5.LinesOf(Runs[K], 'float-equality-comparison', 'uAfHost');
      var Missing: Integer:= 0;
      for var L: Integer in TodayF do
        if not TT5.Has(G, L) then
          Inc(Missing);
      FRec.Add('today''s logic stands ' + RUN_NAMES[K] + ': TODAY-FLOAT still fires', (Length(TodayF) > 0) and (Missing = 0), 'got [' + TT5.J(G) + ']');
    end;
    var Loop: string:= Fx.Text('src\uAfLoop.pas');
    var CTrig: TArray<Integer>:= Markers(Loop, 'TRIGGER-CONCAT');
    var CCtl: TArray<Integer>:= Markers(Loop, 'CONTROL-CONCAT');
    var COn: TArray<Integer>:= TT5.LinesOf(On, 'concat-in-loop', 'uAfLoop');
    var COff: TArray<Integer>:= TT5.LinesOf(Off, 'concat-in-loop', 'uAfLoop');
    FRec.Add('concat-in-loop with the table: only the TRIGGER-CONCAT lines remain', TT5.Same(COn, CTrig), 'got [' + TT5.J(COn) + '] want [' + TT5.J(CTrig) + ']');
    FRec.Add('concat-in-loop has a trigger and a control in the fixture', (Length(CTrig) > 0) and (Length(CCtl) > 0));
    FRec.Add('concat-in-loop without the table: today, the CONTROL-CONCAT lines are reported too', TT5.Same(COff, TT5.Cat(CTrig, CCtl)), 'got [' + TT5.J(COff) + ']');
    var Ds: string:= Fx.Text('src\uAfDs.pas');
    var DTrig: TArray<Integer>:= Markers(Ds, 'TRIGGER-DSOPEN');
    var DCtl: TArray<Integer>:= Markers(Ds, 'CONTROL-DSOPEN');
    var DAll: TArray<Integer>:= TT5.Cat(DTrig, DCtl);
    var DOn: TArray<Integer>:= TT5.LinesOf(On, 'dataset-open-without-close', 'uAfDs');
    { 2.10 R3: the declared type of a local answers through type_ancestors alone, so this control run has neither fact. }
    var Bare: string:= Fx.P('bare.sqlite');
    TFile.Copy(Old, Bare, True);
    TT5.Exec(Bare, 'DELETE FROM type_ancestors');
    var DOff: TArray<Integer>:= TT5.LinesOf(TT3.Finds(Fx, ['lint-all', '--db', Bare, '--enable', ENABLE]), 'dataset-open-without-close', 'uAfDs');
    var NodDs: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Fx.P('src\uAfDs.pas')]);
    var DNod: TArray<Integer>:= TT5.LinesOf(NodDs, 'dataset-open-without-close', 'uAfDs');
    FRec.Add('dataset-open with the table: only the TRIGGER-DSOPEN lines', TT5.Same(DOn, DTrig), 'got [' + TT5.J(DOn) + '] want [' + TT5.J(DTrig) + ']');
    FRec.Add('dataset-open has a trigger and a control in the fixture', (Length(DTrig) > 0) and (Length(DCtl) > 0));
    FRec.Add('dataset-open without the table: today, the CONTROL lines are reported too', TT5.Same(DOff, DAll), 'got [' + TT5.J(DOff) + ']');
    FRec.Add('dataset-open without an index: today, the CONTROL lines are reported too', TT5.Same(DNod, DAll), 'got [' + TT5.J(DNod) + ']');
    var Mix: string:= Fx.Text('src\uAfMix.pas');
    var MTrig: TArray<Integer>:= Markers(Mix, 'TRIGGER-MIX');
    var MCtl: TArray<Integer>:= Markers(Mix, 'CONTROL-MIX');
    var MOn: TArray<Integer>:= TT5.LinesOf(On, 'interface-object-mixing', 'uAfMix');
    var MOff: TArray<Integer>:= TT5.LinesOf(Off, 'interface-object-mixing', 'uAfMix');
    FRec.Add('interface-object-mixing with the table: only the TRIGGER-MIX line', TT5.Same(MOn, MTrig), 'got [' + TT5.J(MOn) + '] want [' + TT5.J(MTrig) + ']');
    FRec.Add('interface-object-mixing has a trigger and a control in the fixture', (Length(MTrig) > 0) and (Length(MCtl) > 0));
    FRec.Add('interface-object-mixing without the table: today, the CONTROL line is reported too', TT5.Same(MOff, TT5.Cat(MTrig, MCtl)), 'got [' + TT5.J(MOff) + ']');
    var Glob: string:= Fx.Text('src\uAfGlob.pas');
    var GTrig: TArray<Integer>:= Markers(Glob, 'TRIGGER-GLOB');
    var GCtl: TArray<Integer>:= Markers(Glob, 'CONTROL-GLOB');
    var GOn: TArray<Integer>:= TT5.LinesOf(On, 'mutable-global-variable', 'uAfGlob');
    FRec.Add('mutable-global-variable with the index: only the TRIGGER-GLOB lines', TT5.Same(GOn, GTrig), 'got [' + TT5.J(GOn) + '] want [' + TT5.J(GTrig) + ']');
    FRec.Add('mutable-global-variable has a trigger and a control in the fixture', (Length(GTrig) > 0) and (Length(GCtl) > 0));
    var NoSec: string:= Fx.P('nosec.sqlite');
    TFile.Copy(Db, NoSec, True);
    TT5.Exec(NoSec, 'UPDATE refs SET enclosing_symbol_id = NULL');
    var NsF: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', NoSec, '--enable', ENABLE]);
    var GNs: TArray<Integer>:= TT5.LinesOf(NsF, 'mutable-global-variable', 'uAfGlob');
    FRec.Add('mutable-global-variable with no section attribution (enclosing_symbol_id NULL): today, the CONTROL line is reported too', TT5.Same(GNs, TT5.Cat(GTrig, GCtl)), 'got [' + TT5.J(GNs) + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs1AstF1OperandsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs1AstF1OperandsTest.T1AstF1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1AstF1Check', AllIds);
  TDUnitX.RegisterTestFixture(TDLT5bs1AstF1OperandsTest);

end.
