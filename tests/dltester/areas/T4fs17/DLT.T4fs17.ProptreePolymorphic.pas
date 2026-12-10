unit DLT.T4fs17.ProptreePolymorphic;

/// <summary>Twin of run_proptree_polymorphic.ps1 (proptree R3, class-accurate concrete polymorphic type resolution): a redeclared property Props must resolve to the queried class's most-derived CONCRETE type and recurse into THAT (never a base type, never another class's type); a bare visibility-only redeclaration must not collapse to the base; an implemented interface that declares the same property name must never leak its unrelated type into a class chain (resolve walk and bridged-ancestry Climb).</summary>
/// <remarks>Twin of run_proptree_polymorphic.ps1, check for check: 21 labels in the runner's order. The fixture PolyFix.pas is written byte for byte from the runner and indexed with the private engine (spawned) into a scratch DB; every `proptree --qname PolyFix.&lt;Class&gt; --format json --db &lt;db&gt; --no-write-back` is a spawned engine run from the scratch folder (stdout only, as the runner's `&amp; $Exe ...` capture). The runner's failure arms (a missing Props node, JSON that does not parse) record the failing label as the runner does. Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-09 DTEST4F: DUnitX is a library unit outside the scratch lint index, as in every other area unit
  DLT.T2c4.Common;

type
  /// <summary>run_proptree_polymorphic.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs17')]
  TDLT4fs17ProptreePolymorphicTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S17PolymorphicCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Process,
  DLT.T3s1.Common;

const
  LabIndex = 'index exits 0';
  LabCbExit = 'TCheckBox: exits 0';
  LabCbParse = 'TCheckBox: --format json parses';
  LabCbType = 'TCheckBox: Props.type == ''TCheckProps''';
  LabCbHas = 'TCheckBox: has ''Props.CheckOnly''';
  LabCbExcl = 'TCheckBox: excludes ''Props.BtnOnly'' (wrong-sibling leaf must NEVER appear)';
  LabBeExit = 'TBtnEdit: exits 0';
  LabBeType = 'TBtnEdit: Props.type == ''TBtnProps''';
  LabBeHas = 'TBtnEdit: has ''Props.BtnOnly''';
  LabBeExcl = 'TBtnEdit: excludes ''Props.CheckOnly''';
  LabExExit = 'TCheckBoxEx: exits 0';
  LabExType = 'TCheckBoxEx: Props.type == ''TCheckProps'' (NOT collapsed to base)';
  LabExHas = 'TCheckBoxEx: has ''Props.CheckOnly''';
  LabIdExit = 'TInterfaceDerived: exits 0';
  LabIdType = 'TInterfaceDerived: Props.type == ''TBaseProps'' (NOT the interface''s ''TWeirdProps'')';
  LabIdHas = 'TInterfaceDerived: has ''Props.Common''';
  LabIdExcl = 'TInterfaceDerived: excludes ''Props.WeirdOnly'' (wrong-class leaf from the interface must NEVER appear)';
  LabBiExit = 'TBridgeInterfaceDerived: exits 0';
  LabBiType = 'TBridgeInterfaceDerived: Props.type == ''TCheckProps'' (via the bridge, NOT the interface''s ''TWeirdProps'')';
  LabBiHas = 'TBridgeInterfaceDerived: has ''Props.CheckOnly''';
  LabBiExcl = 'TBridgeInterfaceDerived: excludes ''Props.WeirdOnly'' (wrong-class leaf from the interface must NEVER appear)';
  Fixture = '''
    unit PolyFix;

    interface

    type
      // --- Scenario 1: sibling concrete redeclarations + a bare covariant
      // redeclaration. -----------------------------------------------------
      TBaseProps = class(TPersistent)
      private
        FCommon: Integer;
      published
        property Common: Integer read FCommon write FCommon;
      end;

      TCheckProps = class(TBaseProps)
      private
        FCheckOnly: Boolean;
      published
        property CheckOnly: Boolean read FCheckOnly write FCheckOnly;
      end;

      TBtnProps = class(TBaseProps)
      private
        FBtnOnly: Boolean;
      published
        property BtnOnly: Boolean read FBtnOnly write FBtnOnly;
      end;

      TBaseEdit = class(TPersistent)
      private
        FBaseEditProps: TBaseProps;
      published
        property Props: TBaseProps read FBaseEditProps write FBaseEditProps;
      end;

      TCheckBox = class(TBaseEdit)
      private
        FCheckBoxProps: TCheckProps;
      published
        property Props: TCheckProps read FCheckBoxProps write FCheckBoxProps;
      end;

      TBtnEdit = class(TBaseEdit)
      private
        FBtnEditProps: TBtnProps;
      published
        property Props: TBtnProps read FBtnEditProps write FBtnEditProps;
      end;

      TCheckBoxEx = class(TCheckBox)
      published
        property Props;   // bare covariant redeclaration -- must resolve to TCheckProps
      end;

      // --- Scenario 2: interface-interposition regression guard. -----------
      TWeirdProps = class(TPersistent)
      private
        FWeirdOnly: Boolean;
      published
        property WeirdOnly: Boolean read FWeirdOnly write FWeirdOnly;
      end;

      IPropsIntf = interface
        ['{12345678-1234-1234-1234-123456789ABC}']
        function GetProps: TWeirdProps;
        property Props: TWeirdProps read GetProps;
      end;

      TPassThrough = class(TBaseEdit)
        // Deliberately does NOT redeclare Props -- a pure pass-through link, so the
        // nearest OWN-CLASS declaration is one hop further up, on TBaseEdit.
      end;

      TInterfaceDerived = class(TPassThrough, IPropsIntf)
      private
        function GetProps: TWeirdProps;
      published
        property Props;   // bare -- must resolve to TBaseProps, NEVER TWeirdProps
      end;

      // --- Scenario 3: interface-interposition regression guard, BRIDGE path. --
      // TBridgeAlias is a type ALIAS (not a 'class(TCheckBox)' declaration) --
      // referencing it as a heritage name leaves the ancestor edge UNRESOLVED, so
      // ResolveInheritedType's scan finds nothing and Walk falls through to
      // ResolveViaBridgedAncestry's Climb, whose OWN (A.Kind = 'class') guard is
      // exercised by IPropsIntf being a second, RESOLVED (but non-class) direct
      // ancestor sitting right alongside the unresolved one.
      TBridgeAlias = TCheckBox;

      TBridgeInterfaceDerived = class(TBridgeAlias, IPropsIntf)
      private
        function GetProps: TWeirdProps;
      published
        property Props;   // bare -- must resolve via the bridge to TCheckProps,
                           // NEVER TWeirdProps (the interposing interface)
      end;

    implementation

    end.
    ''';

type
  /// <summary>One `proptree` run: exit code, the parsed JSON (nil when stdout is not JSON) and its properties by path.</summary>
  TTreeRun = class
  strict private
    FExit: Integer;
    FJson: TJSONValue;
    FByPath: TDictionary<string, string>;
  public
    /// <summary>Runs `proptree --qname pQName --format json --db pDb --no-write-back` in the fixture's scratch folder.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pDb">Scratch DB.</param>
    /// <param name="pQName">Qualified class name.</param>
    constructor Create(pFx: TC4Fx; const pDb, pQName: string);
    /// <summary>Frees the parsed JSON and the path map.</summary>
    destructor Destroy; override;
    /// <summary>Exit code of the run.</summary>
    property ExitCode: Integer read FExit;  // dl:ok property-accessor-name@6b5b -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
    /// <summary>True when stdout parsed as JSON.</summary>
    function Parsed: Boolean;
    /// <summary>The runners' ByPath ContainsKey.</summary>
    /// <param name="pPath">Property path.</param>
    /// <returns>True when the tree holds the path.</returns>
    function Has(const pPath: string): Boolean;
    /// <summary>The runners' ByPath[path].type.</summary>
    /// <param name="pPath">Property path.</param>
    /// <returns>The type text ('' when absent).</returns>
    function TypeOf(const pPath: string): string;
  end;

constructor TTreeRun.Create(pFx: TC4Fx; const pDb, pQName: string);
begin
  inherited Create;
  FByPath:= TDictionary<string, string>.Create;
  var R: TDLProcResult:= TT3.Go(pFx, ['proptree', '--qname', pQName, '--format', 'json', '--db', pDb, '--no-write-back']);
  FExit:= R.ExitCode;
  FJson:= TJSONObject.ParseJSONValue(R.StdOut.Trim);
  if FJson is TJSONObject then
  begin
    var Props: TJSONValue:= FJson.FindValue('properties');
    if Props is TJSONArray then
      for var V: TJSONValue in TJSONArray(Props) do
        FByPath.AddOrSetValue(C4Str(V, 'path'), C4Str(V, 'type'));
  end;
end;

destructor TTreeRun.Destroy;
begin
  FJson.Free;
  FByPath.Free;
  inherited;
end;

function TTreeRun.Parsed: Boolean;
begin
  Result:= FJson is TJSONObject;
end;

function TTreeRun.Has(const pPath: string): Boolean;
begin
  Result:= FByPath.ContainsKey(pPath);
end;

function TTreeRun.TypeOf(const pPath: string): string;
begin
  if not FByPath.TryGetValue(pPath, Result) then
    Result:= '';
end;

/// <summary>The Props-node arm every scenario shares: the type label is recorded, or (no Props node) the runner's '&lt;class&gt;: Props node present' failure, which makes the type label never run.</summary>
procedure TypeArm(pRec: TC4Rec; pTree: TTreeRun; const pClass, pLabel, pWant: string);
begin
  if pTree.Has('Props') then
    pRec.Add(pLabel, pTree.TypeOf('Props') = pWant, 'type=' + pTree.TypeOf('Props'))
  else
    pRec.Add(pClass + ': Props node present', False, '');
end;

procedure TDLT4fs17ProptreePolymorphicTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs17-polytree');
  try
    Fx.Put('fixture\PolyFix.pas', Fixture);
    var Db: string:= Fx.P('polyfix.sqlite');
    var Ri: TC4Res:= Fx.Index(Fx.P('fixture'), Db);
    FRec.Add(LabIndex, Ri.Code = 0, 'exit=' + Ri.Code.ToString + '; ' + Ri.Out);

    var T1: TTreeRun:= TTreeRun.Create(Fx, Db, 'PolyFix.TCheckBox');
    try
      FRec.Add(LabCbExit, T1.ExitCode = 0, 'exit=' + T1.ExitCode.ToString);
      FRec.Add(LabCbParse, T1.Parsed, 'raw=');
      if T1.Parsed then
      begin
        TypeArm(FRec, T1, 'TCheckBox', LabCbType, 'TCheckProps');
        FRec.Add(LabCbHas, T1.Has('Props.CheckOnly'));
        FRec.Add(LabCbExcl, not T1.Has('Props.BtnOnly'));
      end;
    finally
      T1.Free;
    end;

    var T2: TTreeRun:= TTreeRun.Create(Fx, Db, 'PolyFix.TBtnEdit');
    try
      FRec.Add(LabBeExit, T2.ExitCode = 0, 'exit=' + T2.ExitCode.ToString);
      if T2.Parsed then
      begin
        TypeArm(FRec, T2, 'TBtnEdit', LabBeType, 'TBtnProps');
        FRec.Add(LabBeHas, T2.Has('Props.BtnOnly'));
        FRec.Add(LabBeExcl, not T2.Has('Props.CheckOnly'));
      end
      else
        FRec.Add('TBtnEdit: --format json parses', False, 'raw=');
    finally
      T2.Free;
    end;

    var T3: TTreeRun:= TTreeRun.Create(Fx, Db, 'PolyFix.TCheckBoxEx');
    try
      FRec.Add(LabExExit, T3.ExitCode = 0, 'exit=' + T3.ExitCode.ToString);
      if T3.Parsed then
      begin
        TypeArm(FRec, T3, 'TCheckBoxEx', LabExType, 'TCheckProps');
        FRec.Add(LabExHas, T3.Has('Props.CheckOnly'));
      end
      else
        FRec.Add('TCheckBoxEx: --format json parses', False, 'raw=');
    finally  // dl:ok duplicate-code@d89b -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
      T3.Free;
    end;

    var T4: TTreeRun:= TTreeRun.Create(Fx, Db, 'PolyFix.TInterfaceDerived');
    try
      FRec.Add(LabIdExit, T4.ExitCode = 0, 'exit=' + T4.ExitCode.ToString);
      if T4.Parsed then
      begin
        TypeArm(FRec, T4, 'TInterfaceDerived', LabIdType, 'TBaseProps');
        FRec.Add(LabIdHas, T4.Has('Props.Common'));
        FRec.Add(LabIdExcl, not T4.Has('Props.WeirdOnly'));
      end
      else
        FRec.Add('TInterfaceDerived: --format json parses', False, 'raw=');
    finally
      T4.Free;
    end;

    var T5: TTreeRun:= TTreeRun.Create(Fx, Db, 'PolyFix.TBridgeInterfaceDerived');
    try
      FRec.Add(LabBiExit, T5.ExitCode = 0, 'exit=' + T5.ExitCode.ToString);
      if T5.Parsed then
      begin
        TypeArm(FRec, T5, 'TBridgeInterfaceDerived', LabBiType, 'TCheckProps');
        FRec.Add(LabBiHas, T5.Has('Props.CheckOnly'));
        FRec.Add(LabBiExcl, not T5.Has('Props.WeirdOnly'));
      end
      else
        FRec.Add('TBridgeInterfaceDerived: --format json parses', False, 'raw=');
    finally
      T5.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs17ProptreePolymorphicTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs17ProptreePolymorphicTest.T1S17PolymorphicCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S17PolymorphicCheck', [LabIndex, LabCbExit, LabCbParse, LabCbType, LabCbHas, LabCbExcl, LabBeExit, LabBeType, LabBeHas, LabBeExcl,
    LabExExit, LabExType, LabExHas, LabIdExit, LabIdType, LabIdHas, LabIdExcl, LabBiExit, LabBiType, LabBiHas, LabBiExcl]);
  TDUnitX.RegisterTestFixture(TDLT4fs17ProptreePolymorphicTest);

end.
