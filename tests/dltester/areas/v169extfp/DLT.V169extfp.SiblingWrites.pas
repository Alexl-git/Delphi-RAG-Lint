unit DLT.V169extfp.SiblingWrites;

/// <summary>1.69 EXT-FP: read-never-assigned over a unit two projects list (ORM3 SERVER 1.53: ClosingMicronite, data_dir
/// ..., read by SERVER, written only by CLIENT), each project in its own index.</summary>
/// <remarks>P1 reads every global, P2 writes them in the shapes the rule accepts as a write in its own project:
/// an assignment, a var argument, an address, SetLength. The controls must stay reported: never written, passed by
/// value only, and a same-named LOCAL of P2 passed by var. Category v169extfp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>Two projects, two indexes, one shared unit; lint-all of P1.</summary>
  [TestFixture]
  [Category('v169extfp')]
  TDLV169ExtFpSiblingWritesTest = class
  strict private
    FFx : TC4Fx;
    FAll: TArray<TTwinFind>;
    function Reported(const pName: string): Boolean;
    procedure PutProject(const pName, pMain, pMainText: string);
  public
    /// <summary>Writes both projects, indexes each into its own DB and lints P1 once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>`GDirect:= 1` in the sibling silences (the 1.53 shape; fixed in 1.54, guard).</summary>
    [Test] procedure AssignedInSibling_Silent;
    /// <summary>`FillIt(GArg)` with a var parameter in the sibling silences.</summary>
    [Test] procedure VarArgumentInSibling_Silent;
    /// <summary>`P:= @GAddr` in the sibling silences.</summary>
    [Test] procedure AddressTakenInSibling_Silent;
    /// <summary>`SetLength(GLen, 3)` in the sibling silences.</summary>
    [Test] procedure SetLengthInSibling_Silent;
    /// <summary>`FillIt(O.PubField)` on a shared class in the sibling silences the field.</summary>
    [Test] procedure FieldByVarInSibling_Silent;
    /// <summary>Control: written nowhere, reported.</summary>
    [Test] procedure NeverWritten_Reported;
    /// <summary>Control: the sibling passes it by value only, reported.</summary>
    [Test] procedure ByValueInSibling_Reported;
    /// <summary>Control: the sibling fills a LOCAL of the same name, reported.</summary>
    [Test] procedure SiblingLocalOfSameName_Reported;
  end;

implementation

uses
  System.SysUtils;

const
  SHARED_UNIT =
    'unit uShared;'#13#10'interface'#13#10'type'#13#10'  TShared = class'#13#10'  public'#13#10'    PubField: Integer;'#13#10'  end;'#13#10 +
    'var'#13#10'  GDirect: Integer;'#13#10'  GArg: Integer;'#13#10'  GAddr: Integer;'#13#10'  GLen: TArray<Integer>;'#13#10 +
    '  GNever: Integer;'#13#10'  GByVal: Integer;'#13#10'  GLocal: Integer;'#13#10'implementation'#13#10'end.'#13#10;
  P1_MAIN =
    'unit P1Main;'#13#10'interface'#13#10'uses uShared;'#13#10'function Total(O: TShared): Integer;'#13#10'implementation'#13#10 +
    'function Total(O: TShared): Integer;'#13#10'begin'#13#10'  Result:= GDirect + GArg + GAddr + GNever + GByVal + GLocal + O.PubField;'#13#10 +
    '  if GLen <> nil then Result:= 0;'#13#10'end;'#13#10'end.'#13#10;
  P2_MAIN =
    'unit P2Main;'#13#10'interface'#13#10'uses uShared;'#13#10'procedure FillIt(var X: Integer);'#13#10'procedure TakeIt(X: Integer);'#13#10 +
    'procedure RunTwo(O: TShared);'#13#10'procedure RunLocal;'#13#10'implementation'#13#10 +
    'procedure FillIt(var X: Integer);'#13#10'begin'#13#10'  X:= 2;'#13#10'end;'#13#10 +
    'procedure TakeIt(X: Integer);'#13#10'begin'#13#10'end;'#13#10 +
    'procedure RunTwo(O: TShared);'#13#10'var'#13#10'  P: PInteger;'#13#10'begin'#13#10'  GDirect:= 1;'#13#10'  FillIt(GArg);'#13#10'  P:= @GAddr;'#13#10 +
    '  P^:= 3;'#13#10'  SetLength(GLen, 3);'#13#10'  FillIt(O.PubField);'#13#10'  TakeIt(GByVal);'#13#10'end;'#13#10 +
    'procedure RunLocal;'#13#10'var'#13#10'  GLocal: Integer;'#13#10'begin'#13#10'  FillIt(GLocal);'#13#10'  TakeIt(GLocal);'#13#10'end;'#13#10'end.'#13#10;

{ TDLV169ExtFpSiblingWritesTest }

procedure TDLV169ExtFpSiblingWritesTest.PutProject(const pName, pMain, pMainText: string);
begin
  FFx.Put(pName + '\' + pMain + '.pas', pMainText);
  FFx.Put(pName + '\' + pName + '.dpr', 'program ' + pName + ';'#13#10'uses'#13#10'  uShared in ''..\shared\uShared.pas'','#13#10'  ' +
    pMain + ' in ''' + pMain + '.pas'';'#13#10'begin'#13#10'end.'#13#10);
  FFx.Put(pName + '\' + pName + '.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup><MainSource>' + pName + '.dpr</MainSource></PropertyGroup>'#13#10'  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="' + pName + '.dpr"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '    <DCCReference Include="..\shared\uShared.pas"/>'#13#10'    <DCCReference Include="' + pMain + '.pas"/>'#13#10'  </ItemGroup>'#13#10'</Project>'#13#10);
  Assert.AreEqual(0, TTwinKit.Eng(FFx, ['index', '--project', FFx.P(pName + '\' + pName + '.dproj'), '--db', FFx.P(pName + '.sqlite'),
    '--library-db', 'none', '--quiet']).ExitCode, 'index ' + pName);
end;

procedure TDLV169ExtFpSiblingWritesTest.SetupFixture;

  function Section(const pName: string): string;
  begin
    Result:= '{ "name": "' + pName + '", "include": ["' + FFx.P(pName).Replace('\', '\\') + '"] }';
  end;

begin
  FFx:= TC4Fx.Create('v169extfp-sib');
  FFx.Put('shared\uShared.pas', SHARED_UNIT);
  FFx.Put('drag-lint.json', '{ "settings": { "defaultPlatform": "Win64" }, "indexes": { "outDir": "' + FFx.Work.Replace('\', '\\') +
    '", "sections": [ ' + Section('P1') + ', ' + Section('P2') + ' ] } }');
  PutProject('P1', 'P1Main', P1_MAIN);
  PutProject('P2', 'P2Main', P2_MAIN);
  FAll:= TTwinKit.Lint(FFx, ['lint-all', '--db', FFx.P('P1.sqlite'), '--config', FFx.P('drag-lint.json'), '--enable', 'read-never-assigned',
    '--quiet', '--library-db', 'none']);
end;

procedure TDLV169ExtFpSiblingWritesTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV169ExtFpSiblingWritesTest.Reported(const pName: string): Boolean;
begin
  Result:= False;
  for var F: TTwinFind in FAll do
    if (F.Rule = 'read-never-assigned') and F.Msg.Contains(pName + ' is read') then Exit(True);
end;

procedure TDLV169ExtFpSiblingWritesTest.AssignedInSibling_Silent;
begin
  Assert.IsFalse(Reported('GDirect'));
end;

procedure TDLV169ExtFpSiblingWritesTest.VarArgumentInSibling_Silent;
begin
  Assert.IsFalse(Reported('GArg'));
end;

procedure TDLV169ExtFpSiblingWritesTest.AddressTakenInSibling_Silent;
begin
  Assert.IsFalse(Reported('GAddr'));
end;

procedure TDLV169ExtFpSiblingWritesTest.SetLengthInSibling_Silent;
begin
  Assert.IsFalse(Reported('GLen'));
end;

procedure TDLV169ExtFpSiblingWritesTest.FieldByVarInSibling_Silent;
begin
  Assert.IsFalse(Reported('TShared.PubField'));
end;

procedure TDLV169ExtFpSiblingWritesTest.NeverWritten_Reported;
begin
  Assert.IsTrue(Reported('GNever'));
end;

procedure TDLV169ExtFpSiblingWritesTest.ByValueInSibling_Reported;
begin
  Assert.IsTrue(Reported('GByVal'));
end;

procedure TDLV169ExtFpSiblingWritesTest.SiblingLocalOfSameName_Reported;
begin
  Assert.IsTrue(Reported('GLocal'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169ExtFpSiblingWritesTest);

end.
