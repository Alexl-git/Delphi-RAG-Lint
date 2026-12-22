unit DLT.T5bs1.HeavyInitialization;

/// <summary>Twin of tests\lint-project\heavy-initialization\run_heavy_initialization.ps1: the heavy-initialization project rule. An initialization section reaches a file, the registry, the network, a database or a dialog: exactly the TRIGGER lines, one per section (direct read, chain, library walk); a routine nobody calls, a quiet library routine and a finalization stay silent; the rule ships ON; an index built with the library follows its call bindings (variable receiver, heavy library type owner); the section that stops calling the routine loses its finding.</summary>
/// <remarks>14 Checks -> 14 tests (the runner's RUN 0-4 labels, one test each). Fixtures and the fixture-built one-unit library are copied to scratch folders (src, lib); the library DB is built there, never the platform library. Spawned engine; RUN 3 rewrites uHiChain.pas in the scratch copy only. Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_heavy_initialization.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1HeavyInitializationTest = class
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
    procedure T1HeavyInitializationCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common;

const
  RULE = 'heavy-initialization';
  IDS: array[0..9] of string = (
    'RUN 0 without a library index the library call is silent',
    'RUN 1 three findings, one per heavy section',
    'RUN 1 the direct read fires at its line, as file system',
    'RUN 1 the chain fires at the section call, as registry, naming the routine',
    'RUN 1 the library walk fires at the section call, as registry, naming the library routine',
    'RUN 1 a quiet library routine stays silent',
    'RUN 1 nothing fires in uHiLight',
    'RUN 2 plain lint-all: the rule ships ON',
    'RUN 4 a library method called on a variable fires at the section call, naming the library routine',
    'RUN 4 a member of a heavy library type fires by its owner type');
  IDS2: array[0..3] of string = (
    'RUN 4 a quiet library routine still stays silent',
    'RUN 4 five findings in all',
    'RUN 4 control: without the library index both stay silent',
    'RUN 3 the section stops calling: the chain finding goes');

/// <summary>Number of findings in a leaf file, optionally at a line (0 = any) and matching a message pattern ('' = any).</summary>
function CountIn(const pSet: TArray<TTwinFind>; const pLeaf: string; pLine: Integer; const pRx: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pSet do
    if SameText(F.FileName, pLeaf) and ((pLine = 0) or (F.Line = pLine)) and ((pRx = '') or C4Rx(F.Msg, pRx)) then
      Inc(Result);
end;

procedure TDLT5bs1HeavyInitializationTest.SetupFixture;  // dl:ok cyclomatic-complexity@3c94 -- REVIEWED 2026-12-21 PSF22C: one script transcribed check for check from run_heavy_initialization.ps1; each check id maps to one FRec.Add in run order and shares the scratch state
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs1hi');
  try
    TT5.Stage(Fx, 'tests\lint-project\heavy-initialization', 'src');
    TT5.Stage(Fx, 'tests\lint-project\heavy-initialization\lib', 'lib');
    var LibDb: string:= Fx.P('lib.sqlite');
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', LibDb]);
    var Db: string:= Fx.P('a.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    var NoLib: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint-all', '--db', Db, '--rule', RULE]), RULE);
    FRec.Add(IDS[0], CountIn(NoLib, 'uHiLib.pas', 0, '') = 0);
    // positive-control: heavy-initialization
    var Hits: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint-all', '--db', Db, '--rule', RULE, '--library-db', LibDb]), RULE);
    var Direct: Integer:= TT5.OneLine(Fx.Text('src\uHiFile.pas'), '// TRIGGER-DIRECT');
    var Chain: Integer:= TT5.OneLine(Fx.Text('src\uHiChain.pas'), '// TRIGGER-CHAIN');
    var Lib: Integer:= TT5.OneLine(Fx.Text('src\uHiLib.pas'), '// TRIGGER-LIBRARY');
    FRec.Add(IDS[1], Length(Hits) = 3, IntToStr(Length(Hits)) + ' finding(s)');
    FRec.Add(IDS[2], CountIn(Hits, 'uHiFile.pas', Direct, 'file system') = 1);
    FRec.Add(IDS[3], CountIn(Hits, 'uHiChain.pas', Chain, 'registry \(uHiChain\.LoadFromRegistry\)') = 1);
    FRec.Add(IDS[4], CountIn(Hits, 'uHiLib.pas', Lib, 'registry \(HiLibUnit\.HiLibStep\)') = 1);
    FRec.Add(IDS[5], CountIn(Hits, 'uHiLibQuiet.pas', 0, '') = 0);
    FRec.Add(IDS[6], CountIn(Hits, 'uHiLight.pas', 0, '') = 0);
    var Plain: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint-all', '--db', Db, '--library-db', LibDb]), RULE);
    FRec.Add(IDS[7], (Length(Plain) = Length(Hits)) and (Length(Hits) > 0), IntToStr(Length(Plain)) + ' finding(s)');
    var DbX: string:= Fx.P('x.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', DbX, '--library-db', LibDb]);
    var Bound: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint-all', '--db', DbX, '--rule', RULE, '--library-db', LibDb]), RULE);
    var LibVar: Integer:= TT5.OneLine(Fx.Text('src\uHiLibVar.pas'), '// TRIGGER-LIBVAR');
    var Owner: Integer:= TT5.OneLine(Fx.Text('src\uHiLibOwner.pas'), '// TRIGGER-OWNER');
    FRec.Add(IDS[8], CountIn(Bound, 'uHiLibVar.pas', LibVar, 'registry \(HiLibUnit\.HiLibStep\)') = 1, IntToStr(Length(Bound)) + ' total');
    FRec.Add(IDS[9], CountIn(Bound, 'uHiLibOwner.pas', Owner, 'registry \(HiLibStore\.TRegistry\.OpenKey\)') = 1);
    FRec.Add(IDS2[0], CountIn(Bound, 'uHiLibQuiet.pas', 0, '') = 0);
    FRec.Add(IDS2[1], Length(Bound) = 5, IntToStr(Length(Bound)) + ' finding(s)');
    var Unbound: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint-all', '--db', DbX, '--rule', RULE, '--library-db', 'none']), RULE);
    FRec.Add(IDS2[2], (CountIn(Unbound, 'uHiLibVar.pas', 0, '') = 0) and (CountIn(Unbound, 'uHiLibOwner.pas', 0, '') = 0));
    var ChainFile: string:= Fx.P('src\uHiChain.pas');
    TFile.WriteAllText(ChainFile, TFile.ReadAllText(ChainFile, TEncoding.ASCII).Replace('  Boot; // TRIGGER-CHAIN', '  // no call'), TEncoding.ASCII);
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    var Gone: TArray<TTwinFind>:= TT5.OfRule(TT3.Finds(Fx, ['lint-all', '--db', Db, '--rule', RULE, '--library-db', LibDb]), RULE);
    FRec.Add(IDS2[3], CountIn(Gone, 'uHiChain.pas', 0, '') = 0, IntToStr(Length(Gone)) + ' total');
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs1HeavyInitializationTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs1HeavyInitializationTest.T1HeavyInitializationCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HeavyInitializationCheck', [IDS[0], IDS[1], IDS[2], IDS[3], IDS[4], IDS[5], IDS[6], IDS[7], IDS[8], IDS[9], IDS2[0], IDS2[1], IDS2[2], IDS2[3]]);
  TDUnitX.RegisterTestFixture(TDLT5bs1HeavyInitializationTest);

end.
