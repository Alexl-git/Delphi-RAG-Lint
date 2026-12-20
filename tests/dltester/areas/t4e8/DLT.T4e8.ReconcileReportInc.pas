unit DLT.T4e8.ReconcileReportInc;

/// <summary>Twin of run_reconcile_report_inc_and_listed_library.ps1 (E-RECONCILE-INC / E-RECONCILE-ARRAYHELPER):
/// reconcile-project --json reports a {$I} include of the closure with suggestedFix 'none' (never offered as a project or
/// library fix), and a unit the project LISTS that lives under a library root and is used is not an 'extra'. Positive
/// controls: a missing project unit (uOwn) is still suggestedFix 'project'; a unit listed only in the dproj and used by
/// nobody (uStray) is still an extra.</summary>
/// <remarks>Engine only (no compiler): one reconcile-project run on a scratch tree, six checks = the runner's six Check
/// lines, same ids. Like the runner, a stdout that is not JSON leaves every list empty. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_reconcile_report_inc_and_listed_library.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8ReconcileReportIncTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the scratch project, runs reconcile-project once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e8ReconcileReportIncCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.Process,
  DLT.Paths;

const
  C_0 = '0 --json parses';
  C_1A = '1a the include is still in the report';
  C_1B = '1b the include has suggestedFix none';
  C_1C = '1c control: uOwn is missing with suggestedFix project';
  C_2A = '2a a listed, used library unit is NOT an extra';
  C_2B = '2b control: the listed project unit listed only in the dproj and unused uStray IS an extra';
  DPR_TEXT = 'program App;'#10#10'uses'#10'  uMain in ''uMain.pas'','#10'  LibUnit in ''..\..\libvendor\LibUnit.pas'';'#10#10'begin'#10'end.'#10;
  DPROJ_TEXT = '<?xml version="1.0" encoding="utf-8"?>'#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '  <PropertyGroup>'#10'    <DCC_UnitSearchPath>..\common;..\..\libvendor</DCC_UnitSearchPath>'#10'  </PropertyGroup>'#10 +
    '  <ItemGroup>'#10'    <DCCReference Include="uMain.pas"/>'#10'    <DCCReference Include="uStray.pas"/>'#10 +
    '    <DCCReference Include="..\..\libvendor\LibUnit.pas"/>'#10'  </ItemGroup>'#10'</Project>'#10;
  MAIN_TEXT = 'unit uMain;'#10#10'interface'#10#10'uses'#10'  uOwn, LibUnit;'#10#10'{$I Defs.inc}'#10#10'implementation'#10#10'end.'#10;

function Ids: TArray<string>;
begin
  Result:= [C_0, C_1A, C_1B, C_1C, C_2A, C_2B];
end;

function EmptyUnit(const pName: string): string;
begin
  Result:= 'unit ' + pName + ';'#10#10'interface'#10#10'implementation'#10#10'end.'#10;
end;

function Items(const pDoc: TJSONValue; const pKey: string): TArray<TJSONObject>;
begin
  Result:= nil;
  if pDoc is TJSONObject then
  begin
    var A: TJSONValue:= TJSONObject(pDoc).GetValue(pKey);
    if A is TJSONArray then
      for var V: TJSONValue in TJSONArray(A) do
        if V is TJSONObject then
          Result:= Result + [TJSONObject(V)];
  end;
end;

function Field(const pItem: TJSONObject; const pName: string): string;
begin
  var V: TJSONValue:= pItem.GetValue(pName);
  Result:= (if V = nil then '' else V.Value);
end;

function Pick(const pItems: TArray<TJSONObject>; const pField, pValue: string; pTail: Boolean): TArray<TJSONObject>;
begin
  Result:= nil;
  for var It: TJSONObject in pItems do
    if (if pTail then Field(It, pField).EndsWith(pValue, True) else SameText(Field(It, pField), pValue)) then
      Result:= Result + [It];
end;

procedure TDLT4e8ReconcileReportIncTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e8reconinc');
  try
    Fx.Put('repo\proj\App.dpr', DPR_TEXT);
    Fx.Put('repo\proj\App.dproj', DPROJ_TEXT);
    Fx.Put('repo\proj\uMain.pas', MAIN_TEXT);
    Fx.Put('repo\proj\Defs.inc', '{ an include, not a unit }'#10);
    Fx.Put('repo\proj\uStray.pas', EmptyUnit('uStray'));
    Fx.Put('repo\common\uOwn.pas', EmptyUnit('uOwn'));
    Fx.Put('libvendor\LibUnit.pas', EmptyUnit('LibUnit'));
    Fx.Put('repo\proj\_D-RAG\drag-lint-project.json', '{ "ownRoots": [".."] }');
    Fx.Put('.drag-lint.json', '{'#10'  "indexes": { "sections": [ { "name": "Library", "source": "registry-libraries", "platforms": ["Win64"], "include": ["' +
      Fx.P('libvendor').Replace('\', '\\') + '"] } ] }'#10'}'#10);
    var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['reconcile-project', Fx.P('repo\proj\App.dproj'), '--json', '--config', Fx.P('.drag-lint.json')], Fx.P(''));
    var Doc: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut.Trim);
    try
      FRec.Add(C_0, Doc <> nil, R.StdOut);
      var Missing: TArray<TJSONObject>:= Items(Doc, 'missing');
      var Extra: TArray<TJSONObject>:= Items(Doc, 'extra');
      var Inc: TArray<TJSONObject>:= Pick(Missing, 'file', 'Defs.inc', True);
      var Own: TArray<TJSONObject>:= Pick(Missing, 'unit', 'uOwn', False);
      FRec.Add(C_1A, Length(Inc) = 1, R.StdOut);
      FRec.Add(C_1B, (Length(Inc) = 1) and (Field(Inc[0], 'suggestedFix') = 'none'), R.StdOut);
      FRec.Add(C_1C, (Length(Own) = 1) and (Field(Own[0], 'suggestedFix') = 'project'), R.StdOut);
      FRec.Add(C_2A, Length(Pick(Extra, 'unit', 'LibUnit', False)) = 0, R.StdOut);
      FRec.Add(C_2B, Length(Pick(Extra, 'unit', 'uStray', False)) = 1, R.StdOut);
    finally
      Doc.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e8ReconcileReportIncTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8ReconcileReportIncTest.TT4e8ReconcileReportIncCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8ReconcileReportIncCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8ReconcileReportIncTest);

end.