unit DLT.T4fs4.LspC10FeatureParseGuard;

/// <summary>Twin of run_lsp_c10_feature_parse_guard.ps1: the LSP's own tree-sitter parse (semantic tokens, inlay hints) preprocesses each file
/// with the define profile of ITS OWN project (LSP C10 / A7-L, Task 4). Fixture: App.dproj (Debug defines MYFEATURE) + its index; uUnit.pas is a
/// member, other\uLoose.pas is not, both hold an {$IFDEF MYFEATURE} body (lines 18-20) and an {$ELSE} body (22-24). Spec via `lsp --db`: uUnit has
/// no semantic token on 22-24, keeps the `begin` token on 18 (positive control), an inlay hint AValue: on 19 and none on 23; uLoose gets the OPPOSITE
/// branch (no token on 18-20, a token on 22); SETUP: `lsp --no-preprocess` emits a token on the {$ELSE} body of uLoose.</summary>
/// <remarks>8 tests, 1:1 with the runner's Check lines. Two scripted `lsp --db` sessions without didOpen (the second with --no-preprocess), requests
/// 11 / 12 / 13 as the runner. Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_c10_feature_parse_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspC10FeatureParseGuardTest = class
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
    procedure T1LspC10FeatureParseGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common;

const
  ID_SETUP = 'SETUP project index built';
  ID_RAW = '--no-preprocess: uLoose gets tokens on the FIRST branch (18-20), as if MYFEATURE were on';
  ID_U_TOK = 'uUnit: tokens produced (begin on 18 kept - POSITIVE CONTROL)';
  ID_U_ELSE = 'uUnit: NO token on the inactive {$ELSE} body (22-24)';
  ID_U_HINT = 'uUnit: inlay hint AValue: on the active call (19)';
  ID_U_NOHINT = 'uUnit: no inlay hint on the inactive call (23)';
  ID_L_NOTOK = 'uLoose: NO token on lines 18-20 (the OPPOSITE branch is active)';
  ID_L_TOK = 'uLoose: a token on 22 (begin of the active {$ELSE} body)';
  ID_TOKENS = 11;
  ID_HINTS = 12;
  ID_LOOSE = 13;
  TOK_FIELDS = 5;
  HINT_RANGE_END = 40;
  LN_IF_BEGIN = 18;
  LN_IF_CALL = 19;
  LN_IF_LAST = 20;
  LN_ELSE_BEGIN = 22;
  LN_ELSE_CALL = 23;
  LN_ELSE_LAST = 24;
  DPROJ = '''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
        <PropertyGroup>
            <ProjectGuid>{11111111-2222-3333-4444-555555555555}</ProjectGuid>
            <Config Condition="'$(Config)'==''">Debug</Config>
            <Platform Condition="'$(Platform)'==''">Win32</Platform>
            <MainSource>App.dpr</MainSource>
        </PropertyGroup>
        <PropertyGroup Condition="'$(Config)'=='Base' or '$(Base)'!=''">
        </PropertyGroup>
        <PropertyGroup Condition="'$(Config)'=='Debug' or '$(Cfg_1)'!=''">
            <CfgParent>Base</CfgParent>
        </PropertyGroup>
        <PropertyGroup Condition="'$(Config)'=='Release' or '$(Cfg_2)'!=''">
            <CfgParent>Base</CfgParent>
        </PropertyGroup>
        <PropertyGroup Condition="'$(Cfg_1)'!=''">
            <DCC_Define>MYFEATURE;$(DCC_Define)</DCC_Define>
        </PropertyGroup>
        <PropertyGroup Condition="'$(Cfg_2)'!=''">
        </PropertyGroup>
        <ItemGroup>
            <DCCReference Include="uUnit.pas"/>
        </ItemGroup>
    </Project>
    ''';

/// <summary>The runner's New-Body: the 30-line unit with an {$IFDEF MYFEATURE} body on 18-20 and an {$ELSE} body on 22-24.</summary>
function NewBody(const pUnit: string): string;
begin
  var L: TStringList:= TStringList.Create;
  try
    L.Add('unit ' + pUnit + ';');
    L.Add('');
    L.Add('interface');
    L.Add('');
    L.Add('function CurDir: string;');
    L.Add('procedure Other(X: TObject);');
    L.Add('function Twice(AValue: Integer): Integer;');
    L.Add('');
    L.Add('implementation');
    L.Add('');
    L.Add('function Twice(AValue: Integer): Integer;');
    L.Add('begin');
    L.Add('  Result := AValue * 2;');
    L.Add('end;');
    L.Add('');
    L.Add('function CurDir: string;');
    L.Add('{$IFDEF MYFEATURE}');
    L.Add('begin');
    L.Add('  Twice(1);');
    L.Add('end;');
    L.Add('{$ELSE}');
    L.Add('begin');
    L.Add('  Twice(2);');
    L.Add('end;');
    L.Add('{$ENDIF}');
    L.Add('');
    L.Add('procedure Other(X: TObject);');
    L.Add('begin');
    L.Add('  X.Free;');
    L.Add('end;');
    L.Add('');
    L.Add('end.');
    Result:= L.Text;
  finally
    L.Free;
  end;
end;

/// <summary>The runner's TokenLines: the 1-based lines that carry a semantic token (relative 5-tuples summed over every delta-line).</summary>
function TokenLines(pR: TT4fRpcResult; pId: Integer): TList<Integer>;
begin
  Result:= TList<Integer>.Create;
  var V: TJSONValue:= pR.ResultOf(pId);
  if V is not TJSONObject then
    Exit;
  var Data: TJSONArray:= TJSONObject(V).GetValue<TJSONArray>('data', nil);
  if Data = nil then
    Exit;
  var Ln: Integer:= 0;
  var K: Integer:= 0;
  while K + TOK_FIELDS - 1 < Data.Count do
  begin
    Inc(Ln, Data.Items[K].GetValue<Integer>);
    Result.Add(Ln + 1);
    Inc(K, TOK_FIELDS);
  end;
end;

/// <summary>The runner's HintLines: the 1-based lines of the inlay hints whose label names AValue.</summary>
function HintLines(pR: TT4fRpcResult; pId: Integer): TList<Integer>;
begin
  Result:= TList<Integer>.Create;
  var V: TJSONValue:= pR.ResultOf(pId);
  if V is not TJSONArray then
    Exit;
  for var H: TJSONValue in TJSONArray(V) do
    if (H is TJSONObject) and TS2.Rx(TJSONObject(H).GetValue('label').ToJSON, 'AValue') then
      Result.Add(TJSONObject(H).GetValue<Integer>('position.line', 0) + 1);
end;

/// <summary>The scripted session of the runner: tokens(uUnit) 11, hints(uUnit) 12, tokens(uLoose) 13, no didOpen.</summary>
function Session(pFx: TC4Fx; const pDb, pUnitUri, pLooseUri: string; const pExtra: array of string): TT4fRpcResult;
begin
  Result:= TT4fRpc.LspSession(TS2.Exe, pFx.Work, TT4fDb.Guard(pDb), [
    TT4fLspReq.Req('textDocument/semanticTokens/full', '{"textDocument":{"uri":' + TT4fRpc.JStr(pUnitUri) + '}}'),
    TT4fLspReq.Req('textDocument/inlayHint', '{"textDocument":{"uri":' + TT4fRpc.JStr(pUnitUri) + '},"range":{"start":{"line":0,"character":0},"end":{"line":' +
      IntToStr(HINT_RANGE_END) + ',"character":0}}}'),
    TT4fLspReq.Req('textDocument/semanticTokens/full', '{"textDocument":{"uri":' + TT4fRpc.JStr(pLooseUri) + '}}')], pExtra);
end;

procedure TDLT4fs4LspC10FeatureParseGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4c10');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    Fx.Put('proj\App.dproj', DPROJ);
    Fx.Put('proj\App.dpr', 'program App;'#13#10'uses uUnit in ''uUnit.pas'';'#13#10'begin'#13#10'end.'#13#10);
    Fx.Put('proj\uUnit.pas', NewBody('uUnit'));
    Fx.Put('other\uLoose.pas', NewBody('uLoose'));
    var Db: string:= Fx.P('proj\_D-RAG\App.sqlite');
    TDirectory.CreateDirectory(ExtractFilePath(Db));
    var IndexOut: string:= TS2.Txt(Fx, ['index', '--project', Fx.P('proj\App.dproj'), '--db', Db]);
    FRec.Add(ID_SETUP, TFile.Exists(Db), 'index=' + IndexOut.Trim);
    var UnitUri: string:= TS4.Uri(Fx.P('proj\uUnit.pas'));
    var LooseUri: string:= TS4.Uri(Fx.P('other\uLoose.pas'));
    var Raw: TT4fRpcResult:= Session(Fx, Db, UnitUri, LooseUri, ['--no-preprocess']);
    try
      var RawTok: TList<Integer>:= TokenLines(Raw, ID_LOOSE);
      try
        FRec.Add(ID_RAW, RawTok.Contains(LN_IF_CALL) and not RawTok.Contains(LN_ELSE_CALL));
      finally
        RawTok.Free;
      end;
    finally
      Raw.Free;
    end;
    var R: TT4fRpcResult:= Session(Fx, Db, UnitUri, LooseUri, []);
    try
      var TU: TList<Integer>:= TokenLines(R, ID_TOKENS);
      var HU: TList<Integer>:= HintLines(R, ID_HINTS);
      var TL: TList<Integer>:= TokenLines(R, ID_LOOSE);
      try
        FRec.Add(ID_U_TOK, TU.Contains(LN_IF_BEGIN));
        FRec.Add(ID_U_ELSE, not (TU.Contains(LN_ELSE_BEGIN) or TU.Contains(LN_ELSE_CALL) or TU.Contains(LN_ELSE_LAST)));
        FRec.Add(ID_U_HINT, HU.Contains(LN_IF_CALL));
        FRec.Add(ID_U_NOHINT, not HU.Contains(LN_ELSE_CALL));
        FRec.Add(ID_L_NOTOK, not (TL.Contains(LN_IF_BEGIN) or TL.Contains(LN_IF_CALL) or TL.Contains(LN_IF_LAST)));
        FRec.Add(ID_L_TOK, TL.Contains(LN_ELSE_BEGIN));
      finally
        TU.Free;
        HU.Free;
        TL.Free;
      end;
    finally
      R.Free;
    end;
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspC10FeatureParseGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspC10FeatureParseGuardTest.T1LspC10FeatureParseGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspC10FeatureParseGuardCheck', [ID_SETUP, ID_RAW, ID_U_TOK, ID_U_ELSE, ID_U_HINT, ID_U_NOHINT, ID_L_NOTOK, ID_L_TOK]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspC10FeatureParseGuardTest);

end.
