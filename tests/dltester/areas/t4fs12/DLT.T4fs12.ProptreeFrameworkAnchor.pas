unit DLT.T4fs12.ProptreeFrameworkAnchor;

/// <summary>Twin of run_proptree_framework_anchor.ps1 (DTEST4F slice 12, 1.68/1.69, under the parity gate): the two additions that let a LEGACY PRE-NAMESPACE unit stop declining on a framework-ambiguous type name, rule 2b (the weak last-dotted-segment `uses` pass) and rule 3's ANCHOR (the GUI framework the scope file's own classes inherit from, climbed over resolved ancestor edges only). Nine cases A..I, each a legacy unit whose published Marker property has a globally ambiguous class type with a Vcl.* and an FMX.* (or Other.*) candidate carrying differently named members; the case is judged on which child leaf the proptree expands into.</summary>
/// <remarks>Twin of run_proptree_framework_anchor.ps1, check for check (28 labels: `index exits 0` plus 3 per case; the Picks cases A B C F G assert class-typed, the wanted child and not the wrong child, the Declines cases D E H I assert not class-typed and neither child). The fixture is the runner's 22 units (anchor and candidate units generated from the same templates, the nine Legacy / dotted scope units verbatim minus comments; 2.8: each also uses the unit of its base class, because a base that no uses clause reaches is no longer bound), indexed once into one scratch DB and read with `proptree --qname ... --format json --db ... --no-write-back` from the scratch work folder, stdout only. Spawns the private engine; no real DB. Category t4fs12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_proptree_framework_anchor.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs12')]
  TDLT4fs12ProptreeFrameworkAnchorTest = class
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
    procedure T1AnchorCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.Paths,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs12.ProptreeCommon;

type
  /// <summary>One case of the runner: the scope class, its Marker, the two children and whether the case picks or declines.</summary>
  TAnchorCase = record
    QName: string;
    Marker: string;
    WantChild: string;
    WrongChild: string;
    Picks: Boolean;
  end;

const
  IdIndex = 'index exits 0';

  Cases: array[0..8] of TAnchorCase = (
    (QName: 'LegacyVclKit.TLegacyVclRoot'; Marker: 'MarkerA'; WantChild: 'VclOnlyA'; WrongChild: 'FmxOnlyA'; Picks: True),
    (QName: 'LegacyMenusKit.TLegacyMenusRoot'; Marker: 'MarkerB'; WantChild: 'MenusOnlyB'; WrongChild: 'WidgetsOnlyB'; Picks: True),
    (QName: 'LegacyFmxKit.TLegacyFmxRoot'; Marker: 'MarkerC'; WantChild: 'FmxOnlyC'; WrongChild: 'VclOnlyC'; Picks: True),
    (QName: 'LegacyDataKit.TLegacyDataRoot'; Marker: 'MarkerD'; WantChild: 'VclOnlyD'; WrongChild: 'FmxOnlyD'; Picks: False),
    (QName: 'LegacyMixedKit.TLegacyMixedRoot'; Marker: 'MarkerE'; WantChild: 'VclOnlyE'; WrongChild: 'FmxOnlyE'; Picks: False),
    (QName: 'LegacyOverrideKit.TLegacyOverrideRoot'; Marker: 'MarkerF'; WantChild: 'FmxOnlyF'; WrongChild: 'VclOnlyF'; Picks: True),
    (QName: 'Vcl.ScopeG.TDottedScopeRootG'; Marker: 'MarkerG'; WantChild: 'VclOnlyG'; WrongChild: 'FmxOnlyG'; Picks: True),
    (QName: 'LegacyNoAnchorKit.TLegacyNoAnchorRoot'; Marker: 'MarkerH'; WantChild: 'FmxOnlyH'; WrongChild: 'OtherOnlyH'; Picks: False),
    (QName: 'Data.ScopeI.TDataScopeRootI'; Marker: 'MarkerI'; WantChild: 'FmxOnlyI'; WrongChild: 'OtherOnlyI'; Picks: False));

/// <summary>The ids of one case, in the runner's order.</summary>
function CaseIds(const pCase: TAnchorCase): TArray<string>;
begin
  Result:= [pCase.Marker + (if pCase.Picks then ' is class-typed (the scope rule decided, not declined)' else ' is NOT class-typed (genuine decline)'),
    pCase.Marker + (if pCase.Picks then ' expands into ''' else ' does NOT expand into ''') + pCase.WantChild + '''',
    pCase.Marker + ' does NOT expand into ''' + pCase.WrongChild + '''' + (if pCase.Picks then ' (wrong-framework pick)' else '')];
end;

/// <summary>All ids of the twin in the runner's order.</summary>
function AllIds: TArray<string>;
begin
  Result:= [IdIndex];
  for var C: TAnchorCase in Cases do
    Result:= Result + CaseIds(C);
end;

/// <summary>The runners' Write-Candidate: one ambiguous class name with one uniquely named published member.</summary>
function CandidateSrc(const pUnit, pCls, pMember: string): string;
begin
  Result:= Format('unit %s;'#10#10'interface'#10#10'type'#10'  %s = class(TPersistent)'#10'  private'#10'    F%s : Integer;'#10'  published'#10 +
    '    property %s : Integer read F%s write F%s;'#10'  end;'#10#10'implementation'#10#10'end.', [pUnit, pCls, pMember, pMember, pMember, pMember]);
end;

/// <summary>The runners' Write-Anchor: one class with a globally unique name (an anchor for the climb).</summary>
function AnchorSrc(const pUnit, pCls: string): string;
begin
  Result:= Format('unit %s;'#10#10'interface'#10#10'type'#10'  %s = class(TPersistent)'#10'  end;'#10#10'implementation'#10#10'end.', [pUnit, pCls]);
end;

/// <summary>A legacy scope unit: uses the bare / full name pUses (or none), declares the classes of pExtra, then the root class inheriting pBase with a published Marker of type pType.</summary>
function ScopeSrc(const pUnit, pUses, pExtra, pRoot, pBase, pMarker, pType: string): string;
begin
  Result:= 'unit ' + pUnit + ';'#10#10'interface'#10#10;
  if pUses <> '' then
    Result:= Result + 'uses'#10'  ' + pUses + ';'#10#10;
  Result:= Result + 'type'#10 + pExtra + '  ' + pRoot + ' = class(' + pBase + ')'#10'  private'#10'    F' + pMarker + ': ' + pType + ';'#10 +
    '  published'#10'    property ' + pMarker + ': ' + pType + ' read F' + pMarker + ' write F' + pMarker + ';'#10'  end;'#10#10'implementation'#10#10'end.';
end;

/// <summary>Writes the whole fixture folder.</summary>
procedure WriteFixture(pFx: TC4Fx);
begin
  // Case A: undotted legacy unit, ancestry reaches Vcl.*
  pFx.Put('fixture\Vcl.AnchorA.pas', AnchorSrc('Vcl.AnchorA', 'TVclAnchorA'));
  pFx.Put('fixture\Vcl.GraphicsA.pas', CandidateSrc('Vcl.GraphicsA', 'TThingA', 'VclOnlyA'));
  pFx.Put('fixture\FMX.GraphicsA.pas', CandidateSrc('FMX.GraphicsA', 'TThingA', 'FmxOnlyA'));
  pFx.Put('fixture\LegacyVclKit.pas', ScopeSrc('LegacyVclKit', 'GraphicsA, AnchorA', '', 'TLegacyVclRoot', 'TVclAnchorA', 'MarkerA', 'TThingA'));
  // Case B: the weak last-segment pass decides between two same-framework candidates
  pFx.Put('fixture\Vcl.AnchorB.pas', AnchorSrc('Vcl.AnchorB', 'TVclAnchorB'));
  pFx.Put('fixture\Vcl.MenusB.pas', CandidateSrc('Vcl.MenusB', 'TThingB', 'MenusOnlyB'));
  pFx.Put('fixture\Vcl.WidgetsB.pas', CandidateSrc('Vcl.WidgetsB', 'TThingB', 'WidgetsOnlyB'));
  pFx.Put('fixture\LegacyMenusKit.pas', ScopeSrc('LegacyMenusKit', 'MenusB, AnchorB', '', 'TLegacyMenusRoot', 'TVclAnchorB', 'MarkerB', 'TThingB'));
  // Case C: the mirror, ancestry reaches FMX.*
  pFx.Put('fixture\FMX.AnchorC.pas', AnchorSrc('FMX.AnchorC', 'TFmxAnchorC'));
  pFx.Put('fixture\Vcl.GraphicsC.pas', CandidateSrc('Vcl.GraphicsC', 'TThingC', 'VclOnlyC'));
  pFx.Put('fixture\FMX.GraphicsC.pas', CandidateSrc('FMX.GraphicsC', 'TThingC', 'FmxOnlyC'));
  pFx.Put('fixture\LegacyFmxKit.pas', ScopeSrc('LegacyFmxKit', 'GraphicsC, AnchorC', '', 'TLegacyFmxRoot', 'TFmxAnchorC', 'MarkerC', 'TThingC'));
  // Case D: chain reaches a dotted but NON-GUI ancestor
  pFx.Put('fixture\Data.NonGuiD.pas', AnchorSrc('Data.NonGuiD', 'TDataAnchorD'));
  pFx.Put('fixture\Vcl.GraphicsD.pas', CandidateSrc('Vcl.GraphicsD', 'TThingD', 'VclOnlyD'));
  pFx.Put('fixture\FMX.GraphicsD.pas', CandidateSrc('FMX.GraphicsD', 'TThingD', 'FmxOnlyD'));
  pFx.Put('fixture\LegacyDataKit.pas', ScopeSrc('LegacyDataKit', 'GraphicsD, NonGuiD', '', 'TLegacyDataRoot', 'TDataAnchorD', 'MarkerD', 'TThingD'));
  // Case E: mixed evidence in one file
  pFx.Put('fixture\Vcl.AnchorE.pas', AnchorSrc('Vcl.AnchorE', 'TVclAnchorE'));
  pFx.Put('fixture\FMX.AnchorE.pas', AnchorSrc('FMX.AnchorE', 'TFmxAnchorE'));
  pFx.Put('fixture\Vcl.GraphicsE.pas', CandidateSrc('Vcl.GraphicsE', 'TThingE', 'VclOnlyE'));
  pFx.Put('fixture\FMX.GraphicsE.pas', CandidateSrc('FMX.GraphicsE', 'TThingE', 'FmxOnlyE'));
  pFx.Put('fixture\LegacyMixedKit.pas', ScopeSrc('LegacyMixedKit', 'GraphicsE, Vcl.AnchorE, FMX.AnchorE',
    '  TMixedVclSide = class(TVclAnchorE)'#10'  end;'#10#10'  TMixedFmxSide = class(TFmxAnchorE)'#10'  end;'#10#10,
    'TLegacyMixedRoot', 'TPersistent', 'MarkerE', 'TThingE'));
  // Case F: an explicit full-name uses outranks the anchor
  pFx.Put('fixture\Vcl.AnchorF.pas', AnchorSrc('Vcl.AnchorF', 'TVclAnchorF'));
  pFx.Put('fixture\Vcl.GraphicsF.pas', CandidateSrc('Vcl.GraphicsF', 'TThingF', 'VclOnlyF'));
  pFx.Put('fixture\FMX.GraphicsF.pas', CandidateSrc('FMX.GraphicsF', 'TThingF', 'FmxOnlyF'));
  pFx.Put('fixture\LegacyOverrideKit.pas', ScopeSrc('LegacyOverrideKit', 'FMX.GraphicsF, AnchorF', '', 'TLegacyOverrideRoot', 'TVclAnchorF', 'MarkerF', 'TThingF'));
  // Case G: a dotted scope unit never reads the anchor
  pFx.Put('fixture\FMX.AnchorG.pas', AnchorSrc('FMX.AnchorG', 'TFmxAnchorG'));
  pFx.Put('fixture\Vcl.GraphicsG.pas', CandidateSrc('Vcl.GraphicsG', 'TThingG', 'VclOnlyG'));
  pFx.Put('fixture\FMX.GraphicsG.pas', CandidateSrc('FMX.GraphicsG', 'TThingG', 'FmxOnlyG'));
  pFx.Put('fixture\Vcl.ScopeG.pas', ScopeSrc('Vcl.ScopeG', 'FMX.AnchorG', '', 'TDottedScopeRootG', 'TFmxAnchorG', 'MarkerG', 'TThingG'));
  // Case H: the regression, an unanchored legacy unit with a unique FMX weak hit
  pFx.Put('fixture\FMX.TypesH.pas', CandidateSrc('FMX.TypesH', 'TThingH', 'FmxOnlyH'));
  pFx.Put('fixture\Other.WidgetH.pas', CandidateSrc('Other.WidgetH', 'TThingH', 'OtherOnlyH'));
  pFx.Put('fixture\LegacyNoAnchorKit.pas', ScopeSrc('LegacyNoAnchorKit', 'TypesH', '', 'TLegacyNoAnchorRoot', 'TPersistent', 'MarkerH', 'TThingH'));
  // Case I: a dotted non-GUI scope unit takes no GUI candidate on a weak hit
  pFx.Put('fixture\FMX.GraphicsI.pas', CandidateSrc('FMX.GraphicsI', 'TThingI', 'FmxOnlyI'));
  pFx.Put('fixture\Other.WidgetI.pas', CandidateSrc('Other.WidgetI', 'TThingI', 'OtherOnlyI'));
  pFx.Put('fixture\Data.ScopeI.pas', ScopeSrc('Data.ScopeI', 'GraphicsI', '', 'TDataScopeRootI', 'TPersistent', 'MarkerI', 'TThingI'));
end;

/// <summary>The runners' Test-Picks / Test-Declines: three checks of one case on its proptree.</summary>
procedure CheckCase(pRec: TC4Rec; const pCase: TAnchorCase; const pWork, pDb: string);
var
  Code: Integer;
begin
  var Tree: TJSONValue:= PtParse(PtRun(pWork, ['proptree', '--qname', pCase.QName, '--format', 'json', '--db', pDb, '--no-write-back'], Code));
  try
    var Paths: TArray<string>:= PtPaths(Tree);
    var Leaf: TJSONObject:= PtNode(Tree, pCase.Marker);
    var Ids: TArray<string>:= CaseIds(pCase);
    var Seen: string:= 'paths=' + PtLike(Paths, pCase.Marker);
    var Info: string:= 'type=' + PtVal(Leaf, 'type') + ' class_typed=' + PtVal(Leaf, 'is_class_typed');
    if pCase.Picks then
    begin
      pRec.Add(Ids[0], (Leaf <> nil) and PtBoolIs(Leaf, 'is_class_typed', True), Info);
      pRec.Add(Ids[1], PtHas(Paths, pCase.Marker + '.' + pCase.WantChild), Seen);
      pRec.Add(Ids[2], not PtHas(Paths, pCase.Marker + '.' + pCase.WrongChild), Seen);
    end
    else
    begin
      pRec.Add(Ids[0], (Leaf <> nil) and not PtBoolIs(Leaf, 'is_class_typed', True), Info);
      pRec.Add(Ids[1], not PtHas(Paths, pCase.Marker + '.' + pCase.WantChild), Seen);
      pRec.Add(Ids[2], not PtHas(Paths, pCase.Marker + '.' + pCase.WrongChild), Seen);
    end;
  finally
    Tree.Free;
  end;
end;

procedure TDLT4fs12ProptreeFrameworkAnchorTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs12-anchor');
  try
    WriteFixture(Fx);
    var Db: string:= TT4fDb.Guard(Fx.P('anchor.sqlite'));
    var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', Fx.P('fixture'), '--db', Db], '');
    FRec.Add(IdIndex, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + '; ' + R.StdOut);
    for var C: TAnchorCase in Cases do
      CheckCase(FRec, C, Fx.Work, Db);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs12ProptreeFrameworkAnchorTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs12ProptreeFrameworkAnchorTest.T1AnchorCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1AnchorCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs12ProptreeFrameworkAnchorTest);

end.
