unit DLT.T2g1.NamingAutofix;

/// <summary>Batch C naming autofix: method-pascalcase, local-var-casing and const-casing findings are fixable through the rename engine,
/// applied by `lint-all --fix --apply` only when config "autofix" opts the rule in. CASE 1 renames decl + header + call site, CASE 2 a
/// local (and nothing outside its routine), CASE 3 a unit-level const (naming.const_case UPPER_CASE); GATE: autofix_off brakes it; CONFLICT:
/// a name that collides with a sibling is skipped, exit 0; DRY-RUN writes nothing; DETERMINISM: two runs give identical bytes; SAME-LINE:
/// two locals on one declaration line are both renamed without corruption.</summary>
/// <remarks>Twin of tests\autotest\run_naming_autofix.ps1, complete (one test per Check). Each case indexes into its own scratch database.
/// DRAGLINT_RENAME_TEST_UNGATED=1 is set for the fixture and restored after. Category t2g1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_naming_autofix.ps1 twin.</summary>
  [TestFixture]
  [Category('t2g1')]
  TDLT2g1NamingAutofixTest = class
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
    procedure G1NamingAutofixCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.T2g1.Common;

const
  CASE1 = 'unit NamingAutofix;'#10'interface'#10'type'#10'  TThing = class'#10'  public'#10'    procedure doSomething;'#10'  end;'#10'procedure RunIt;'#10'implementation'#10 +
    'procedure TThing.doSomething;'#10'begin'#10'end;'#10'procedure RunIt;'#10'var'#10'  Thing: TThing;'#10'begin'#10'  Thing:= TThing.Create;'#10'  try'#10'    Thing.doSomething;'#10 +
    '  finally'#10'    Thing.Free;'#10'  end;'#10'end;'#10'end.'#10;
  CASE2 = 'unit LocalVarAutofix;'#10'interface'#10'procedure RunLocal;'#10'procedure OtherRoutine;'#10'implementation'#10'procedure RunLocal;'#10'var'#10'  myLocal: Integer;'#10 +
    'begin'#10'  myLocal:= 1;'#10'  myLocal:= myLocal + 1;'#10'end;'#10'procedure OtherRoutine;'#10'var'#10'  Untouched: Integer;'#10'begin'#10'  Untouched:= 5;'#10'end;'#10'end.'#10;
  CASE3 = 'unit ConstAutofix;'#10'interface'#10'const'#10'  maxItems = 10;'#10'procedure SetLimit(ALimit: Integer);'#10'procedure ApplyDefaultLimit;'#10'implementation'#10 +
    'procedure SetLimit(ALimit: Integer);'#10'begin'#10'end;'#10'procedure ApplyDefaultLimit;'#10'begin'#10'  SetLimit(maxItems);'#10'end;'#10'end.'#10;
  CONFLICT = 'unit ConflictAutofix;'#10'interface'#10'type'#10'  TConflict = class'#10'  public'#10'    procedure doThing;'#10'    procedure DoThing;'#10'  end;'#10'implementation'#10 +
    'procedure TConflict.doThing;'#10'begin'#10'end;'#10'procedure TConflict.DoThing;'#10'begin'#10'end;'#10'end.'#10;
  SAMELINE = 'unit SameLineAutofix;'#10'interface'#10'procedure RunBoth;'#10'implementation'#10'procedure RunBoth;'#10'var'#10'  myFirst, mySecond: Integer;'#10'begin'#10 +
    '  myFirst:= 1;'#10'  mySecond:= 2;'#10'  myFirst:= myFirst + mySecond;'#10'end;'#10'end.'#10;

procedure TDLT2g1NamingAutofixTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2g1namingfix');
  SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', '1');
  try
    var Code: Integer;
    var Out1: string:= TT2g.RunCase(Fx, 'case1', 'NamingAutofix.pas', CASE1, '{ "autofix": ["method-pascalcase"] }', 'method-pascalcase', True, Code);
    var A1: string:= Fx.Text('case1\src\NamingAutofix.pas');
    FRec.Add('CASE1: index exits 0', TFile.Exists(Fx.P('case1\naming.sqlite')), 'no db: ' + Out1);
    FRec.Add('CASE1: db built', TFile.Exists(Fx.P('case1\naming.sqlite')), 'no db');
    FRec.Add('CASE1: interface declaration renamed to DoSomething', TT2g.Cm(A1, 'procedure\s+DoSomething;'), A1);
    FRec.Add('CASE1: implementation header renamed', TT2g.Cm(A1, 'procedure\s+TThing\.DoSomething;'), A1);
    FRec.Add('CASE1: call site renamed', TT2g.Cm(A1, 'Thing\.DoSomething;'), A1);
    FRec.Add('CASE1: no stale interface decl', not TT2g.Cm(A1, 'procedure\s+doSomething;'), A1);
    FRec.Add('CASE1: no stale impl header', not TT2g.Cm(A1, 'TThing\.doSomething;'), A1);
    FRec.Add('CASE1: no stale call site', not TT2g.Cm(A1, 'Thing\.doSomething;'), A1);

    TT2g.RunCase(Fx, 'case2', 'LocalVarAutofix.pas', CASE2, '{ "autofix": ["local-var-casing"] }', 'local-var-casing', True, Code);
    var A2: string:= Fx.Text('case2\src\LocalVarAutofix.pas');
    FRec.Add('CASE2: index exits 0', TFile.Exists(Fx.P('case2\naming.sqlite')), 'no db');
    FRec.Add('CASE2: local decl renamed', TT2g.Cm(A2, 'MyLocal\s*:\s*Integer;'), A2);
    FRec.Add('CASE2: first use renamed', TT2g.Cm(A2, 'MyLocal\s*:=\s*1;'), A2);
    FRec.Add('CASE2: second use renamed', TT2g.Cm(A2, 'MyLocal\s*:=\s*MyLocal\s*\+\s*1;'), A2);
    FRec.Add('CASE2: no stale myLocal', not TT2g.Cm(A2, 'myLocal'), A2);
    FRec.Add('CASE2: unrelated local unchanged', TT2g.Cm(A2, 'Untouched\s*:\s*Integer;') and TT2g.Cm(A2, 'Untouched\s*:=\s*5;'), A2);

    TT2g.RunCase(Fx, 'case3', 'ConstAutofix.pas', CASE3, '{ "autofix": ["const-casing"], "naming": { "const_case": ["UPPER_CASE"] } }', 'const-casing', True, Code);
    var A3: string:= Fx.Text('case3\src\ConstAutofix.pas');
    FRec.Add('CASE3: index exits 0', TFile.Exists(Fx.P('case3\naming.sqlite')), 'no db');
    FRec.Add('CASE3: const decl renamed to MAX_ITEMS', TT2g.Cm(A3, 'MAX_ITEMS\s*=\s*10;'), A3);
    FRec.Add('CASE3: call-argument use renamed', TT2g.Cm(A3, 'SetLimit\(MAX_ITEMS\);'), A3);
    FRec.Add('CASE3: no stale maxItems', not TT2g.Cm(A3, 'maxItems'), A3);

    TT2g.RunCase(Fx, 'gate', 'ConstAutofix.pas', CASE3, '{ "autofix": ["const-casing"], "autofix_off": ["const-casing"], "naming": { "const_case": ["UPPER_CASE"] } }', 'const-casing', True, Code);
    var AG: string:= Fx.Text('gate\src\ConstAutofix.pas');
    FRec.Add('GATE: index exits 0', TFile.Exists(Fx.P('gate\naming.sqlite')), 'no db');
    FRec.Add('GATE: exit code 0 even though nothing was fixed', Code = 0, 'exit=' + IntToStr(Code));
    FRec.Add('GATE: const decl UNCHANGED', TT2g.Cm(AG, 'maxItems\s*=\s*10;'), AG);
    FRec.Add('GATE: use site UNCHANGED', TT2g.Cm(AG, 'SetLimit\(maxItems\);'), AG);
    FRec.Add('GATE: file is byte-identical to the fixture', AG = CASE3.Replace(#10, #13#10), 'the gate file drifted from the source fixture');

    TT2g.RunCase(Fx, 'conflict', 'ConflictAutofix.pas', CONFLICT, '{ "autofix": ["method-pascalcase"] }', 'method-pascalcase', True, Code);
    var AC: string:= Fx.Text('conflict\src\ConflictAutofix.pas');
    FRec.Add('CONFLICT: index exits 0', TFile.Exists(Fx.P('conflict\naming.sqlite')), 'no db');
    FRec.Add('CONFLICT: exit code still 0', Code = 0, 'exit=' + IntToStr(Code));
    FRec.Add('CONFLICT: doThing decl UNCHANGED', TT2g.Cm(AC, 'procedure\s+doThing;'), AC);
    FRec.Add('CONFLICT: doThing impl header UNCHANGED', TT2g.Cm(AC, 'procedure\s+TConflict\.doThing;'), AC);
    FRec.Add('CONFLICT: sibling DoThing untouched', TT2g.Cm(AC, 'procedure\s+TConflict\.DoThing;'), AC);

    var Dry: string:= TT2g.RunCase(Fx, 'dryrun', 'NamingAutofix.pas', CASE1, '{ "autofix": ["method-pascalcase"] }', 'method-pascalcase', False, Code);
    var AD: string:= Fx.Text('dryrun\src\NamingAutofix.pas');
    FRec.Add('DRYRUN: index exits 0', TFile.Exists(Fx.P('dryrun\naming.sqlite')), 'no db');
    FRec.Add('DRYRUN: exit code 0', Code = 0, 'exit=' + IntToStr(Code));
    FRec.Add('DRYRUN: file unchanged without --apply', AD = CASE1.Replace(#10, #13#10), 'the dry run changed the file');
    FRec.Add('DRYRUN: preview mentions the fixable finding', C4Rx(Dry, 'fixable finding') or C4Rx(Dry, 'DoSomething'), Dry);

    TT2g.RunCase(Fx, 'determinism\runA', 'NamingAutofix.pas', CASE1, '{ "autofix": ["method-pascalcase"] }', 'method-pascalcase', True, Code);
    TT2g.RunCase(Fx, 'determinism\runB', 'NamingAutofix.pas', CASE1, '{ "autofix": ["method-pascalcase"] }', 'method-pascalcase', True, Code);
    var DA: string:= Fx.Text('determinism\runA\src\NamingAutofix.pas');
    var DB: string:= Fx.Text('determinism\runB\src\NamingAutofix.pas');
    FRec.Add('DETERMINISM: run A and run B are byte-identical', DA = DB, Format('lenA=%d lenB=%d', [DA.Length, DB.Length]));
    FRec.Add('DETERMINISM: both runs applied the fix', TT2g.Cm(DA, 'procedure\s+DoSomething;'), DA);

    TT2g.RunCase(Fx, 'sameline', 'SameLineAutofix.pas', SAMELINE, '{ "autofix": ["local-var-casing"] }', 'local-var-casing', True, Code);
    var AS_: string:= Fx.Text('sameline\src\SameLineAutofix.pas');
    FRec.Add('SAMELINE: index exits 0', TFile.Exists(Fx.P('sameline\naming.sqlite')), 'no db');
    FRec.Add('SAMELINE: exit code 0', Code = 0, 'exit=' + IntToStr(Code));
    FRec.Add('SAMELINE: decl line shows both renamed', TT2g.Cm(AS_, 'MyFirst,\s*MySecond\s*:\s*Integer;'), AS_);
    FRec.Add('SAMELINE: first use renamed', TT2g.Cm(AS_, 'MyFirst\s*:=\s*1;'), AS_);
    FRec.Add('SAMELINE: second use renamed', TT2g.Cm(AS_, 'MySecond\s*:=\s*2;'), AS_);
    FRec.Add('SAMELINE: combined-use line renamed', TT2g.Cm(AS_, 'MyFirst\s*:=\s*MyFirst\s*\+\s*MySecond;'), AS_);
    FRec.Add('SAMELINE: no stale myFirst/mySecond', not TT2g.Cm(AS_, 'myFirst') and not TT2g.Cm(AS_, 'mySecond'), AS_);
    FRec.Add('SAMELINE: no interleaved garbage', not TT2g.Cm(AS_, 'MyFirstMySecond') and not TT2g.Cm(AS_, 'MySecondMyFirst'), AS_);
  finally
    SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', nil);
    Fx.Free;
  end;
end;

procedure TDLT2g1NamingAutofixTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2g1NamingAutofixTest.G1NamingAutofixCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('G1NamingAutofixCheck', ['CASE1: index exits 0', 'CASE1: db built', 'CASE1: interface declaration renamed to DoSomething', 'CASE1: implementation header renamed',
    'CASE1: call site renamed', 'CASE1: no stale interface decl', 'CASE1: no stale impl header', 'CASE1: no stale call site', 'CASE2: index exits 0', 'CASE2: local decl renamed',
    'CASE2: first use renamed', 'CASE2: second use renamed', 'CASE2: no stale myLocal', 'CASE2: unrelated local unchanged', 'CASE3: index exits 0', 'CASE3: const decl renamed to MAX_ITEMS',
    'CASE3: call-argument use renamed', 'CASE3: no stale maxItems', 'GATE: index exits 0', 'GATE: exit code 0 even though nothing was fixed', 'GATE: const decl UNCHANGED', 'GATE: use site UNCHANGED',
    'GATE: file is byte-identical to the fixture', 'CONFLICT: index exits 0', 'CONFLICT: exit code still 0', 'CONFLICT: doThing decl UNCHANGED', 'CONFLICT: doThing impl header UNCHANGED',
    'CONFLICT: sibling DoThing untouched', 'DRYRUN: index exits 0', 'DRYRUN: exit code 0', 'DRYRUN: file unchanged without --apply', 'DRYRUN: preview mentions the fixable finding',
    'DETERMINISM: run A and run B are byte-identical', 'DETERMINISM: both runs applied the fix', 'SAMELINE: index exits 0', 'SAMELINE: exit code 0', 'SAMELINE: decl line shows both renamed',
    'SAMELINE: first use renamed', 'SAMELINE: second use renamed', 'SAMELINE: combined-use line renamed', 'SAMELINE: no stale myFirst/mySecond', 'SAMELINE: no interleaved garbage']);
  TDUnitX.RegisterTestFixture(TDLT2g1NamingAutofixTest);

end.
