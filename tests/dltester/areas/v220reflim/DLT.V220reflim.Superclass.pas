unit DLT.V220reflim.Superclass;

/// <summary>extract-superclass, 2.2 limits (F17): a generic class (plain and constrained type parameters), a class
/// nested in another class, a class helper, and a base class in a NEW unit (--base-unit); each shape is planned in
/// process (the edits applied in memory) AND applied through the compile gate on a fixture copy, which must build.
/// The refusals that remain are asserted with a positive control each.</summary>
/// <remarks>The fixture project (fixtures\rl: RlProj with RlAnc, RlHelp, RlUnit) is copied per scenario into a
/// scratch folder and indexed with `--library-db none`. The gated applies need rsvars.bat and skip without it.
/// Category v220reflim.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Core.Interfaces,
  DRagLint.Refactor.ExtractSuperclass;

type
  /// <summary>extract-superclass for generic / nested / helper classes and a base class in another unit.</summary>
  [TestFixture]
  [Category('v220reflim')]
  TDLV220reflimSuperclassTest = class
  strict private
    FDir: string;
    FStore: ISymbolStore;
    function CopyAndIndex(const pName: string): string;
    function Plan(const pClass, pBase: string; const pMembers: TArray<string>; const pBaseUnit: string = '';
      const pProject: string = ''): TExtractSuperclassPlan;
    function Applied(const pPlan: TExtractSuperclassPlan; const pUnit: string): string;
    function Gate(const pName, pClass, pBase, pMembers: string; const pExtra: array of string; out pOut: string): Integer;
  public
    /// <summary>Copies and indexes the plan scenario (read only).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Releases the store and deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A generic class: TBase repeats the type parameters, the class inherits TBase&lt;T&gt;, the
    /// implementation headers become TBase&lt;T&gt;.Name.</summary>
    [Test] procedure Generic_IsPlanned;
    /// <summary>Constrained type parameters: TBase repeats the constraints; the heritage names the bare parameters.</summary>
    [Test] procedure GenericConstrained_IsPlanned;
    /// <summary>A nested class: TBase goes into the same nested type block, the headers become Outer.TBase.Name.</summary>
    [Test] procedure Nested_IsPlanned;
    /// <summary>A class helper: TBase is a class helper for the same type, the helper inherits it; a pulled helper method
    /// reading one that stays still refuses (positive control that the checks still run).</summary>
    [Test] procedure Helper_IsPlanned;
    /// <summary>--base-unit: a new unit holds TBase and the pulled implementations, with the source unit's uses split
    /// by section; the class's unit uses the new unit; with a project the .dpr and .dproj register it.</summary>
    [Test] procedure BaseUnit_IsPlanned;
    /// <summary>--base-unit refusals: names-source-unit (a pulled body reads a constant of the class's unit),
    /// visibility-narrows (a protected member read outside the class in its unit), an existing unit that plans, and a nested class;
    /// each with a control that plans.</summary>
    [Test] procedure BaseUnit_Refusals;
    /// <summary>Each newly allowed shape applied through the compile gate: exit 0, written, and the project builds.</summary>
    [Test] procedure Gate_EveryShapeBuilds;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DRagLint.Refactor.TextEdit,
  DRagLint.Storage.SQLite;

const
  CRLF = #13#10;
  SERVE_MS = 180000;
  APPLY_MS = 600000;
  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path -- REVIEWED 2026-12-21 REFLIM2: the RAD Studio 37.0 rsvars.bat every DLTester gated apply needs; the test skips when it is absent (same constant as v210xsupverb)
  RL_UNIT = 'RlUnit.pas';
  BASE_UNIT = 'RlMoverBase';

function TDLV220reflimSuperclassTest.CopyAndIndex(const pName: string): string;
begin
  Result:= TPath.Combine(FDir, pName);
  TDirectory.Copy(TDLPaths.Repo('tests\dltester\areas\v220reflim\fixtures\rl'), Result);
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', TPath.Combine(Result, 'RlProj.dproj'),
    '--db', TPath.Combine(Result, 'rl.sqlite'), '--library-db', 'none'], Result, SERVE_MS);
  Assert.AreEqual(0, R.ExitCode, 'FATAL: index of ' + pName + ': ' + R.StdOut + R.StdErr);
end;

procedure TDLV220reflimSuperclassTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v220reflim');
  CopyAndIndex('plan');
  FStore:= TSQLiteSymbolStore.Create(TPath.Combine(FDir, 'plan\rl.sqlite'), True);
end;

procedure TDLV220reflimSuperclassTest.TearDownFixture;
begin
  FStore:= nil;
  TDLWorkDir.Drop(FDir);
end;

function TDLV220reflimSuperclassTest.Plan(const pClass, pBase: string; const pMembers: TArray<string>;
  const pBaseUnit, pProject: string): TExtractSuperclassPlan;
begin
  var Req:= Default(TExtractSuperclassRequest);
  Req.ClassName:= pClass;
  Req.BaseName:= pBase;
  Req.Members:= pMembers;
  Req.BaseUnit:= pBaseUnit;
  Req.Project:= pProject;
  Result:= PlanExtractSuperclass(FStore, Req);
end;

{ The text of one fixture file after the plan's edits for it, applied in memory. }
function TDLV220reflimSuperclassTest.Applied(const pPlan: TExtractSuperclassPlan; const pUnit: string): string;
begin
  var Path:= TPath.Combine(FDir, 'plan\' + pUnit);
  var Mine: TArray<TTextEdit>:= nil;
  for var E in pPlan.Edits do
    if SameText(E.FilePath, Path) then Mine:= Mine + [E];
  Result:= TTextEditApplier.ApplyToText(Path, TFile.ReadAllText(Path, TEncoding.ASCII), Mine);
end;

function TDLV220reflimSuperclassTest.Gate(const pName, pClass, pBase, pMembers: string; const pExtra: array of string;
  out pOut: string): Integer;
begin
  var Dir:= TPath.Combine(FDir, pName);
  var Args: TArray<string>:= ['extract-superclass', '--class', pClass, '--name', pBase, '--members', pMembers,
    '--db', TPath.Combine(Dir, 'rl.sqlite'), '--library-db', 'none', '--apply', '--project',
    TPath.Combine(Dir, 'RlProj.dproj'), '--rsvars', RSVARS];
  for var A in pExtra do Args:= Args + [A];
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, Args, Dir, APPLY_MS);
  pOut:= R.StdOut + R.StdErr;
  Result:= R.ExitCode;
end;

procedure TDLV220reflimSuperclassTest.Generic_IsPlanned;
begin
  var P:= Plan('RlUnit.TBox', 'TBoxBase', ['FItem', 'Get']);
  Assert.AreEqual('none', ExtractSuperclassRefusalCode(P.Refusal), P.Reason);
  var Text:= Applied(P, RL_UNIT);
  Assert.Contains(Text, '  TBoxBase<T> = class(TRlAnc)' + CRLF + '  protected' + CRLF + '    FItem: T;' + CRLF +
    '    function Get: T;' + CRLF + '  end;' + CRLF, 'TBoxBase<T> in front, the members moved');
  Assert.Contains(Text, '  TBox<T> = class(TBoxBase<T>)', 'the class inherits the generic base');
  Assert.Contains(Text, 'function TBoxBase<T>.Get: T;', 'the implementation now belongs to TBoxBase<T>');
  Assert.Contains(Text, 'procedure TBox<T>.Put(const pItem: T);', 'a member that stays keeps its qualifier');
end;

procedure TDLV220reflimSuperclassTest.GenericConstrained_IsPlanned;
begin
  var P:= Plan('RlUnit.TBoxC', 'TBoxCBase', ['FObj', 'Held']);
  Assert.AreEqual('none', ExtractSuperclassRefusalCode(P.Refusal), P.Reason);
  var Text:= Applied(P, RL_UNIT);
  Assert.Contains(Text, '  TBoxCBase<T: class, constructor> = class(TRlAnc)', 'the constraints are repeated');
  Assert.Contains(Text, '  TBoxC<T: class, constructor> = class(TBoxCBase<T>)', 'the heritage names the bare parameter');
  Assert.Contains(Text, 'function TBoxCBase<T>.Held: Boolean;');
end;

procedure TDLV220reflimSuperclassTest.Nested_IsPlanned;
begin
  var P:= Plan('RlUnit.TOuter.TInner', 'TInnerBase', ['FDeep', 'Deep']);
  Assert.AreEqual('none', ExtractSuperclassRefusalCode(P.Refusal), P.Reason);
  var Text:= Applied(P, RL_UNIT);
  Assert.Contains(Text, '      TInnerBase = class(TRlAnc)' + CRLF + '      protected' + CRLF + '        FDeep: Integer;' + CRLF,
    'TInnerBase in the nested type block, at the class''s indent');
  Assert.Contains(Text, '      TInner = class(TInnerBase)');
  Assert.Contains(Text, 'function TOuter.TInnerBase.Deep: Integer;', 'the header keeps the outer qualifier');
  Assert.Contains(Text, 'procedure TOuter.TInner.Stay;');
end;

procedure TDLV220reflimSuperclassTest.Helper_IsPlanned;
begin
  var P:= Plan('RlUnit.TAncHelper', 'TAncHelperBase', ['Twice']);
  Assert.AreEqual('none', ExtractSuperclassRefusalCode(P.Refusal), P.Reason);
  var Text:= Applied(P, RL_UNIT);
  Assert.Contains(Text, '  TAncHelperBase = class helper for TRlAnc' + CRLF + '  public' + CRLF +
    '    function Twice: Integer;' + CRLF + '  end;' + CRLF, 'a helper base for the same type');
  Assert.Contains(Text, '  TAncHelper = class helper(TAncHelperBase) for TRlAnc', 'the helper inherits it');
  Assert.Contains(Text, 'function TAncHelperBase.Twice: Integer;');
  { positive control: Thrice reads Twice, which would stay }
  Assert.AreEqual('reads-staying-member', ExtractSuperclassRefusalCode(Plan('RlUnit.TAncHelper', 'TAncHelperBase',
    ['Thrice']).Refusal));
end;

procedure TDLV220reflimSuperclassTest.BaseUnit_IsPlanned;
begin
  var Proj:= TPath.Combine(FDir, 'plan\RlProj.dproj');
  var P:= Plan('RlUnit.TMover', 'TMoverBase', ['FCount', 'Calc', 'Count'], BASE_UNIT, Proj);
  Assert.AreEqual('none', ExtractSuperclassRefusalCode(P.Refusal), P.Reason);
  Assert.AreEqual(BASE_UNIT, P.BaseUnit);
  Assert.AreEqual(TPath.Combine(FDir, 'plan\RlMoverBase.pas'), P.BaseUnitPath, 'next to the class''s unit');
  Assert.AreEqual('unit RlMoverBase;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'uses' + CRLF + '  System.SysUtils, RlAnc;' +
    CRLF + CRLF + 'type' + CRLF + '  TMoverBase = class(TRlAnc)' + CRLF + '  protected' + CRLF + '    FCount: Integer;' + CRLF +
    '    function Calc: Integer; virtual;' + CRLF + '  public' + CRLF + '    property Count: Integer read FCount;' + CRLF +
    '  end;' + CRLF + CRLF + 'implementation' + CRLF + CRLF + 'uses' + CRLF + '  RlHelp;' + CRLF + CRLF +
    'function TMoverBase.Calc: Integer;' + CRLF + 'begin' + CRLF + '  Result:= HelpInc(FCount) + Length(IntToStr(FCount));' +
    CRLF + 'end;' + CRLF + CRLF + 'end.' + CRLF, P.BaseUnitText, 'the new unit');
  var Text:= Applied(P, RL_UNIT);
  Assert.Contains(Text, 'RlMoverBase', 'the class''s unit uses the new unit');
  Assert.Contains(Text, '  TMover = class(TMoverBase)');
  Assert.DoesNotContain(Text, 'TMover.Calc', 'the implementation left the class''s unit');
  Assert.DoesNotContain(Text, 'TMoverBase = class', 'TBase is not declared in the class''s unit');
  Assert.Contains(Text, 'procedure TMover.Keep;', 'a member that stays keeps its implementation');
  Assert.Contains(Applied(P, 'RlProj.dpr'), 'RlMoverBase in ''RlMoverBase.pas''', 'the .dpr registers the unit');
  Assert.Contains(TTextEditApplier.ApplyToText(Proj, TFile.ReadAllText(Proj), P.Edits), '<DCCReference Include="RlMoverBase.pas"/>',
    'the .dproj registers the unit');
  { without a project nothing but the class's unit is edited }
  var NoProj:= Plan('RlUnit.TMover', 'TMoverBase', ['FCount', 'Calc', 'Count'], BASE_UNIT);
  Assert.AreEqual('none', ExtractSuperclassRefusalCode(NoProj.Refusal), NoProj.Reason);
  for var E in NoProj.Edits do Assert.IsTrue(SameText(ExtractFileName(E.FilePath), RL_UNIT), E.FilePath);
end;

procedure TDLV220reflimSuperclassTest.BaseUnit_Refusals;
begin
  var P:= Plan('RlUnit.TLocalUser', 'TLocalBase', ['Limit'], BASE_UNIT);
  Assert.AreEqual('names-source-unit', ExtractSuperclassRefusalCode(P.Refusal), P.Reason);
  Assert.Contains(P.Reason, 'CLimit');
  Assert.AreEqual(0, Integer(Length(P.Edits)), 'a refused plan carries no edit');
  Assert.AreEqual('none', ExtractSuperclassRefusalCode(Plan('RlUnit.TLocalUser', 'TLocalBase', ['Limit']).Refusal),
    'control: the same pull-up into the same unit plans');
  Assert.AreEqual('none', ExtractSuperclassRefusalCode(Plan('RlUnit.TLocalUser', 'TLocalBase', ['Spare'], BASE_UNIT).Refusal),
    'control: a member that names nothing of the unit plans');
  P:= Plan('RlUnit.TPeek', 'TPeekBase', ['FSeen'], BASE_UNIT);
  Assert.AreEqual('visibility-narrows', ExtractSuperclassRefusalCode(P.Refusal), P.Reason);
  Assert.Contains(P.Reason, 'RunRl');
  Assert.AreEqual('none', ExtractSuperclassRefusalCode(Plan('RlUnit.TPeek', 'TPeekBase', ['FSeen']).Refusal),
    'control: protected stays visible inside one unit');
  { 2.2 REFLIM2: a unit the index knows is an EXISTING base unit (planned into it); base-unit-exists is now a file the index lacks (v220reflim2) }
  Assert.AreEqual('none', ExtractSuperclassRefusalCode(Plan('RlUnit.TMover', 'TMoverBase', ['FCount'], 'RlHelp').Refusal));
  Assert.AreEqual('nested-class', ExtractSuperclassRefusalCode(Plan('RlUnit.TOuter.TInner', 'TInnerBase', ['FDeep'], BASE_UNIT).Refusal));
end;

procedure TDLV220reflimSuperclassTest.Gate_EveryShapeBuilds;
begin
  if not TFile.Exists(RSVARS) then
  begin
    Assert.Pass('SKIP the gated applies: no rsvars.bat');
    Exit;
  end;
  var Cases: TArray<TArray<string>>:= [['gen', 'RlUnit.TBox', 'TBoxBase', 'FItem,Get', '', 'TBox<T> = class(TBoxBase<T>)'],
    ['genc', 'RlUnit.TBoxC', 'TBoxCBase', 'FObj,Held', '', 'TBoxC<T: class, constructor> = class(TBoxCBase<T>)'],
    ['nest', 'RlUnit.TOuter.TInner', 'TInnerBase', 'FDeep,Deep', '', 'TInner = class(TInnerBase)'],
    ['help', 'RlUnit.TAncHelper', 'TAncHelperBase', 'Twice', '', 'class helper(TAncHelperBase) for TRlAnc'],
    ['unit', 'RlUnit.TMover', 'TMoverBase', 'FCount,Calc,Count', BASE_UNIT, 'TMover = class(TMoverBase)']];
  for var C in Cases do
  begin
    var Dir:= CopyAndIndex(C[0]);
    var Output: string;
    var Extra: TArray<string>:= nil;
    if C[4] <> '' then Extra:= ['--base-unit', C[4]];
    Assert.AreEqual(0, Gate(C[0], C[1], C[2], C[3], Extra, Output), C[0] + ': ' + Output);
    Assert.Contains(Output, 'applied', C[0] + ': it says it applied');
    Assert.Contains(TFile.ReadAllText(TPath.Combine(Dir, RL_UNIT), TEncoding.ASCII), C[5], C[0] + ': written');
    if C[4] <> '' then
    begin
      Assert.IsTrue(TFile.Exists(TPath.Combine(Dir, C[4] + '.pas')), 'the new unit is written');
      Assert.Contains(TFile.ReadAllText(TPath.Combine(Dir, 'RlProj.dpr'), TEncoding.ASCII), C[4] + ' in ', 'and registered');
    end;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220reflimSuperclassTest);

end.
