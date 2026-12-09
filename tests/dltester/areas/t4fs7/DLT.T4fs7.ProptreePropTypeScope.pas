unit DLT.T4fs7.ProptreePropTypeScope;

/// <summary>Twin of run_proptree_prop_type_scope.ps1 (Task 3b, scope-aware property types): once proptree knows a property and its declared type TOKEN,
/// which CLASS does the token name? It is resolved in the unit scope of the class that DECLARES the property, with the Vcl-versus-FMX refusal. Case 1:
/// an ambiguous token (TAmb3b in a Vcl.* and an FMX.* unit) resolves per framework in BOTH directions; case 2: the scope is the DECLARING class's
/// unit, not the queried root's (criterion 7); case 3: a LONE cross-namespace candidate is refused (criterion 5), with a same-namespace control that
/// still expands; case 4: the bridged bare-property path refuses a cross-namespace type too (type stays unknown), with a control; case 5: a Vcl.* class
/// still expands a System.*-typed property; case 6: the ancestor chain still bridges Vcl.* to System.*.</summary>
/// <remarks>Check for check with the runner (31 labels), on a fixture of 20 units written by the twin and indexed into a scratch DB; `proptree --qname
/// ... --format json --no-write-back` is the engine call. Category t4fs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_proptree_prop_type_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs7')]
  TDLT4fs7ProptreePropTypeScopeTest = class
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
    procedure T1ProptreePropTypeScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.Process,
  DLT.T3s1.Common;

const
  ID_INDEX = 'index exits 0';
  ID_1A = 'fixture sanity: TVclHost3b resolves as a class';
  ID_1B = 'TVclHost3b.Thing is class-typed (it must still be recursed into)';
  ID_1C = 'TVclHost3b.Thing expands the VCL TAmb3b (''Thing.MarkVcl3b'' present)';
  ID_1D = 'TVclHost3b.Thing does NOT expand the FMX TAmb3b (''Thing.MarkFmx3b'' absent)';
  ID_1E = 'fixture sanity: TFmxHost3b resolves as a class';
  ID_1F = 'TFmxHost3b.Thing expands the FMX TAmb3b (''Thing.MarkFmx3b'' present)';
  ID_1G = 'TFmxHost3b.Thing does NOT expand the VCL TAmb3b (''Thing.MarkVcl3b'' absent)';
  ID_2A = 'fixture sanity: TZedRoot3b resolves as a class';
  ID_2B = 'fixture sanity: ''Thing'' is inherited from Vcl.Mid3b.TVclMid3b (a DIFFERENT unit from the root)';
  ID_2C = 'TZedRoot3b.Thing expands the VCL TAmb3b (''Thing.MarkVcl3b'' present)';
  ID_2D = 'TZedRoot3b.Thing does NOT expand the FMX TAmb3b';
  ID_2E = 'fixture sanity: TZedRootF3b resolves as a class';
  ID_2F = 'TZedRootF3b.Thing expands the FMX TAmb3b (''Thing.MarkFmx3b'' present) -- same root unit, opposite framework';
  ID_2G = 'TZedRootF3b.Thing does NOT expand the VCL TAmb3b';
  ID_3A = 'fixture sanity: TVclSoleHost3b resolves as a class';
  ID_3B = 'fixture sanity: ''Thing'' is still emitted, typed as written';
  ID_3C = 'Vcl.* class does NOT recurse into the lone FMX.* class (''Thing.SoleMarkFmx3b'' absent)';
  ID_3D = 'the refused leaf degrades to ''scalar'', not to a fabricated type';
  ID_3E = 'control: the SAME shape with a same-namespace lone candidate STILL expands';
  ID_4A = 'fixture sanity: TVclBare3b resolves as a class';
  ID_4B = 'fixture sanity: the bare ''BareMark3b'' leaf is emitted at all';
  ID_4C = 'bare property does NOT take its type from the lone FMX class across the alias edge';
  ID_4D = 'bare property stays ''unknown'' (a genuine decline, not a different guess)';
  ID_4E = 'control: the SAME shape with a same-namespace target STILL bridges the bare type';
  ID_5A = 'fixture sanity: TVclSysHost3b resolves as a class';
  ID_5B = 'TVclSysHost3b.Thing is class-typed';
  ID_5C = 'TVclSysHost3b.Thing expands the System.* class (''Thing.SysMark3b'' present)';
  ID_6A = 'fixture sanity: TVclSysDeriv3b resolves as a class';
  ID_6B = 'Vcl.* class inherits its System.* ancestor''s property across the alias edge';
  ID_6C = 'and that inherited property is attributed to the System.* declarer';

/// <summary>A unit with one class TType (ancestor TObject) whose published property pProp has type pPropType.</summary>
function Cls(const pUnit, pType, pProp, pPropType: string): string;
begin
  Result:= 'unit ' + pUnit + ';'#10#10'interface'#10#10'type'#10'  ' + pType + ' = class(TObject)'#10'  private'#10'    F' + pProp + ': ' + pPropType + ';'#10 +
    '  published'#10'    property ' + pProp + ': ' + pPropType + ' read F' + pProp + ' write F' + pProp + ';'#10'  end;'#10#10'implementation'#10#10'end.'#10;
end;

procedure PutAll(pFx: TC4Fx);
begin
  pFx.Put('fixture\Vcl.Cand3b.pas', Cls('Vcl.Cand3b', 'TAmb3b', 'MarkVcl3b', 'Integer'));
  pFx.Put('fixture\FMX.Cand3b.pas', Cls('FMX.Cand3b', 'TAmb3b', 'MarkFmx3b', 'Integer'));
  pFx.Put('fixture\Vcl.Host3b.pas', Cls('Vcl.Host3b', 'TVclHost3b', 'Thing', 'TAmb3b'));
  pFx.Put('fixture\FMX.Host3b.pas', Cls('FMX.Host3b', 'TFmxHost3b', 'Thing', 'TAmb3b'));
  pFx.Put('fixture\Vcl.Mid3b.pas', Cls('Vcl.Mid3b', 'TVclMid3b', 'Thing', 'TAmb3b'));
  pFx.Put('fixture\FMX.Mid3b.pas', Cls('FMX.Mid3b', 'TFmxMid3b', 'Thing', 'TAmb3b'));
  pFx.Put('fixture\Zed.Root3b.pas', 'unit Zed.Root3b;'#10#10'interface'#10#10'type'#10'  TZedRoot3b  = class(TVclMid3b)'#10'  end;'#10#10 +
    '  TZedRootF3b = class(TFmxMid3b)'#10'  end;'#10#10'implementation'#10#10'end.'#10);
  pFx.Put('fixture\FMX.Sole3b.pas', Cls('FMX.Sole3b', 'TFmxSole3b', 'SoleMarkFmx3b', 'Integer'));
  pFx.Put('fixture\Vcl.SoleHost3b.pas', Cls('Vcl.SoleHost3b', 'TVclSoleHost3b', 'Thing', 'TFmxSole3b'));
  pFx.Put('fixture\Vcl.SoleOk3b.pas', Cls('Vcl.SoleOk3b', 'TVclSoleOk3b', 'SoleMarkOk3b', 'Integer'));
  pFx.Put('fixture\Vcl.SoleOkHost3b.pas', Cls('Vcl.SoleOkHost3b', 'TVclSoleOkHost3b', 'Thing', 'TVclSoleOk3b'));
  pFx.Put('fixture\FMX.BareBase3b.pas', 'unit FMX.BareBase3b;'#10#10'interface'#10#10'type'#10'  TFmxBareMarkType3b = (fbm3bA, fbm3bB);'#10#10 +
    '  TFmxBareBase3b = class(TObject)'#10'  private'#10'    FBareMark3b: TFmxBareMarkType3b;'#10'  published'#10 +
    '    property BareMark3b: TFmxBareMarkType3b read FBareMark3b write FBareMark3b;'#10'  end;'#10#10'implementation'#10#10'end.'#10);
  pFx.Put('fixture\Vcl.Bare3b.pas', 'unit Vcl.Bare3b;'#10#10'interface'#10#10'type'#10'  TBareAlias3b = TFmxBareBase3b;'#10#10 +
    '  TVclBare3b = class(TBareAlias3b)'#10'  published'#10'    property BareMark3b;'#10'  end;'#10#10'implementation'#10#10'end.'#10);
  pFx.Put('fixture\Vcl.BareOkBase3b.pas', 'unit Vcl.BareOkBase3b;'#10#10'interface'#10#10'type'#10'  TVclBareOkMarkType3b = (vbm3bA, vbm3bB);'#10#10 +
    '  TVclBareOkBase3b = class(TObject)'#10'  private'#10'    FBareOkMark3b: TVclBareOkMarkType3b;'#10'  published'#10 +
    '    property BareOkMark3b: TVclBareOkMarkType3b read FBareOkMark3b write FBareOkMark3b;'#10'  end;'#10#10'implementation'#10#10'end.'#10);
  pFx.Put('fixture\Vcl.BareOk3b.pas', 'unit Vcl.BareOk3b;'#10#10'interface'#10#10'type'#10'  TBareOkAlias3b = TVclBareOkBase3b;'#10#10 +
    '  TVclBareOk3b = class(TBareOkAlias3b)'#10'  published'#10'    property BareOkMark3b;'#10'  end;'#10#10'implementation'#10#10'end.'#10);
  pFx.Put('fixture\System.Cand3b.pas', Cls('System.Cand3b', 'TSysOnly3b', 'SysMark3b', 'Integer'));
  pFx.Put('fixture\Vcl.SysHost3b.pas', Cls('Vcl.SysHost3b', 'TVclSysHost3b', 'Thing', 'TSysOnly3b'));
  pFx.Put('fixture\System.Base3b.pas', Cls('System.Base3b', 'TSysBase3b', 'SysBaseMark3b', 'Integer'));
  pFx.Put('fixture\Vcl.SysDeriv3b.pas', 'unit Vcl.SysDeriv3b;'#10#10'interface'#10#10'type'#10'  TSysAlias3b = TSysBase3b;'#10#10 +
    '  TVclSysDeriv3b = class(TSysAlias3b)'#10'  end;'#10#10'implementation'#10#10'end.'#10);
end;

/// <summary>The runner's Get-Tree: `proptree --qname pQName --format json --no-write-back` parsed; nil when there is no output.</summary>
function Tree(pFx: TC4Fx; const pDb, pQName: string): TJSONObject;
begin
  Result:= nil;
  var R: TDLProcResult:= TT3.Go(pFx, ['proptree', '--qname', pQName, '--format', 'json', '--db', pDb, '--no-write-back']);
  if R.StdOut.Trim = '' then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  if J is TJSONObject then
    Result:= TJSONObject(J)
  else
    J.Free;
end;

/// <summary>The runner's Get-Leaf: the properties[] entry whose path is pPath; nil when absent.</summary>
function Leaf(pTree: TJSONObject; const pPath: string): TJSONObject;
begin
  Result:= nil;
  if pTree = nil then
    Exit;
  for var O: TJSONObject in C4Objs(pTree, 'properties') do
    if C4Str(O, 'path') = pPath then
      Exit(O);
end;

/// <summary>The runner's Get-Paths: every property path, comma-joined; '&lt;no tree&gt;' without a tree.</summary>
function Paths(pTree: TJSONObject): string;
begin
  if pTree = nil then
    Exit('<no tree>');
  Result:= '';
  for var O: TJSONObject in C4Objs(pTree, 'properties') do
    Result:= Result + (if Result = '' then '' else ', ') + C4Str(O, 'path');
end;

function Flag(pO: TJSONObject; const pKey: string; pWant: Boolean): Boolean;
begin
  Result:= False;
  if pO = nil then
    Exit;
  var V: TJSONValue:= pO.GetValue(pKey);
  Result:= (if pWant then V is TJSONTrue else V is TJSONFalse);
end;

function Root(pTree: TJSONObject; const pType: string): Boolean;
begin
  Result:= (pTree <> nil) and (C4Str(pTree, 'root_type') = pType);
end;

procedure TDLT4fs7ProptreePropTypeScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs7pts');
  try
    PutAll(Fx);
    var Db: string:= Fx.P('proptypescope.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('fixture'), '--db', Db]);
    FRec.Add(ID_INDEX, Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    // case 1
    var T1v: TJSONObject:= Tree(Fx, Db, 'Vcl.Host3b.TVclHost3b');
    var T1f: TJSONObject:= Tree(Fx, Db, 'FMX.Host3b.TFmxHost3b');
    // case 2
    var T2v: TJSONObject:= Tree(Fx, Db, 'Zed.Root3b.TZedRoot3b');
    var T2f: TJSONObject:= Tree(Fx, Db, 'Zed.Root3b.TZedRootF3b');
    // case 3
    var T3: TJSONObject:= Tree(Fx, Db, 'Vcl.SoleHost3b.TVclSoleHost3b');
    var T3ok: TJSONObject:= Tree(Fx, Db, 'Vcl.SoleOkHost3b.TVclSoleOkHost3b');
    // case 4
    var T4: TJSONObject:= Tree(Fx, Db, 'Vcl.Bare3b.TVclBare3b');
    var T4ok: TJSONObject:= Tree(Fx, Db, 'Vcl.BareOk3b.TVclBareOk3b');
    // case 5 / 6
    var T5: TJSONObject:= Tree(Fx, Db, 'Vcl.SysHost3b.TVclSysHost3b');
    var T6: TJSONObject:= Tree(Fx, Db, 'Vcl.SysDeriv3b.TVclSysDeriv3b');
    try
      FRec.Add(ID_1A, Root(T1v, 'TVclHost3b'));
      var Thing1: TJSONObject:= Leaf(T1v, 'Thing');
      FRec.Add(ID_1B, Flag(Thing1, 'is_class_typed', True), (if Thing1 = nil then 'no leaf' else C4Str(Thing1, 'type')));
      FRec.Add(ID_1C, Leaf(T1v, 'Thing.MarkVcl3b') <> nil, 'paths=' + Paths(T1v));
      FRec.Add(ID_1D, Leaf(T1v, 'Thing.MarkFmx3b') = nil, 'paths=' + Paths(T1v));
      FRec.Add(ID_1E, Root(T1f, 'TFmxHost3b'));
      FRec.Add(ID_1F, Leaf(T1f, 'Thing.MarkFmx3b') <> nil, 'paths=' + Paths(T1f));
      FRec.Add(ID_1G, Leaf(T1f, 'Thing.MarkVcl3b') = nil, 'paths=' + Paths(T1f));
      FRec.Add(ID_2A, Root(T2v, 'TZedRoot3b'));
      var Thing2: TJSONObject:= Leaf(T2v, 'Thing');
      FRec.Add(ID_2B, (Thing2 <> nil) and (C4Str(Thing2, 'declared_in') = 'Vcl.Mid3b.TVclMid3b'), (if Thing2 = nil then 'no leaf' else C4Str(Thing2, 'declared_in')));
      FRec.Add(ID_2C, Leaf(T2v, 'Thing.MarkVcl3b') <> nil, 'paths=' + Paths(T2v));
      FRec.Add(ID_2D, Leaf(T2v, 'Thing.MarkFmx3b') = nil, 'paths=' + Paths(T2v));
      FRec.Add(ID_2E, Root(T2f, 'TZedRootF3b'));
      FRec.Add(ID_2F, Leaf(T2f, 'Thing.MarkFmx3b') <> nil, 'paths=' + Paths(T2f));
      FRec.Add(ID_2G, Leaf(T2f, 'Thing.MarkVcl3b') = nil, 'paths=' + Paths(T2f));
      FRec.Add(ID_3A, Root(T3, 'TVclSoleHost3b'));
      var Thing3: TJSONObject:= Leaf(T3, 'Thing');
      FRec.Add(ID_3B, (Thing3 <> nil) and (C4Str(Thing3, 'type') = 'TFmxSole3b'), (if Thing3 = nil then 'no leaf' else C4Str(Thing3, 'type')));
      FRec.Add(ID_3C, Leaf(T3, 'Thing.SoleMarkFmx3b') = nil, 'paths=' + Paths(T3));
      FRec.Add(ID_3D, (Thing3 <> nil) and (C4Str(Thing3, 'kind') = 'scalar') and Flag(Thing3, 'is_class_typed', False), (if Thing3 = nil then 'no leaf' else C4Str(Thing3, 'kind')));
      FRec.Add(ID_3E, Leaf(T3ok, 'Thing.SoleMarkOk3b') <> nil, 'paths=' + Paths(T3ok));
      FRec.Add(ID_4A, Root(T4, 'TVclBare3b'));
      var Bare4: TJSONObject:= Leaf(T4, 'BareMark3b');
      FRec.Add(ID_4B, Bare4 <> nil, 'paths=' + Paths(T4));
      FRec.Add(ID_4C, (Bare4 <> nil) and (C4Str(Bare4, 'type') <> 'TFmxBareMarkType3b'), (if Bare4 = nil then 'no leaf' else C4Str(Bare4, 'type')));
      FRec.Add(ID_4D, (Bare4 <> nil) and (C4Str(Bare4, 'type') = 'unknown'), (if Bare4 = nil then 'no leaf' else C4Str(Bare4, 'type')));
      var Bare4ok: TJSONObject:= Leaf(T4ok, 'BareOkMark3b');
      FRec.Add(ID_4E, (Bare4ok <> nil) and (C4Str(Bare4ok, 'type') = 'TVclBareOkMarkType3b'), (if Bare4ok = nil then 'no leaf' else C4Str(Bare4ok, 'type')));
      FRec.Add(ID_5A, Root(T5, 'TVclSysHost3b'));
      var Thing5: TJSONObject:= Leaf(T5, 'Thing');
      FRec.Add(ID_5B, Flag(Thing5, 'is_class_typed', True), (if Thing5 = nil then 'no leaf' else C4Str(Thing5, 'type')));
      FRec.Add(ID_5C, Leaf(T5, 'Thing.SysMark3b') <> nil, 'paths=' + Paths(T5));
      FRec.Add(ID_6A, Root(T6, 'TVclSysDeriv3b'));
      var Sys6: TJSONObject:= Leaf(T6, 'SysBaseMark3b');
      FRec.Add(ID_6B, Sys6 <> nil, 'paths=' + Paths(T6));
      FRec.Add(ID_6C, (Sys6 <> nil) and (C4Str(Sys6, 'declared_in') = 'System.Base3b.TSysBase3b'), (if Sys6 = nil then 'no leaf' else C4Str(Sys6, 'declared_in')));
    finally
      for var T: TJSONObject in [T1v, T1f, T2v, T2f, T3, T3ok, T4, T4ok, T5, T6] do
        T.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs7ProptreePropTypeScopeTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs7ProptreePropTypeScopeTest.T1ProptreePropTypeScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1ProptreePropTypeScopeCheck', [ID_INDEX, ID_1A, ID_1B, ID_1C, ID_1D, ID_1E, ID_1F, ID_1G, ID_2A, ID_2B, ID_2C, ID_2D, ID_2E, ID_2F, ID_2G,
    ID_3A, ID_3B, ID_3C, ID_3D, ID_3E, ID_4A, ID_4B, ID_4C, ID_4D, ID_4E, ID_5A, ID_5B, ID_5C, ID_6A, ID_6B, ID_6C]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs7ProptreePropTypeScopeTest);

end.
