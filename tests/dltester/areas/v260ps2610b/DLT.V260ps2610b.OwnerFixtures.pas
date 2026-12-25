unit DLT.V260ps2610b.OwnerFixtures;

/// <summary>Twins of tests\autotest\setup_owner_circular_fx.ps1 and tests\autotest\setup_owner_converter_sandbox.ps1 (PS26-10B, 2.6): the two owner-test fixture builders, which also checked what they built.</summary>
/// <remarks>Same checks as the scripts, in the same order (7 + 7). Each twin builds its fixture in a private scratch folder (TC4Fx), not under C:\TEMP\owner-tests, runs the engine under test the way the script did (index --project, cycles --fix --no-compile --format json, query --name) and records one outcome per Check. Differences on purpose: the scripts stopped with exit 2 when the editor exe or the engine was missing; here the engine under test is the harness engine, and the editor path is only written into the three start-*.cmd files. A fixture the owner wants on disk is no longer built by a script: the twin deletes it. Category v260ps2610b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>setup_owner_circular_fx.ps1 twin: one circular-uses group CUnit and DUnit, whose cycles --fix dry run is mechanical.</summary>
  [TestFixture]
  [Category('v260ps2610b')]
  TDLPs2610bCircularFxTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds the project, indexes it and runs the dry run once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the script.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CircularFxCheck(const pId: string);
  end;

  /// <summary>setup_owner_converter_sandbox.ps1 twin: the T-CONV sandbox (form, rules, request, chain book, start scripts) and its card facts.</summary>
  [TestFixture]
  [Category('v260ps2610b')]
  TDLPs2610bConverterSandboxTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds the sandbox and indexes it once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the script.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T2ConverterSandboxCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Paths;

const
  CF_INDEX = 'index exit 0, Fx.sqlite exists';
  CF_REFS = 'dproj references CUnit + DUnit';
  CF_EXIT = 'cycles --fix dry run exit 0';
  CF_ONE = 'one circular group';
  CF_VERDICT = 'verdict mechanical';
  CF_EDGE = 'edge cunit -> dunit';
  CF_NOWRITE = 'the dry run wrote nothing';
  CS_INDEX = 'index exit 0, Fix.sqlite exists';
  CS_KNOWS = 'index knows TFixForm';
  CS_DFM7 = 'FixUnit.dfm line 7 = Label1: TLabel';
  CS_DFM12 = 'FixUnit.dfm line 12 = Label2: TLabel';
  CS_PAS10 = 'FixUnit.pas line 10 = Label1: TLabel;';
  CS_PAS11 = 'FixUnit.pas line 11 = Label2: TLabel;';
  CS_CMD = 'three start-*.cmd files';
  REAL_FORM = 'C:\Projects\DB\ORM3\CLIENT\AssignGroups.pas';  // dl:ok hardcoded-absolute-path@cb5a -- REVIEWED 2026-12-24 PS26-10B: fixture text only, the real ORM3 unit the sandbox script pointed its start-real.cmd at; nothing opens it
  DFM_LABEL1_LINE = 6;
  DFM_LABEL2_LINE = 11;
  PAS_LABEL1_LINE = 9;
  PAS_LABEL2_LINE = 10;
  CMD_COUNT = 3;

{ Joins source lines; TC4Fx.Put turns the LF into CRLF. }
function Src(const pLines: array of string): string;
begin
  Result:= string.Join(#10, pLines) + #10;
end;

{ The last non-blank line of an output (the script showed it as the index summary). }
function LastLine(const pText: string): string;
begin
  Result:= '';
  for var L: string in pText.Split([#10]) do
    if L.Trim <> '' then
      Result:= L.Trim;
end;

{ Name=SHA-256 of every top-level .pas / .dpr / .dproj of a folder, sorted by name. }
function SrcHash(const pDir: string): string;
begin
  var Names: TArray<string>:= TDirectory.GetFiles(pDir);
  TArray.Sort<string>(Names);
  Result:= '';
  for var N: string in Names do
    if MatchText(TPath.GetExtension(N), ['.pas', '.dpr', '.dproj']) then
      Result:= Result + TPath.GetFileName(N) + '=' + THashSHA2.GetHashStringFromFile(N) + ';';
end;

const
  CIRC_IDS: array[0..6] of string = (CF_INDEX, CF_REFS, CF_EXIT, CF_ONE, CF_VERDICT, CF_EDGE, CF_NOWRITE);
  CONV_IDS: array[0..6] of string = (CS_INDEX, CS_KNOWS, CS_DFM7, CS_DFM12, CS_PAS10, CS_PAS11, CS_CMD);

{ ---- circular fx ---- }

procedure TDLPs2610bCircularFxTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('ps2610b-circfx');
  try
    Fx.OutOnly:= True;  // the script discarded stderr (2>$null) for the JSON run
    Fx.Put('CUnit.pas', Src(['unit CUnit;', '', 'interface', '', 'type', '  TCCls = class', '  public', '    procedure Run;', '  end;', '',
      'procedure CRun;', '', 'implementation', '', 'uses', '  DUnit;', '', 'procedure TCCls.Run;', 'begin', '  Foo(1);', 'end;', '',
      'procedure CRun;', 'var', '  C: TCCls;', 'begin', '  C := TCCls.Create;', '  try', '    C.Run;', '  finally', '    C.Free;', '  end;', 'end;', '', 'end.']));
    Fx.Put('DUnit.pas', Src(['unit DUnit;', '', 'interface', '', 'procedure Foo(pA: Integer);', '', 'implementation', '', 'uses', '  CUnit;', '',
      'procedure Foo(pA: Integer);', 'begin', '  Writeln(''D.Foo '', pA);', '  TCCls.Create.Free;', 'end;', '', 'end.']));
    Fx.Put('Fx.dpr', Src(['program Fx;', '', '{$APPTYPE CONSOLE}', '', 'uses', '  CUnit in ''CUnit.pas'',', '  DUnit in ''DUnit.pas'';', '', 'begin', '  CRun;', 'end.']));
    var Tmpl: string:= TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\cyclefix\qualparta\QualPartA.dproj'), TEncoding.ASCII).Replace('QualPartA', 'Fx');
    var Dproj: string:= TRegEx.Replace(Tmpl, '<DCCReference Include="QpB.pas"/>\s*<DCCReference Include="QpA.pas"/>\s*<DCCReference Include="QpC.pas"/>',
      '<DCCReference Include="CUnit.pas"/>'#13#10'        <DCCReference Include="DUnit.pas"/>');
    Fx.Put('Fx.dproj', Dproj);
    TDirectory.CreateDirectory(Fx.P('_D-RAG'));
    var Db: string:= Fx.P('_D-RAG\Fx.sqlite');

    var Ix: TC4Res:= Fx.IndexProject(Fx.P('Fx.dproj'), Db);
    FRec.Add(CF_INDEX, (Ix.Code = 0) and TFile.Exists(Db), 'exit=' + IntToStr(Ix.Code) + ' ' + LastLine(Ix.Out));
    FRec.Add(CF_REFS, Dproj.Contains('<DCCReference Include="CUnit.pas"/>') and Dproj.Contains('<DCCReference Include="DUnit.pas"/>'), 'the template no longer has the QpB / QpA / QpC references');

    var H0: string:= SrcHash(Fx.Work);
    var Cy: TC4Res:= Fx.Run(['cycles', '--fix', '--project', Fx.P('Fx.dproj'), '--db', Db, '--no-compile', '--format', 'json']);
    var Cycles: TJSONArray:= nil;
    var Edge: string:= '';
    var Verdict: string:= '';
    var HasCycles: Boolean:= Assigned(Cy.J) and Cy.J.TryGetValue<TJSONArray>('cycles', Cycles);
    if HasCycles and (Cycles.Count > 0) then
    begin
      Cycles[0].TryGetValue<string>('edge', Edge);
      Cycles[0].TryGetValue<string>('verdict', Verdict);
    end;
    FRec.Add(CF_EXIT, Cy.Code = 0, 'exit=' + IntToStr(Cy.Code) + ' ' + Cy.Out);
    FRec.Add(CF_ONE, HasCycles and (Cycles.Count = 1), (if HasCycles then 'groups=' + IntToStr(Cycles.Count) else 'no json'));
    FRec.Add(CF_VERDICT, Verdict = 'mechanical', 'verdict=' + Verdict);
    FRec.Add(CF_EDGE, TRegEx.IsMatch(Edge, '(?i)cunit\s*->\s*dunit'), 'edge=' + Edge);
    FRec.Add(CF_NOWRITE, SrcHash(Fx.Work) = H0, 'a source file changed');
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2610bCircularFxTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2610bCircularFxTest.T1CircularFxCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

{ ---- converter sandbox ---- }

procedure TDLPs2610bConverterSandboxTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('ps2610b-convsandbox');
  try
    var Db: string:= Fx.P('_D-RAG\Fix.sqlite');
    var Pas: string:= Fx.P('FixUnit.pas');
    var Dfm: string:= Fx.P('FixUnit.dfm');
    var Rules: string:= Fx.P('rules');
    var Editor: string:= TPath.Combine(TPath.GetDirectoryName(TDLPaths.EngineExe), 'ConvRulesEditor.exe');
    TDirectory.CreateDirectory(Fx.P('_D-RAG'));
    Fx.Put('Fix.dproj', Src(['<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">', '    <PropertyGroup>',
      '        <ProjectGuid>{6D1C6B0E-2F3A-4C1B-9E55-0A1B2C3D4E5F}</ProjectGuid>', '        <FrameworkType>VCL</FrameworkType>', '        <Base>True</Base>',
      '        <Config Condition="''$(Config)''==''''">Debug</Config>', '        <Platform Condition="''$(Platform)''==''''">Win64</Platform>',
      '        <AppType>Application</AppType>', '        <MainSource>Fix.dpr</MainSource>', '    </PropertyGroup>',
      '    <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''">', '        <Base>true</Base>', '    </PropertyGroup>',
      '    <PropertyGroup Condition="(''$(Platform)''==''Win64'' and ''$(Base)''==''true'') or ''$(Base_Win64)''!=''''">', '        <Base_Win64>true</Base_Win64>',
      '        <CfgParent>Base</CfgParent>', '        <Base>true</Base>', '    </PropertyGroup>', '    <PropertyGroup Condition="''$(Base)''!=''''">',
      '        <DCC_Namespace>System;Xml;Data;$(DCC_Namespace)</DCC_Namespace>', '        <DCC_UnitSearchPath>.\;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>', '    </PropertyGroup>',
      '    <PropertyGroup Condition="''$(Base_Win64)''!=''''">', '        <DCC_Namespace>Winapi;System.Win;Vcl;$(DCC_Namespace)</DCC_Namespace>', '    </PropertyGroup>', '</Project>']));
    Fx.Put('Fix.dpr', Src(['program Fix;', '', 'uses', '  Vcl.Forms,', '  FixUnit in ''FixUnit.pas'' {FixForm};', '', 'begin', '  Application.Initialize;', '  Application.Run;', 'end.']));
    Fx.Put('FixUnit.pas', Src(['unit FixUnit;', '', 'interface', '', 'uses', '  Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, System.Classes;', '', 'type', '  TFixForm = class(TForm)',
      '    Label1: TLabel;', '    Label2: TLabel;', '    Btn1: TButton;', '  end;', '', 'var', '  FixForm: TFixForm;', '', 'implementation', '', '{$R *.dfm}', '', 'end.']));
    Fx.Put('FixUnit.dfm', Src(['object FixForm: TFixForm', '  Left = 0', '  Top = 0', '  Caption = ''Fix''', '  ClientHeight = 100', '  ClientWidth = 200', '  object Label1: TLabel',
      '    Left = 8', '    Top = 8', '    Caption = ''one''', '  end', '  object Label2: TLabel', '    Left = 8', '    Top = 32', '    Caption = ''two''', '  end',
      '  object Btn1: TButton', '    Left = 8', '    Top = 56', '    Caption = ''go''', '  end', 'end']));
    Fx.Put('rules\Fix.rules', Src(['#convert Vcl.StdCtrls.TLabel -> Vcl.StdCtrls.TStaticText, Vcl.StdCtrls', '#link Caption <- Caption', '#link Left <- Left', '#link Top <- Top']));
    Fx.Put('rules\Btn.rules', Src(['#convert Vcl.StdCtrls.TButton -> cxButtons.TcxButton, cxButtons', '#link Caption <- Caption', '#link Left <- Left', '#link Top <- Top']));
    Fx.Put('Chain.rules', Src(['#depth 2', '#convert Bde.DBTables.TTable -> FireDAC.Comp.Client.TFDTable', '#link TableName <- TableName',
      '#convert FireDAC.Comp.Client.TFDTable -> FireDAC.Comp.Client.TFDMemTable', '#link Name <- Name']));

    var Req: TJSONObject:= TJSONObject.Create;
    try
      Req.AddPair('schema', 'convert-request/1');
      Req.AddPair('written', FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now));  // dl:ok local-time-as-instant@28a8 -- REVIEWED 2026-12-24 SELFLZ26: written as a note into a test request, never compared
      Req.AddPair('source', 'owner-sandbox');
      Req.AddPair('ide_pid', TJSONNumber.Create(0));
      Req.AddPair('scope', 'selected');
      Req.AddPair('project_file', Fx.P('Fix.dproj'));
      Req.AddPair('project_db', Db);
      Req.AddPair('platform', 'Win64');
      Req.AddPair('rules_folder', Rules);
      var Units: TJSONArray:= TJSONArray.Create;
      Req.AddPair('units', Units);
      var Unt: TJSONObject:= TJSONObject.Create;
      Units.AddElement(Unt);
      Unt.AddPair('pas', Pas);
      Unt.AddPair('dfm', Dfm);
      Unt.AddPair('form_class', 'TFixForm');
      var Comps: TJSONArray:= TJSONArray.Create;
      Unt.AddPair('components', Comps);
      var Comp: TJSONObject:= TJSONObject.Create;
      Comps.AddElement(Comp);
      Comp.AddPair('name', 'Label1');
      Comp.AddPair('type', 'TLabel');
      TFile.WriteAllText(Fx.P('req-selected.json'), Req.ToJSON, TEncoding.ASCII);
    finally
      Req.Free;
    end;
    Fx.Put('start-real.cmd', Src(['@echo off', 'rem T-CONV step 1: the real ORM3 AssignGroups unit. Read only: do NOT press Convert or Save.', 'start "" "' + Editor + '" --form "' + REAL_FORM + '"']));
    Fx.Put('start-request.cmd', Src(['@echo off', 'rem T-CONV steps 2-3: the IDE convert request for Label1 on FixUnit.', 'cd /d "%~dp0"',
      'start "" "' + Editor + '" --convert-request "' + Fx.P('req-selected.json') + '" --form "' + Pas + '" --project-db "' + Db + '"']));
    Fx.Put('start-chain.cmd', Src(['@echo off', 'rem T-CONV step 5: press Ctrl+S to see the Rule chains dialog.', 'cd /d "%~dp0"', 'start "" "' + Editor + '" "' + Fx.P('Chain.rules') + '"']));

    var Ix: TC4Res:= Fx.IndexProject(Fx.P('Fix.dproj'), Db);
    var Q: TC4Res:= Fx.Run(['query', '--name', 'TFixForm', '--db', Db]);
    var Dl: TArray<string>:= TFile.ReadAllLines(Dfm, TEncoding.ASCII);
    var Pl: TArray<string>:= TFile.ReadAllLines(Pas, TEncoding.ASCII);
    FRec.Add(CS_INDEX, (Ix.Code = 0) and TFile.Exists(Db), 'exit=' + IntToStr(Ix.Code) + ' ' + LastLine(Ix.Out));
    FRec.Add(CS_KNOWS, Q.Out.Contains('TFixForm'), Q.Out);
    FRec.Add(CS_DFM7, Dl[DFM_LABEL1_LINE] = '  object Label1: TLabel', Dl[DFM_LABEL1_LINE]);
    FRec.Add(CS_DFM12, Dl[DFM_LABEL2_LINE] = '  object Label2: TLabel', Dl[DFM_LABEL2_LINE]);
    FRec.Add(CS_PAS10, Pl[PAS_LABEL1_LINE] = '    Label1: TLabel;', Pl[PAS_LABEL1_LINE]);
    FRec.Add(CS_PAS11, Pl[PAS_LABEL2_LINE] = '    Label2: TLabel;', Pl[PAS_LABEL2_LINE]);
    FRec.Add(CS_CMD, Length(TDirectory.GetFiles(Fx.Work, 'start-*.cmd')) = CMD_COUNT, 'start-*.cmd count');
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2610bConverterSandboxTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2610bConverterSandboxTest.T2ConverterSandboxCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CircularFxCheck', CIRC_IDS);
  TC4Registry.Add('T2ConverterSandboxCheck', CONV_IDS);
  TDUnitX.RegisterTestFixture(TDLPs2610bCircularFxTest);
  TDUnitX.RegisterTestFixture(TDLPs2610bConverterSandboxTest);

end.
