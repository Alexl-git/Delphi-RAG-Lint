unit DLT.T170ag.CyclefixB4dDcc;

/// <summary>Twin of the retired tests/autotest/run_cyclefix_b4d_dcc.ps1: plan B4-d, the F5 base-class plan for an INHERITING class, followed,
/// compiles and the program behaves exactly as before (trees inherits, inheritsiface, inheritslib), plus a positive control (the leaf ancestor
/// removed does not compile).</summary>
/// <remarks>27 checks -> 27 tests, check for check (s0, three trees of eight checks, pc0, pc1). Trees are copies of docs\examples\circular-uses-demo
/// (+ a generated Base.pas, a generated F5Demo.dpr / .dproj). The script runs once in [SetupFixture] into a TC4Rec. Every msbuild goes through the dcc
/// gate; the follower is the native port DLT.T170ag.Follow (no pwsh child); the platform library DB is passed read only. RAD Studio or the library DB
/// missing records the runner's SKIP text for every id. Category t170ag.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_b4d_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ag')]
  TDLT170agCyclefixB4dDccTest = class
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
    procedure TT170agCyclefixB4dDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Paths,
  DLT.T4e6.Common,
  DLT.T170ag.Common,
  DLT.T170ag.Dcc,
  DLT.T170ag.Follow,
  DLT.T170ag.Ps02Common;

const
  BASE_UNIT = 'unit Base;'#10#10'// B4-d fixture: the ancestor of TOrder, declared OUTSIDE the cycle.'#10#10'interface'#10#10'type'#10 +
    '  /// <summary>Describes an entity.</summary>'#10'  IDescribable = interface'#10'    [''{B4D00001-0000-4000-8000-000000000001}'']'#10 +
    '    function Describe: string;'#10'  end;'#10#10'  /// <summary>Ancestor with a tag; carries the IInterface methods without reference'#10 +
    '  /// counting so a descendant may list interfaces.</summary>'#10'  TEntity = class(TObject, IInterface)'#10'  protected'#10 +
    '    FTag: string;'#10'    function QueryInterface(const IID: TGUID; out Obj): HResult; stdcall;'#10'    function _AddRef: Integer; stdcall;'#10 +
    '    function _Release: Integer; stdcall;'#10'  public'#10'    property Tag: string read FTag;'#10'  end;'#10#10'implementation'#10#10 +
    'function TEntity.QueryInterface(const IID: TGUID; out Obj): HResult;'#10'begin'#10 +
    '  if GetInterface(IID, Obj) then Result := 0 else Result := E_NOINTERFACE;'#10'end;'#10#10'function TEntity._AddRef: Integer;'#10'begin'#10 +
    '  Result := -1;'#10'end;'#10#10'function TEntity._Release: Integer;'#10'begin'#10'  Result := -1;'#10'end;'#10#10'end.'#10;
  CUST_FIELD_OLD = '    FOrders: TArray<TOrder>;   { references TOrder from Orders -> forces the uses }'#10;
  PROJECT_GUID = '{7C3E9FB6-4D8F-4125-AEBC-9F5D3F2B4CA7}';
  PROJECT_NAME = 'F5Demo';
  CHECKS: array[0..7] of string = ('0', '1', '1b', '2', '3', '4', '5', '6');
  TREE_TAGS: array[0..2] of string = ('inherits', 'inheritsiface', 'inheritslib');

function Ids: TArray<string>;
begin
  Result:= nil;
  for var T: string in TREE_TAGS do
  begin
    if T = 'inheritslib' then  // dl:ok string-if-chain@7a10 -- TESTCONVAG: fixed fixture tree name, mirrors the runner order
      Result:= Result + ['s0'];
    for var K: string in CHECKS do
      Result:= Result + [T + ' ' + K];
  end;
  Result:= Result + ['pc0', 'pc1'];
end;

/// <summary>The program text: pUnits is the uses list, pTail the extra Writeln lines on the order O.</summary>
function DprText(const pUnits, pTail: string): string;
begin
  Result:= 'program F5Demo;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses'#10 + pUnits + #10#10'var'#10'  C: TCustomer;'#10'  O: TOrder;'#10'begin'#10 +
    '  C := TCustomer.Create(''Ada'');'#10'  O := TOrder.Create(7, C);'#10'  C.AddOrder(O);'#10'  C.AddOrder(TOrder.Create(8, C));'#10 +
    '  Writeln(C.Name, '' has '', C.OrderCount, '' orders'');'#10'  Writeln(O.Describe);'#10 + pTail + #10'end.'#10;
end;

/// <summary>New-Tree: a demo copy; pKind selects the Orders edit (0 inherits, 1 inheritsiface, 2 inheritslib), pBase whether Base.pas is part of it.</summary>
procedure NewTree(const pDir: string; pKind: Integer; const pTail: string);
begin
  TDirectory.CreateDirectory(pDir);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('docs\examples\circular-uses-demo'), '*.pas') do
    TFile.Copy(F, TPath.Combine(pDir, TPath.GetFileName(F)), True);
  var Units: TArray<string>:= ['Customers', 'Orders'];
  if pKind < 2 then
  begin
    TAgDcc.SetText(TPath.Combine(pDir, 'Base.pas'), BASE_UNIT);
    Units:= ['Base', 'Customers', 'Orders'];
  end;
  var Cu: string:= TPath.Combine(pDir, 'Customers.pas');
  TAgDcc.MustEdit(Cu, CUST_FIELD_OLD, CUST_FIELD_OLD + '    FLast  : TOrder;'#10);
  TAgDcc.MustEdit(Cu, '  FOrders[High(FOrders)] := AOrder;'#10, '  FOrders[High(FOrders)] := AOrder;'#10'  FLast := AOrder;'#10);
  TAgDcc.MustEdit(Cu, '  Result := Length(FOrders);'#10, '  Result := Length(FOrders);'#10'  if Assigned(FLast) then Result := Result + FLast.Id - FLast.Id;'#10);
  var Orr: string:= TPath.Combine(pDir, 'Orders.pas');
  if pKind < 2 then
  begin
    TAgDcc.MustEdit(Orr, 'interface'#10#10'type', 'interface'#10#10'uses'#10'  Base;'#10#10'type');
    TAgDcc.MustEdit(Orr, '  TOrder = class'#10, '  TOrder = class(TEntity)'#10);
    TAgDcc.MustEdit(Orr, '  FId          := AId;'#10, '  FId          := AId;'#10'  FTag         := ''order'';'#10);
    if pKind = 1 then
      TAgDcc.MustEdit(Orr, '  TOrder = class(TEntity)'#10, '  TOrder = class(TEntity, IDescribable)'#10);
  end
  else
  begin
    TAgDcc.MustEdit(Orr, 'interface'#10#10'type', 'interface'#10#10'uses'#10'  System.Classes;'#10#10'type');
    TAgDcc.MustEdit(Orr, '  TOrder = class'#10, '  TOrder = class(TPersistent)'#10);
  end;
  var UsesText: string:= '';
  for var K: Integer:= 0 to High(Units) do
    UsesText:= UsesText + (if K = 0 then '' else ','#10) + '  ' + Units[K] + ' in ''' + Units[K] + '.pas''';  // dl:ok concat-in-loop@5d02 -- TESTCONVAG: at most 3 short lines
  TAgDcc.SetText(TPath.Combine(pDir, 'F5Demo.dpr'), DprText(UsesText + ';', pTail));
  TAgDcc.WriteLabDproj(pDir, PROJECT_NAME, PROJECT_GUID, Units);
end;

/// <summary>Test-Tree: untouched build and stdout, then plan / follow / re-index / build / run on a second copy.</summary>
function TestTree(pRec: TC4Rec; pFx: TT4e6Fx; const pTag: string; pKind: Integer; const pTail, pAncestor, pLib: string): string;
begin
  var Base: string:= pFx.P(pTag + '-base');
  Result:= pFx.P(pTag + '-edit');
  NewTree(Base, pKind, pTail);
  NewTree(Result, pKind, pTail);
  var Errs: string;
  pRec.Add(pTag + ' 0', TAgDcc.Build(pFx, TPath.Combine(Base, 'F5Demo.dproj'), Errs), Errs);
  var Out0: string:= TAgDcc.ProgramOut(TPath.Combine(Base, 'F5Demo.dproj'));
  var Dproj: string:= TPath.Combine(Result, 'F5Demo.dproj');
  var Code: Integer;
  var Plan: string:= TPs02.PlanOf(pFx, Dproj, pTag + '-plan', pLib, [], Code);
  pRec.Add(pTag + ' 1', (Code = 0) and not Plan.Contains('refused: '), 'exit=' + IntToStr(Code));
  pRec.Add(pTag + ' 1b', Plan.Contains('TOrderBase = class(' + pAncestor + ')'), 'the leaf declares the ancestor');
  var PlanFile: string:= pFx.P('plan-' + pTag + '.out');
  TFile.WriteAllBytes(PlanFile, TEncoding.UTF8.GetBytes(Plan));
  var FoOut: string;
  var FoExit: Integer:= TCycleFollow.Run(PlanFile, 1, Result, False, FoOut);
  pRec.Add(pTag + ' 2', FoExit = 0, FoOut.Trim.Replace(#10, ' | '));
  var Cu: string:= TFile.ReadAllText(TPath.Combine(Result, 'Customers.pas'));
  pRec.Add(pTag + ' 3', not TAg.Rx(Cu, ':\s*TOrder\b'), 'Customers.pas no longer names TOrder as a type');
  var After: string:= TPs02.CyclesOf(pFx, Dproj, pTag + '-after', pLib);
  pRec.Add(pTag + ' 4', not TAg.Rx(After, '(?i)customers <-> orders|orders <-> customers'), After.Trim.Replace(#10, ' | '));
  pRec.Add(pTag + ' 5', TAgDcc.Build(pFx, Dproj, Errs), Errs);
  var Out1: string:= TAgDcc.ProgramOut(Dproj);
  pRec.Add(pTag + ' 6', (Out0 <> AG_NO_EXE) and (Out1 = Out0), 'stdout of the followed build differs from the untouched build');
end;

procedure TDLT170agCyclefixB4dDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= TAgDcc.SkipReason;
  if FSkip <> '' then
    Exit;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t170agb4d');
  try
    var TreeInh: string:= TestTree(FRec, Fx, 'inherits', 0, '  Writeln(''tag '', O.Tag);', 'TEntity', 'none');
    TestTree(FRec, Fx, 'inheritsiface', 1, '  Writeln(''tag '', O.Tag);'#10'  Writeln(''via interface: '', (O as IDescribable).Describe);', 'TEntity', 'none');
    FRec.Add('s0', TFile.Exists(TPs02.LibDb), TPs02.LibDb);
    TestTree(FRec, Fx, 'inheritslib', 2, '  Writeln(''class '', O.ClassName);', 'TPersistent', TPs02.LibDb);
    // positive control: the followed inherits tree with the leaf ancestor removed
    var Leaf: string:= '';
    var Files: TArray<string>:= TDirectory.GetFiles(TreeInh, '*.pas');
    TArray.Sort<string>(Files);
    for var F: string in Files do
      if (Leaf = '') and TFile.ReadAllText(F).Contains('TOrderBase = class(TEntity)') then
        Leaf:= F;
    FRec.Add('pc0', Leaf <> '', 'a leaf declaring TOrderBase = class(TEntity) exists');
    if Leaf <> '' then
    begin
      TFile.WriteAllText(Leaf, TFile.ReadAllText(Leaf).Replace('TOrderBase = class(TEntity)', 'TOrderBase = class'), TEncoding.ASCII);
      var Errs: string;
      FRec.Add('pc1', not TAgDcc.Build(Fx, TPath.Combine(TreeInh, 'F5Demo.dproj'), Errs), 'it must NOT compile (the build check has teeth)');
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT170agCyclefixB4dDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170agCyclefixB4dDccTest.TT170agCyclefixB4dDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT170agCyclefixB4dDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT170agCyclefixB4dDccTest);

end.
