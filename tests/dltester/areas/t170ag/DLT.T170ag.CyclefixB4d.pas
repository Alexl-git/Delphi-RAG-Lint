unit DLT.T170ag.CyclefixB4d;

/// <summary>The F5 base-class recipe of `cycles --plan` accepts an INHERITING class `TX = class(TAnc[, I1, ...])` when the direct
/// ancestor is declared OUTSIDE the cycle (a project unit that is no member of the group, or the platform library); it refuses an
/// ancestor inside the cycle, a library ancestor with --library-db none, a published property of a {$R *.dfm} unit and ClassParent.</summary>
/// <remarks>Twin of the retired tests\autotest\run_cyclefix_b4d.ps1: 45 checks -> 45 tests, check for check (the runner has 11
/// Check lines; the accepted / refused helpers expand to 45 at run time). Every case is a copy of docs\examples\circular-uses-demo
/// carrying the B4-b plain field in Customers.pas and Orders.pas / Base.pas edited by text substitution. The script runs once in
/// [SetupFixture] into a TC4Rec. The inheritslib case passes the REAL platform library DB (read only, size and stamp compared);
/// when it is absent the three-line case records SKIP text. Category t170ag.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_b4d.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ag')]
  TDLT170agCyclefixB4dTest = class
  strict private
    FRec: TC4Rec;
    FSkipLib: string;
    function NewCase(const pTag: string; pCustomers, pOrders: TFunc<string, string>; const pExtra: array of string): TC4Fx;
    function GetPlan(pFx: TC4Fx; const pLib: string; out pCode: Integer): string;
    procedure Accepted(const pTag: string; pOrders: TFunc<string, string>; const pExtra: array of string;
      const pExpect: array of string; const pLib: string);
    procedure Refused(const pTag: string; pCustomers, pOrders: TFunc<string, string>; const pExtra: array of string;
      const pSiteFile, pWord: string);
  public
    /// <summary>Runs the whole runner script once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT170agCyclefixB4dCheck(const pId: string);
  end;

implementation

uses
  System.StrUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T170ag.Common;

const
  BASE_PAS = 'unit Base;'#10#10'// B4-d fixture: the ancestor of TOrder, declared OUTSIDE the cycle.'#10#10'interface'#10#10'type'#10 +
    '  /// <summary>Describes an entity.</summary>'#10'  IDescribable = interface'#10 +
    '    [''{B4D00001-0000-4000-8000-000000000001}'']'#10'    function Describe: string;'#10'  end;'#10#10 +
    '  /// <summary>Ancestor with a tag; carries the IInterface methods without reference'#10 +
    '  /// counting so a descendant may list interfaces.</summary>'#10'  TEntity = class(TObject, IInterface)'#10 +
    '  protected'#10'    FTag: string;'#10'    function QueryInterface(const IID: TGUID; out Obj): HResult; stdcall;'#10 +
    '    function _AddRef: Integer; stdcall;'#10'    function _Release: Integer; stdcall;'#10'  public'#10 +
    '    property Tag: string read FTag;'#10'  end;'#10#10'implementation'#10#10 +
    'function TEntity.QueryInterface(const IID: TGUID; out Obj): HResult;'#10'begin'#10 +
    '  if GetInterface(IID, Obj) then Result := 0 else Result := E_NOINTERFACE;'#10'end;'#10#10 +
    'function TEntity._AddRef: Integer;'#10'begin'#10'  Result := -1;'#10'end;'#10#10 +
    'function TEntity._Release: Integer;'#10'begin'#10'  Result := -1;'#10'end;'#10#10'end.'#10;

function Ids: TArray<string>;
  procedure Acc(const pTag: string; pExpects: Integer);
  begin
    Result:= Result + [pTag + ' a0', pTag + ' a1', pTag + ' a2', pTag + ' a3'];
    for var K: Integer:= 0 to pExpects - 1 do
      Result:= Result + [pTag + ' a' + IntToStr(4 + K)];  // dl:ok magic-literal@44d4 -- TESTCONVAG: scripted-fixture index / count literal of a twin that mirrors the runner check by check; a named constant would hide the runner correspondence
  end;
  procedure Ref(const pTag: string; pWord: Boolean);
  begin
    Result:= Result + [pTag + ' ctl', pTag + ' r0', pTag + ' r1', pTag + ' r2'];
    if pWord then
      Result:= Result + [pTag + ' r3'];
    Result:= Result + [pTag + ' r4'];
  end;
begin
  Result:= ['plain a0', 'plain c9'];
  Acc('inherits', 3);
  Acc('inheritsiface', 2);
  Acc('inheritslib', 2);
  Ref('anccycle', True);
  Ref('anclibnone', True);
  Ref('dfm', True);
  Ref('classparent', True);
end;

function AddField(pT: string): string;
begin
  Result:= TAg.Once(pT, '    FOrders: TArray<TOrder>;   { references TOrder from Orders -> forces the uses }'#10,
    '    FOrders: TArray<TOrder>;   { references TOrder from Orders -> forces the uses }'#10'    FLast  : TOrder;'#10);
  Result:= TAg.Once(Result, '  FOrders[High(FOrders)] := AOrder;'#10, '  FOrders[High(FOrders)] := AOrder;'#10'  FLast := AOrder;'#10);
  Result:= TAg.Once(Result, '  Result := Length(FOrders);'#10,
    '  Result := Length(FOrders);'#10'  if Assigned(FLast) then Result := Result + FLast.Id - FLast.Id;'#10);
end;

function Inherits(pT: string): string;
begin
  Result:= TAg.Once(pT, 'interface'#10#10'type', 'interface'#10#10'uses'#10'  Base;'#10#10'type');
  Result:= TAg.Once(Result, '  TOrder = class'#10, '  TOrder = class(TEntity)'#10);
  Result:= TAg.Once(Result, '  FId          := AId;'#10, '  FId          := AId;'#10'  FTag         := ''order'';'#10);
end;

function InheritsIface(pT: string): string;
begin
  Result:= TAg.Once(Inherits(pT), '  TOrder = class(TEntity)'#10, '  TOrder = class(TEntity, IDescribable)'#10);
end;

function InheritsLib(pT: string): string;
begin
  Result:= TAg.Once(pT, 'interface'#10#10'type', 'interface'#10#10'uses'#10'  System.Classes;'#10#10'type');
  Result:= TAg.Once(Result, '  TOrder = class'#10, '  TOrder = class(TPersistent)'#10);
end;

function TDLT170agCyclefixB4dTest.NewCase(const pTag: string; pCustomers, pOrders: TFunc<string, string>;  // dl:ok method-could-be-static@f231 -- TESTCONVAG: the twin keeps the runner script shape (one helper per runner function) so twin and runner read side by side
  const pExtra: array of string): TC4Fx;
begin
  Result:= TC4Fx.Create(pTag);
  var Demo: string:= TDLPaths.Repo('docs\examples\circular-uses-demo');
  for var F: string in TDirectory.GetFiles(Demo, '*.pas') do
    TFile.Copy(F, Result.P(TPath.GetFileName(F)), True);
  if Assigned(pCustomers) then
    Result.Put('Customers.pas', pCustomers(TAg.Lf(Result.Text('Customers.pas'))));
  if Assigned(pOrders) then
    Result.Put('Orders.pas', pOrders(TAg.Lf(Result.Text('Orders.pas'))));
  var Units: TArray<string>:= ['Customers', 'Orders'];
  var K: Integer:= 0;
  while K < Length(pExtra) do
  begin
    Result.Put(pExtra[K], pExtra[K + 1]);
    var U: string:= ChangeFileExt(pExtra[K], '');
    if (U <> 'Customers') and (U <> 'Orders') then
      Units:= Units + [U];
    Inc(K, 2);
  end;
  var UsesText: string:= '';
  var Refs: string:= '';
  for var U: string in Units do
  begin
    if UsesText <> '' then
      UsesText:= UsesText + ','#10;  // dl:ok concat-in-loop@cc4c -- TESTCONVAG: a handful of short fixture lines (at most 8 iterations), no performance concern
    UsesText:= UsesText + '  ' + U + ' in ''' + U + '.pas''';
    if Refs <> '' then
      Refs:= Refs + #10;  // dl:ok concat-in-loop@2def -- TESTCONVAG: a handful of short fixture lines (at most 8 iterations), no performance concern
    Refs:= Refs + '    <DCCReference Include="' + U + '.pas"/>';
  end;
  Result.Put('Demo.dpr', 'program Demo;'#10#10'uses'#10 + UsesText + ';'#10#10'begin'#10'end.'#10);
  Result.Put('Demo.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '  <PropertyGroup><MainSource>Demo.dpr</MainSource></PropertyGroup>'#10 +
    '  <ItemGroup>'#10'    <DelphiCompile Include="Demo.dpr"><MainSource>MainSource</MainSource></DelphiCompile>'#10 +
    Refs + #10'  </ItemGroup>'#10'</Project>'#10);
end;

function TDLT170agCyclefixB4dTest.GetPlan(pFx: TC4Fx; const pLib: string; out pCode: Integer): string;  // dl:ok method-could-be-static@f8fa -- TESTCONVAG: the twin keeps the runner script shape (one helper per runner function) so twin and runner read side by side
begin
  pFx.IndexProject(pFx.P('Demo.dproj'));
  pFx.OutOnly:= True;
  var R: TC4Res:= pFx.Run(['cycles', '--db', pFx.Db, '--plan', '--library-db', pLib]);
  pCode:= R.Code;
  Result:= R.Out;
end;

procedure TDLT170agCyclefixB4dTest.Accepted(const pTag: string; pOrders: TFunc<string, string>; const pExtra: array of string;
  const pExpect: array of string; const pLib: string);
begin
  var Fx: TC4Fx:= NewCase(pTag, AddField, pOrders, pExtra);
  try
    var LibStamp: string:= TAg.Stamp(pLib);
    var Code: Integer;
    var T: string:= GetPlan(Fx, pLib, Code);
    FRec.Add(pTag + ' a0', (Code = 0) and (TAg.Stamp(pLib) = LibStamp), 'exit=' + IntToStr(Code) + ' (library DB stamp unchanged: ' + LibStamp + ')');
    var Bad: string:= TAg.Line(T, 'refused: base-class');
    FRec.Add(pTag + ' a1', Bad = '', Bad);
    FRec.Add(pTag + ' a2', not T.Contains('refused: '), 'a refusal in the plan');
    FRec.Add(pTag + ' a3', TAg.Rx(T, 'FLast\s*:\s*TOrderBase;'), 'FLast : TOrderBase missing');
    for var K: Integer:= 0 to High(pExpect) do
      FRec.Add(pTag + ' a' + IntToStr(4 + K), T.Contains(pExpect[K]), 'missing: ' + pExpect[K]);  // dl:ok magic-literal@82df -- TESTCONVAG: scripted-fixture index / count literal of a twin that mirrors the runner check by check; a named constant would hide the runner correspondence
  finally
    Fx.Free;
  end;
end;

procedure TDLT170agCyclefixB4dTest.Refused(const pTag: string; pCustomers, pOrders: TFunc<string, string>;
  const pExtra: array of string; const pSiteFile, pWord: string);
begin
  var Fx: TC4Fx:= NewCase(pTag, pCustomers, pOrders, pExtra);
  try
    var Line: Integer:= TAg.MarkerLine(Fx.P(pSiteFile), '{BAD}');
    FRec.Add(pTag + ' ctl', Line > 0, 'line=' + IntToStr(Line));
    var Code: Integer;
    var T: string:= GetPlan(Fx, 'none', Code);
    FRec.Add(pTag + ' r0', Code = 0, 'exit=' + IntToStr(Code));
    var Ref: string:= TAg.Line(T, '`TOrder` \(class.*refused: base-class');
    FRec.Add(pTag + ' r1', Ref <> '', 'no base-class refusal for TOrder');
    FRec.Add(pTag + ' r2', Ref.Contains('refused: base-class -- `' + pSiteFile + ':' + IntToStr(Line) + '`'), Ref);
    FRec.Add(pTag + ' r3', Ref.Contains(pWord), Ref);
    FRec.Add(pTag + ' r4', not TAg.Rx(T, 'TOrder = class\(TOrderBase'), 'TOrder got a base class');
  finally
    Fx.Free;
  end;
end;

procedure TDLT170agCyclefixB4dTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkipLib:= '';
  var Fx: TC4Fx:= NewCase('plain', AddField, nil, []);
  try
    var Code: Integer;
    var T: string:= GetPlan(Fx, 'none', Code);
    FRec.Add('plain a0', (Code = 0) and not T.Contains('refused: ') and TAg.Rx(T, 'TOrder = class\(TOrderBase\)'), T);
    FRec.Add('plain c9', TAg.Rx(T, '(?m)^  cuts    : the INTERFACE coupling of this cycle \(Part A: extract base classes into new leaf units\)\r?$') and
      not TAg.Rx(T, 'Part A: move globals into new leaf units\)'), 'Fix it line');
  finally
    Fx.Free;
  end;
  Accepted('inherits', Inherits, ['Base.pas', BASE_PAS], ['TOrder = class(TOrderBase)', 'TOrderBase = class(TEntity)',
    '`TOrder` stays in `Orders.pas` and becomes `TOrder = class(TOrderBase)`'], 'none');
  Accepted('inheritsiface', InheritsIface, ['Base.pas', BASE_PAS], ['TOrder = class(TOrderBase, IDescribable)',
    'TOrderBase = class(TEntity)'], 'none');
  if TFile.Exists(AG_LIBRARY_WIN64) then
  begin
    Accepted('inheritslib', InheritsLib, [], ['TOrder = class(TOrderBase)', 'TOrderBase = class(TPersistent)'], AG_LIBRARY_WIN64);
  end
  else
  begin
    FSkipLib:= 'SKIP: no platform library DB at ' + AG_LIBRARY_WIN64;
    for var K: Integer:= 0 to 5 do  // dl:ok magic-literal@7147 -- TESTCONVAG: scripted-fixture index / count literal of a twin that mirrors the runner check by check; a named constant would hide the runner correspondence
      FRec.Add('inheritslib a' + IntToStr(K), True, FSkipLib);
  end;
  Refused('anccycle', AddField, function(pT: string): string
    begin
      Result:= TAg.Once(pT, 'type'#10'  /// <summary>An order.', 'type'#10'  TOrderRoot = class'#10'  end;'#10#10'  /// <summary>An order.');
      Result:= TAg.Once(Result, '  TOrder = class'#10, '  TOrder = class(TOrderRoot) {BAD}'#10);
    end, [], 'Orders.pas', 'TOrderRoot');
  Refused('anclibnone', AddField, function(pT: string): string
    begin
      Result:= TAg.Once(InheritsLib(pT), '  TOrder = class(TPersistent)'#10, '  TOrder = class(TPersistent) {BAD}'#10);
    end, [], 'Orders.pas', '--library-db');
  Refused('dfm', AddField, function(pT: string): string
    begin
      Result:= TAg.Once(Inherits(pT), '    function Describe: string;'#10'    property Id: Integer read FId;'#10,
        '    function Describe: string;'#10'  published'#10'    property Id: Integer read FId; {BAD}'#10);
      Result:= TAg.Once(Result, 'implementation'#10#10'uses', 'implementation'#10#10'{$R *.dfm}'#10#10'uses');
    end, ['Base.pas', BASE_PAS], 'Orders.pas', 'published');
  Refused('classparent', AddField, function(pT: string): string
    begin
      Result:= TAg.Once(Inherits(pT), '  { reaches back into Customers to read the customer''s name }'#10,
        '  if ClassParent = nil then Result := ''''; {BAD}'#10'  { reaches back into Customers to read the customer''s name }'#10);
    end, ['Base.pas', BASE_PAS], 'Orders.pas', 'ClassParent');
end;

procedure TDLT170agCyclefixB4dTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170agCyclefixB4dTest.TT170agCyclefixB4dCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT170agCyclefixB4dCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT170agCyclefixB4dTest);

end.
