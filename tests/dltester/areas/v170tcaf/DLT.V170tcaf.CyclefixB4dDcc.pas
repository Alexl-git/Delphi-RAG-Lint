unit DLT.V170tcaf.CyclefixB4dDcc;

/// <summary>Twin of run_cyclefix_b4d_dcc.ps1: the F5 base-class plan for an INHERITING class (TOrder = class(TEntity), TEntity in Base.pas; the same with IDescribable; the same with TPersistent from the platform library) in docs\examples\circular-uses-demo, followed by tools\follow-cycle-plan.ps1, compiles and the program prints byte for byte what the untouched build printed. A positive control puts the leaf's ancestor back to `TOrderBase = class` and the build must fail.</summary>
/// <remarks>All 27 checks of the runner (3 trees x 8 + the library copy check + positive control 2). Trees live in a TT4e6Fx scratch folder; every msbuild runs through TT4e6.GatedBat (one TT4eDcc slot) with the runner's exact msbuild line; index / `cycles` spawn the engine on scratch DBs; the follower is the repo's own tools\follow-cycle-plan.ps1 in a spawned pwsh (the tool under test). The platform library is COPIED into the scratch folder as the runner does; without it the library tree and its copy check record a SKIP pass (the runner prints SKIP and checks nothing). rsvars.bat missing -> the runner's SKIP text for every id. Category v170tcaf.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_b4d_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('v170tcaf')]
  TDLV170tcafCyclefixB4dDccTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CyclefixB4dDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  System.StrUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e6.Common;

type
  /// <summary>An edit of one demo unit's text (the runners' scriptblocks).</summary>
  TB4dEdit = reference to function(const pText: string): string;

  /// <summary>The Test-Tree / New-Tree / Invoke-Build / Invoke-Program / Invoke-Cycles script of the runner, recording into a TC4Rec.</summary>
  /// <remarks>Borrows the recorder and the scratch fixture (the caller owns both). Not thread-safe.</remarks>
  TB4dDemo = class
  strict private
    FRec: TC4Rec;
    FFx: TT4e6Fx;
    class procedure NewTree(const pDir: string; const pUnits: TArray<string>; const pCustomersEdit, pOrdersEdit: TB4dEdit; const pTail: string);
    class function ProgramOut(const pDproj: string): string;
    function Cycles(const pDproj, pTag: string; const pExtra: array of string; const pLib: string; out pFile: string; out pExit: Integer): string;
  public
    /// <summary>Remembers the recorder and the scratch fixture.</summary>
    /// <param name="pRec">Recorder (not owned).</param>
    /// <param name="pFx">Scratch fixture (not owned).</param>
    constructor Create(pRec: TC4Rec; pFx: TT4e6Fx);
    /// <summary>Invoke-Build: msbuild Win64 Debug of a .dproj under the dcc gate.</summary>
    /// <param name="pDproj">Absolute .dproj path.</param>
    /// <param name="pErrors">The unique `error E` / `fatal F` lines joined with ' | '.</param>
    /// <returns>True when BUILD_EXITCODE=0 and no error line.</returns>
    /// <exception cref="ET4eDcc">The gate could not be entered.</exception>
    function Build(const pDproj: string; out pErrors: string): Boolean;
    /// <summary>Test-Tree: base + edit copies, build, plan, follow, cycle gone, build, same stdout (8 checks).</summary>
    /// <param name="pTag">Tree tag.</param>
    /// <param name="pUnits">The program's units (Base first when present).</param>
    /// <param name="pCustomersEdit">Customers.pas edit.</param>
    /// <param name="pOrdersEdit">Orders.pas edit.</param>
    /// <param name="pTail">Extra Writeln lines of the program.</param>
    /// <param name="pAncestor">The ancestor the leaf must declare.</param>
    /// <param name="pLib">Library DB path for `cycles` ('none' = none).</param>
    /// <returns>The followed tree's folder.</returns>
    function TestTree(const pTag: string; const pUnits: TArray<string>; const pCustomersEdit, pOrdersEdit: TB4dEdit; const pTail, pAncestor, pLib: string): string;
  end;

const
  DEMO = 'docs\examples\circular-uses-demo';
  R1_DPROJ = 'tests\fixtures\cyclefix\r1extend\R1Extend.dproj';
  R1_GUID = '{5A1C7E94-2B6D-4F03-8C9A-7E3B1D0F2A85}';
  B4D_GUID = '{7C3E9FB6-4D8F-4125-AEBC-9F5D3F2B4CA7}';
  LIB_SRC = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@8d70 -- REVIEWED 2026-12-18 TESTCONVAF: the runner's -LibraryDb default
  ERR_RX = '(?m)^.*\b(error|fatal) [EF]\d{4}\b.*$';
  NO_EXE = '<no exe>';
  S0 = 's0 the platform library was copied into the scratch dir';
  PC0 = 'pc0 a leaf declaring TOrderBase = class(TEntity) exists';
  PC1 = 'pc1 it does NOT compile (the build check has teeth)';

  BASE_UNIT =
    'unit Base;'#13#10#13#10'// B4-d fixture: the ancestor of TOrder, declared OUTSIDE the cycle.'#13#10#13#10'interface'#13#10#13#10 +
    'type'#13#10'  /// <summary>Describes an entity.</summary>'#13#10'  IDescribable = interface'#13#10 +
    '    [''{B4D00001-0000-4000-8000-000000000001}'']'#13#10'    function Describe: string;'#13#10'  end;'#13#10#13#10 +
    '  /// <summary>Ancestor with a tag; carries the IInterface methods without reference'#13#10 +
    '  /// counting so a descendant may list interfaces.</summary>'#13#10'  TEntity = class(TObject, IInterface)'#13#10 +
    '  protected'#13#10'    FTag: string;'#13#10'    function QueryInterface(const IID: TGUID; out Obj): HResult; stdcall;'#13#10 +
    '    function _AddRef: Integer; stdcall;'#13#10'    function _Release: Integer; stdcall;'#13#10'  public'#13#10 +
    '    property Tag: string read FTag;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10 +
    'function TEntity.QueryInterface(const IID: TGUID; out Obj): HResult;'#13#10'begin'#13#10 +
    '  if GetInterface(IID, Obj) then Result := 0 else Result := E_NOINTERFACE;'#13#10'end;'#13#10#13#10 +
    'function TEntity._AddRef: Integer;'#13#10'begin'#13#10'  Result := -1;'#13#10'end;'#13#10#13#10 +
    'function TEntity._Release: Integer;'#13#10'begin'#13#10'  Result := -1;'#13#10'end;'#13#10#13#10'end.'#13#10;

function SetText(const pPath, pText: string): string;
begin
  TFile.WriteAllText(pPath, TRegEx.Replace(pText, '\r?\n', #13#10), TEncoding.ASCII);
  Result:= pPath;
end;

function EditText(const pText, pOld, pNew: string): string;
begin
  var O: string:= TRegEx.Replace(pOld, '\r?\n', #13#10);
  if not pText.Contains(O) then
    raise EInvalidOpException.Create('fixture edit: text not found: ' + O);
  Result:= pText.Replace(O, TRegEx.Replace(pNew, '\r?\n', #13#10));
end;

function TreeIds(const pTag: string): TArray<string>;
begin
  Result:= [pTag + ' 0 the untouched copy builds', pTag + ' 1 planned (exit 0), no refusal', 'ANC',
    pTag + ' 2 the follower applies cycle 1 (exit 0)', pTag + ' 3 Customers.pas no longer names TOrder as a type',
    pTag + ' 4 the cycle is gone after a re-index', pTag + ' 5 the followed copy builds (BUILD_EXITCODE=0, no error E / fatal F)',
    pTag + ' 6 its stdout is byte-identical to the untouched build''s'];
end;

function AncestorId(const pTag, pAncestor: string): string;
begin
  Result:= pTag + ' 1b the leaf declares TOrderBase = class(' + pAncestor + ')';
end;

function Ids: TArray<string>;
const
  Tags: array[0..2] of string = ('inherits', 'inheritsiface', 'inheritslib');
  Anc: array[0..2] of string = ('TEntity', 'TEntity', 'TPersistent');
begin
  Result:= [];
  for var I: Integer:= 0 to 1 do
    for var S: string in TreeIds(Tags[I]) do
      Result:= Result + [if S = 'ANC' then AncestorId(Tags[I], Anc[I]) else S];
  Result:= Result + [S0];
  for var S: string in TreeIds(Tags[2]) do
    Result:= Result + [if S = 'ANC' then AncestorId(Tags[2], Anc[2]) else S];
  Result:= Result + [PC0, PC1];
end;

{ TB4dDemo }

constructor TB4dDemo.Create(pRec: TC4Rec; pFx: TT4e6Fx);
begin
  inherited Create;
  FRec:= pRec;
  FFx:= pFx;
end;

class procedure TB4dDemo.NewTree(const pDir: string; const pUnits: TArray<string>; const pCustomersEdit, pOrdersEdit: TB4dEdit; const pTail: string);  // dl:ok method-order -- REVIEWED 2026-12-18 TESTCONVAF: the twin keeps the runner script order so twin and runner read side by side
begin
  TDirectory.CreateDirectory(pDir);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(DEMO), '*.pas') do  // dl:ok taint-path-traversal@3443 -- REVIEWED 2026-12-18 TESTCONVAF: test-only read of a repo fixture; the path is TDLPaths.Repo (the DLTESTER_REPO checkout root), the shape of every twin of this area
    TFile.Copy(F, TPath.Combine(pDir, TPath.GetFileName(F)), True);
  if MatchText('Base', pUnits) then
    SetText(TPath.Combine(pDir, 'Base.pas'), BASE_UNIT);
  var Cu: string:= TPath.Combine(pDir, 'Customers.pas');
  SetText(Cu, pCustomersEdit(TFile.ReadAllText(Cu)));
  var Ou: string:= TPath.Combine(pDir, 'Orders.pas');
  SetText(Ou, pOrdersEdit(TFile.ReadAllText(Ou)));
  var UsesText: string:= '';
  for var U: string in pUnits do
    UsesText:= UsesText + (if UsesText = '' then '' else ','#13#10) + '  ' + U + ' in ''' + U + '.pas''';
  SetText(TPath.Combine(pDir, 'F5Demo.dpr'), 'program F5Demo;'#13#10#13#10'{$APPTYPE CONSOLE}'#13#10#13#10'uses'#13#10 + UsesText + ';'#13#10#13#10 +
    'var'#13#10'  C: TCustomer;'#13#10'  O: TOrder;'#13#10'begin'#13#10'  C := TCustomer.Create(''Ada'');'#13#10 +
    '  O := TOrder.Create(7, C);'#13#10'  C.AddOrder(O);'#13#10'  C.AddOrder(TOrder.Create(8, C));'#13#10 +
    '  Writeln(C.Name, '' has '', C.OrderCount, '' orders'');'#13#10'  Writeln(O.Describe);'#13#10 + pTail + #13#10'end.');
  var Pj: string:= TFile.ReadAllText(TDLPaths.Repo(R1_DPROJ));  // dl:ok taint-path-traversal@b044 -- REVIEWED 2026-12-18 TESTCONVAF: test-only read of a repo fixture; the path is TDLPaths.Repo (the DLTESTER_REPO checkout root), the shape of every twin of this area
  Pj:= Pj.Replace('R1Extend', 'F5Demo').Replace(R1_GUID, B4D_GUID);
  Pj:= TRegEx.Replace(Pj, '(?m)^\s*<DCCReference Include="[^"]+"/>\r?\n', '');
  var Refs: string:= '';
  for var U: string in pUnits do
    Refs:= Refs + (if Refs = '' then '' else #13#10) + '        <DCCReference Include="' + U + '.pas"/>';
  SetText(TPath.Combine(pDir, 'F5Demo.dproj'), Pj.Replace('</DelphiCompile>', '</DelphiCompile>'#13#10 + Refs));
end;

function TB4dDemo.Build(const pDproj: string; out pErrors: string): Boolean;
begin
  var Dir: string:= TPath.GetDirectoryName(pDproj);
  var R: TDLProcResult:= TT4e6.GatedBat(FFx.P('bat-' + TPath.GetFileName(Dir)), ['cd /d "' + Dir + '"',
    'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal "' + pDproj + '" 2>&1']);
  var Text: string:= R.Both;
  var Errs: TList<string>:= TList<string>.Create;
  try
    for var M: TMatch in TRegEx.Matches(Text, ERR_RX) do
    begin
      var V: string:= M.Value.Trim;
      if not Errs.Contains(V) then
        Errs.Add(V);
    end;
    pErrors:= string.Join(' | ', Errs.ToArray);
    Result:= C4Rx(Text, 'BUILD_EXITCODE=0') and (Errs.Count = 0);
  finally
    Errs.Free;
  end;
end;

class function TB4dDemo.ProgramOut(const pDproj: string): string;
begin
  var Exe: string:= TPath.Combine(TPath.GetDirectoryName(pDproj), 'Win64\Debug\F5Demo.exe');
  if not TFile.Exists(Exe) then
    Exit(NO_EXE);
  Result:= TDLProcess.Run(Exe, [], TPath.GetDirectoryName(Exe)).StdOut;
end;

function TB4dDemo.Cycles(const pDproj, pTag: string; const pExtra: array of string; const pLib: string; out pFile: string; out pExit: Integer): string;
begin
  var Db: string:= FFx.P(pTag + '.sqlite');
  FFx.IndexProject(pDproj, Db);
  var A: TArray<string>:= ['cycles', '--db', Db, '--library-db', pLib];
  for var E: string in pExtra do
    A:= A + [E];
  FFx.OutOnly:= True;
  try
    var R: TC4Res:= FFx.Run(A);
    pExit:= R.Code;
    Result:= R.Out;
  finally
    FFx.OutOnly:= False;
  end;
  pFile:= FFx.P('cycles-' + pTag + '.out');
  TFile.WriteAllBytes(pFile, TEncoding.UTF8.GetBytes(Result));
end;

function TB4dDemo.TestTree(const pTag: string; const pUnits: TArray<string>; const pCustomersEdit, pOrdersEdit: TB4dEdit;
  const pTail, pAncestor, pLib: string): string;
begin
  var Tid: TArray<string>:= TreeIds(pTag);
  Tid[2]:= AncestorId(pTag, pAncestor);
  var Base: string:= FFx.P(pTag + '-base');
  Result:= FFx.P(pTag + '-edit');
  NewTree(Base, pUnits, pCustomersEdit, pOrdersEdit, pTail);
  NewTree(Result, pUnits, pCustomersEdit, pOrdersEdit, pTail);
  var Errs: string;
  var Ok: Boolean:= Build(TPath.Combine(Base, 'F5Demo.dproj'), Errs);
  FRec.Add(Tid[0], Ok, Errs);
  var Out0: string:= ProgramOut(TPath.Combine(Base, 'F5Demo.dproj'));
  var Dproj: string:= TPath.Combine(Result, 'F5Demo.dproj');

  var PlanFile: string;
  var PlanExit: Integer;
  var Plan: string:= Cycles(Dproj, pTag + '-plan', ['--plan'], pLib, PlanFile, PlanExit);
  FRec.Add(Tid[1], (PlanExit = 0) and not C4Rx(Plan, 'refused: '), 'exit=' + PlanExit.ToString);
  FRec.Add(Tid[2], Plan.Contains('TOrderBase = class(' + pAncestor + ')'));
  var Fo: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo('tools\follow-cycle-plan.ps1'),
    '-PlanFile', PlanFile, '-Cycle', '1', '-Root', Result], FFx.Work);
  FRec.Add(Tid[3], Fo.ExitCode = 0, TRegEx.Replace(Fo.Both.Trim, '\r?\n', ' | '));
  FRec.Add(Tid[4], not C4Rx(TFile.ReadAllText(TPath.Combine(Result, 'Customers.pas')), ':\s*TOrder\b'));
  var AfterFile: string;
  var AfterExit: Integer;
  var After: string:= Cycles(Dproj, pTag + '-after', [], pLib, AfterFile, AfterExit);
  FRec.Add(Tid[5], not C4Rx(After, 'customers <-> orders|orders <-> customers'), TRegEx.Replace(After.Trim, '\r?\n', ' | '));
  Ok:= Build(Dproj, Errs);
  FRec.Add(Tid[6], Ok, Errs);
  var Out1: string:= ProgramOut(Dproj);
  FRec.Add(Tid[7], (Out0 <> NO_EXE) and (Out1 = Out0));
end;

{ edits (the runner's scriptblocks) }

function AddField(const pText: string): string;
begin
  var T: string:= EditText(pText, '    FOrders: TArray<TOrder>;   { references TOrder from Orders -> forces the uses }'#13#10,
    '    FOrders: TArray<TOrder>;   { references TOrder from Orders -> forces the uses }'#13#10'    FLast  : TOrder;'#13#10);
  T:= EditText(T, '  FOrders[High(FOrders)] := AOrder;'#13#10, '  FOrders[High(FOrders)] := AOrder;'#13#10'  FLast := AOrder;'#13#10);
  Result:= EditText(T, '  Result := Length(FOrders);'#13#10, '  Result := Length(FOrders);'#13#10'  if Assigned(FLast) then Result := Result + FLast.Id - FLast.Id;'#13#10);
end;

function Inherits(const pText: string): string;
begin
  var T: string:= EditText(pText, 'interface'#13#10#13#10'type', 'interface'#13#10#13#10'uses'#13#10'  Base;'#13#10#13#10'type');
  T:= EditText(T, '  TOrder = class'#13#10, '  TOrder = class(TEntity)'#13#10);
  Result:= EditText(T, '  FId          := AId;'#13#10, '  FId          := AId;'#13#10'  FTag         := ''order'';'#13#10);
end;

function InheritsIface(const pText: string): string;
begin
  Result:= EditText(Inherits(pText), '  TOrder = class(TEntity)'#13#10, '  TOrder = class(TEntity, IDescribable)'#13#10);
end;

function InheritsLib(const pText: string): string;
begin
  var T: string:= EditText(pText, 'interface'#13#10#13#10'type', 'interface'#13#10#13#10'uses'#13#10'  System.Classes;'#13#10#13#10'type');
  Result:= EditText(T, '  TOrder = class'#13#10, '  TOrder = class(TPersistent)'#13#10);
end;

procedure TDLV170tcafCyclefixB4dDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed';
    Exit;
  end;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('v170tcafb4d');
  try
    var Demo: TB4dDemo:= TB4dDemo.Create(FRec, Fx);
    try
      var Units3: TArray<string>:= ['Base', 'Customers', 'Orders'];
      var TreeInh: string:= Demo.TestTree('inherits', Units3, AddField, Inherits, '  Writeln(''tag '', O.Tag);', 'TEntity', 'none');
      Demo.TestTree('inheritsiface', Units3, AddField, InheritsIface,
        '  Writeln(''tag '', O.Tag);'#13#10'  Writeln(''via interface: '', (O as IDescribable).Describe);', 'TEntity', 'none');
      if TFile.Exists(LIB_SRC) then
      begin
        var Lib: string:= Fx.P('library-copy.sqlite');
        TFile.Copy(LIB_SRC, Lib, True);
        FRec.Add(S0, TFile.GetSize(Lib) = TFile.GetSize(LIB_SRC), Lib);
        Demo.TestTree('inheritslib', ['Customers', 'Orders'], AddField, InheritsLib, '  Writeln(''class '', O.ClassName);', 'TPersistent', Lib);
        TFile.Delete(Lib);
      end
      else
      begin
        FRec.Add(S0, True, 'SKIP inheritslib: no platform library DB at ' + LIB_SRC);
        var LibAnc: string:= AncestorId('inheritslib', 'TPersistent');
        for var S: string in TreeIds('inheritslib') do
          FRec.Add(if S = 'ANC' then LibAnc else S, True, 'SKIP inheritslib: no platform library DB');
      end;

      var Leaf: string:= '';
      for var F: string in TDirectory.GetFiles(TreeInh, '*.pas') do
        if (Leaf = '') and TFile.ReadAllText(F).Contains('TOrderBase = class(TEntity)') then
          Leaf:= F;
      FRec.Add(PC0, Leaf <> '');
      if Leaf <> '' then
      begin
        SetText(Leaf, TFile.ReadAllText(Leaf).Replace('TOrderBase = class(TEntity)', 'TOrderBase = class'));
        var Errs: string;
        var Ok: Boolean:= Demo.Build(TPath.Combine(TreeInh, 'F5Demo.dproj'), Errs);
        FRec.Add(PC1, not Ok, Errs);
      end;
    finally
      Demo.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLV170tcafCyclefixB4dDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV170tcafCyclefixB4dDccTest.T1CyclefixB4dDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CyclefixB4dDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLV170tcafCyclefixB4dDccTest);

end.
