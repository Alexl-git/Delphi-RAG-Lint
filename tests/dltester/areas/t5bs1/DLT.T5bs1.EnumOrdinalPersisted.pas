unit DLT.T5bs1.EnumOrdinalPersisted;

/// <summary>Twin of tests\lint-project\enum-ordinal-persisted\run_enum_ordinal_persisted.ps1: enum-ordinal-persisted fires (ON by default) on exactly the three TRIGGER types with the sink in the witness, stays silent on the CONTROL types, depends on the sink table (an engine copy without WriteBuffer silences the two WriteBuffer triggers, FieldByName still fires) and fires on a type once its explicit pins are removed.</summary>
/// <remarks>16 Checks -> 16 tests. The fixture is copied to scratch; the sink-table control copies the engine exe and its DLLs (as the runner) beside a rules\\enum-persist-sinks.txt without WriteBuffer under the scratch folder. Spawned engines. Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_enum_ordinal_persisted.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1EnumOrdinalPersistedTest = class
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
    procedure T1EnumOrdinalPersistedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common;

const
  RULE = 'enum-ordinal-persisted';
  CONTROLS: array[0..2] of string = ('CONTROL-PINNED', 'CONTROL-NOSINK', 'CONTROL-SPLIT');
  PINNED = '(kpA = 0, kpB = 1, kpC = 2)';
  IDS: array[0..15] of string = ('index exits 0', 'run 1 is not vacuous (lint-all returned findings)', 'run 1 exactly 3 findings',
    'TRIGGER-OUT TKindOut (Ord -> WriteBuffer, 3 of 3 implicit)', 'TRIGGER-IN TKindIn (cast-in, FieldByName sink)', 'TRIGGER-COMMENT a commented-out "= N" is no pin (2 of 3)',
    'CONTROL-PINNED stays silent', 'CONTROL-NOSINK stays silent', 'CONTROL-SPLIT stays silent', 'sink table is tracked in rules\',
    'sink table names WriteBuffer (control is meaningful)', 'run 2 WriteBuffer removed -> TKindOut silent', 'run 2 WriteBuffer removed -> TKindComment silent',
    'run 2 FieldByName still drives TKindIn', 'fixture spells the pinned list', 'run 3 unpinned TKindPinned now fires (3 of 3)');

procedure TDLT5bs1EnumOrdinalPersistedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs1enumpersist');
  try
    TT5.Stage(Fx, 'tests\lint-project\enum-ordinal-persisted', 'src', 'uEnumPersist.pas');
    var Txt: string:= Fx.Text('src\uEnumPersist.pas');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    FRec.Add(IDS[0], Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    var TOut: Integer:= TT5.OneLine(Txt, '// TRIGGER-OUT');
    var TIn: Integer:= TT5.OneLine(Txt, '// TRIGGER-IN');
    var TCom: Integer:= TT5.OneLine(Txt, '// TRIGGER-COMMENT');
    var All: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Fx.Db]);
    var A: TArray<TTwinFind>:= TT5.OfRule(All, RULE);
    FRec.Add(IDS[1], Length(All) > 0, 'total=' + IntToStr(Length(All)));
    FRec.Add(IDS[2], Length(A) = 3, 'count=' + IntToStr(Length(A)));  // dl:ok magic-literal@115a -- REVIEWED 2026-12-07 DTEST5B: expectation literal copied from the old runner check
    FRec.Add(IDS[3], TT5.Like(TT5.MsgAt(A, TOut), '*TKindOut*Ord*WriteBuffer*SaveOut*') and TT5.Like(TT5.MsgAt(A, TOut), '*3 of 3*'), TT5.MsgAt(A, TOut));
    FRec.Add(IDS[4], TT5.Like(TT5.MsgAt(A, TIn), '*TKindIn*FieldByName*LoadIn*') and TT5.Like(TT5.MsgAt(A, TIn), '*2 of 2*'), TT5.MsgAt(A, TIn));
    FRec.Add(IDS[5], TT5.Like(TT5.MsgAt(A, TCom), '*TKindComment*2 of 3*'), TT5.MsgAt(A, TCom));
    for var I: Integer:= 0 to 2 do
      FRec.Add(IDS[6 + I], TT5.MsgAt(A, TT5.OneLine(Txt, '// ' + CONTROLS[I])) = '', TT5.MsgAt(A, TT5.OneLine(Txt, '// ' + CONTROLS[I])));
    var EngDir: string:= Fx.P('engine');
    var SrcDir: string:= ExtractFileDir(TT3.Exe);
    ForceDirectories(TPath.Combine(EngDir, 'rules'));  // dl:ok ignored-must-use-result@0005 -- REVIEWED 2026-12-07 DTEST5B: best-effort scratch cleanup / setup; failure surfaces in the asserting check
    TFile.Copy(TT3.Exe, TPath.Combine(EngDir, 'drag-lint.exe'), True);
    for var D: string in TDirectory.GetFiles(SrcDir, '*.dll') do
      TFile.Copy(D, TPath.Combine(EngDir, ExtractFileName(D)), True);
    var Tbl: string:= TDLPaths.Repo('rules\enum-persist-sinks.txt');
    FRec.Add(IDS[9], TFile.Exists(Tbl));
    var Lines: TStringList:= TStringList.Create;
    var Kept: string:= '';
    var Before: Integer:= 0;  // dl:ok overwrite-before-read@85d1 -- REVIEWED 2026-12-07 DTEST5B: verbatim port of the runner flow (value reset for clarity)
    var After: Integer:= 0;
    try
      Lines.LoadFromFile(Tbl);  // dl:ok default-encoding-io@72ae -- REVIEWED 2026-12-07 DTEST5B: fixture bytes are 7-bit ASCII
      Before:= Lines.Count;
      for var S: string in Lines do
        if S.Trim <> 'WriteBuffer' then
        begin
          Kept:= Kept + S + #13#10;
          Inc(After);
        end;
    finally
      Lines.Free;
    end;
    FRec.Add(IDS[10], After < Before);
    Fx.Put('engine\rules\enum-persist-sinks.txt', Kept);
    var R2: TDLProcResult:= TDLProcess.Run(TPath.Combine(EngDir, 'drag-lint.exe'), ['lint-all', '--db', Fx.Db, '--json', '--rule', RULE], Fx.Work);
    var B: TArray<TTwinFind>:= TT5.OfRule(TTwinKit.FindsOf(R2.StdOut), RULE);
    FRec.Add(IDS[11], TT5.MsgAt(B, TOut) = '', TT5.MsgAt(B, TOut));
    FRec.Add(IDS[12], TT5.MsgAt(B, TCom) = '', TT5.MsgAt(B, TCom));
    FRec.Add(IDS[13], TT5.Like(TT5.MsgAt(B, TIn), '*TKindIn*'), 'count=' + IntToStr(Length(B)));
    FRec.Add(IDS[14], Txt.Contains(PINNED));
    Fx.Put('src\uEnumPersist.pas', Txt.Replace(PINNED, '(kpA, kpB, kpC)'));
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var C3: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint-all', '--db', Fx.Db, '--rule', RULE]), RULE);
    var LP: Integer:= TT5.OneLine(Txt, '// CONTROL-PINNED');
    FRec.Add(IDS[15], TT5.Like(TT5.MsgAt(C3, LP), '*TKindPinned*Ord*WriteBuffer*3 of 3*'), TT5.MsgAt(C3, LP));
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs1EnumOrdinalPersistedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs1EnumOrdinalPersistedTest.T1EnumOrdinalPersistedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1EnumOrdinalPersistedCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT5bs1EnumOrdinalPersistedTest);

end.
