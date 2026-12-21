unit DLT.V210dprojmembers.Own;

/// <summary>2.1 N28: the index stores what the .dproj names (project_settings, setting DCCReference), so a unit that only the
/// .dproj names, alone in a folder outside the project, is an own unit of Project Explorer.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common,
  DRagLint.Explorer.Types;

type
  /// <summary>Project membership as the .dproj states it, from the index to the explorer.</summary>
  [TestFixture]
  [Category('v210dprojmembers')]
  TDLDprojMembersTest = class
  strict private
    FFx: TT4e7Fx;
    FModel: TExplorerModel;
    procedure WriteProject(const pRefs: array of string);
    procedure Index;
    function Has(const pName: string): Boolean;
    function StoredRefs: string;
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The .dproj list lands in project_settings (setting DCCReference) as full paths, in .dproj order, on the .dpr.</summary>
    [Test] procedure DprojListIsStored;
    /// <summary>A unit that only the .dproj names, alone in a folder outside the project, is own; a unit that is only used from
    /// another folder stays out (positive control).</summary>
    [Test] procedure DprojOnlyUnitOutsideIsOwn;
    /// <summary>An edit of the .dproj alone reaches the stored list on an incremental run.</summary>
    [Test] procedure DprojEditReachesTheIndex;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.Explorer.Store;

const
  DB_NAME = 'Shop.sqlite';
  LEFT_OUT_OTHER = 1;

function UnitText(const pName, pUses: string): string;
begin
  Result:= 'unit ' + pName + ';'#10'interface'#10 + pUses + #10'implementation'#10'end.'#10;
end;

procedure TDLDprojMembersTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210dprojmembers');
end;

procedure TDLDprojMembersTest.TearDown;
begin
  FFx.Free;
end;

procedure TDLDprojMembersTest.WriteProject(const pRefs: array of string);
begin
  var Refs:= '';
  for var R in pRefs do
    Refs:= Refs + '<DCCReference Include="' + R + '"/>';
  FFx.Put('src\Shop.dpr', 'program Shop;'#10'uses'#10'  Shop.Types in ''Shop.Types.pas'';'#10'begin'#10'end.'#10);
  FFx.Put('src\Shop.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup>' +
    '<MainSource>Shop.dpr</MainSource><DCC_UnitSearchPath>..\other</DCC_UnitSearchPath></PropertyGroup>' +
    '<ItemGroup><DelphiCompile Include="Shop.dpr"><MainSource>MainSource</MainSource></DelphiCompile>' + Refs +
    '</ItemGroup></Project>'#10);
  FFx.Put('src\Shop.Types.pas', UnitText('Shop.Types', 'uses Other;'));
  FFx.Put('lonely\Shop.Lonely.pas', UnitText('Shop.Lonely', ''));
  FFx.Put('lonely2\Shop.Lonely2.pas', UnitText('Shop.Lonely2', ''));
  FFx.Put('other\Other.pas', UnitText('Other', ''));
end;

procedure TDLDprojMembersTest.Index;
begin
  var Res:= FFx.IndexProj(FFx.P('src\Shop.dproj'), FFx.P(DB_NAME), ['--library-db', 'none']);
  Assert.AreEqual(0, Res.Code, Res.Out);
  FModel:= LoadExplorerModel(FFx.P(DB_NAME));
end;

function TDLDprojMembersTest.Has(const pName: string): Boolean;
begin
  Result:= False;
  for var Item in FModel.Units do
    Result:= Result or (Item.Name = pName);
end;

{ the stored DCCReference values, lower case, joined by '|', each relative to the scratch root }
function TDLDprojMembersTest.StoredRefs: string;
begin
  var Res:= FFx.Run(['sql', '--db', FFx.P(DB_NAME), '--json', '--query',
    'SELECT p.value FROM project_settings p JOIN files f ON f.id = p.file_id WHERE p.setting = ''DCCReference'' ' +
    'AND f.path LIKE ''%Shop.dpr'' ORDER BY p.ordinal']);
  Assert.AreEqual(0, Res.Code, Res.Out);
  Result:= '';
  var Root:= LowerCase(IncludeTrailingPathDelimiter(FFx.P('')));
  for var Line in TT4e7.Lines(Res.Out) do
  begin
    var Pos1:= Pos('.pas"', LowerCase(Line));
    if Pos1 = 0 then
      Continue;
    var Value:= LowerCase(Line).Replace('\\', '\');
    var At:= Pos(Root, Value);
    Assert.IsTrue(At > 0, 'a full path under the scratch root: ' + Line);
    Value:= Copy(Value, At + Length(Root), MaxInt);
    Value:= Copy(Value, 1, Pos('.pas"', Value) + 3);
    Result:= Result + (if Result = '' then '' else '|') + Value;
  end;
end;

procedure TDLDprojMembersTest.DprojListIsStored;
begin
  WriteProject(['Shop.Types.pas', '..\lonely\Shop.Lonely.pas']);
  Index;
  Assert.AreEqual('src\shop.types.pas|lonely\shop.lonely.pas', StoredRefs);
end;

procedure TDLDprojMembersTest.DprojOnlyUnitOutsideIsOwn;
begin
  WriteProject(['Shop.Types.pas', '..\lonely\Shop.Lonely.pas']);
  Index;
  Assert.IsTrue(Has('Shop.Types'), 'control: named in the .dpr');
  Assert.IsTrue(Has('Shop.Lonely'), 'named only in the .dproj, alone outside the project folder');
  Assert.IsFalse(Has('Other'), 'control: only used, from another folder');
  Assert.AreEqual(LEFT_OUT_OTHER, FModel.LeftOut, 'Other is the one left out');
end;

procedure TDLDprojMembersTest.DprojEditReachesTheIndex;
begin
  WriteProject(['Shop.Types.pas', '..\lonely\Shop.Lonely.pas']);
  Index;
  Assert.IsFalse(Has('Shop.Lonely2'), 'control: not named yet');
  Sleep(1100); { a new mtime second: the incremental run must see the edit }
  FFx.Put('src\Shop.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup>' +
    '<MainSource>Shop.dpr</MainSource><DCC_UnitSearchPath>..\other</DCC_UnitSearchPath></PropertyGroup>' +
    '<ItemGroup><DelphiCompile Include="Shop.dpr"><MainSource>MainSource</MainSource></DelphiCompile>' +
    '<DCCReference Include="Shop.Types.pas"/><DCCReference Include="..\lonely\Shop.Lonely.pas"/>' +
    '<DCCReference Include="..\lonely2\Shop.Lonely2.pas"/></ItemGroup></Project>'#10);
  Index;
  Assert.AreEqual('src\shop.types.pas|lonely\shop.lonely.pas|lonely2\shop.lonely2.pas', StoredRefs, 'the edited list');
  Assert.IsTrue(Has('Shop.Lonely2'), 'named by the edited .dproj');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDprojMembersTest);

end.
