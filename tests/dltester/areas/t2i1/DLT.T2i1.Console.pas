unit DLT.T2i1.Console;

/// <summary>writeln-in-gui-app asks the PROGRAM, not only the unit: {$APPTYPE CONSOLE} in the .dpr (also the (*$ form, conditional, AllocConsole), or DCC_ConsoleTarget of the platform in the .dproj, makes a console program (silent); a GUI program, $APPTYPE in a comment or string, a later $APPTYPE GUI, AppType Console alone, the other platform's or a false DCC_ConsoleTarget, and a library fire; --rule, a console .dpr beside the GUI project, --project, and a .dpr text read at lint time (no reindex) behave likewise.</summary>
/// <remarks>Twin of tests\autotest\run_v1541_CONSOLE.ps1 (15 cases x 2 + 8 = 38 runner checks; +15 "index exists" guards = 53 tests). PARTIAL: the runner's two LSP checks (p1, p2: `lsp --db --full-rules` fed over stdin) are NOT twinned (the process harness has no stdin; the in-process engine must not run `lsp`). Every case is one project folder (UUse.pas, App.dpr, App.dproj) indexed with `index --project`. The runs happen once, in the fixture set-up; category t2i1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1541_CONSOLE.ps1 twin.</summary>
  [TestFixture]
  [Category('t2i1')]
  TDLT2i1ConsoleTest = class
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
    procedure I1ConsoleCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2i1.Common;

type
  TConsoleCase = record
    Name: string;
    Head: string;
    Kind: string;
    Body: string;
    AppType: string;
    Win32: string;
    Win64: string;
    Fires: Boolean;
  end;

const
  Rule = 'writeln-in-gui-app';
  UnitText =
    'unit UUse;'#10 + 'interface'#10 + 'procedure RunAll;'#10 + 'implementation'#10 + 'uses'#10 + '  System.SysUtils, Vcl.Forms;'#10 +
    'procedure RunAll;'#10 + 'begin'#10 + '  Application.Title:= ''x'';'#10 + '  Writeln(''title='', Application.Title);'#10 + 'end;'#10 + 'end.'#10;
  RunAll = '  RunAll;';
  Cases: array[0..14] of TConsoleCase = (
    (Name: 'g0'; Head: ''; Kind: 'program'; Body: RunAll; AppType: 'Application'; Win32: ''; Win64: ''; Fires: True),
    (Name: 'c1'; Head: '{$APPTYPE CONSOLE}'; Kind: 'program'; Body: RunAll; AppType: 'Application'; Win32: ''; Win64: ''; Fires: False),
    (Name: 'c2'; Head: '(*$AppType Console*)'; Kind: 'program'; Body: RunAll; AppType: 'Application'; Win32: ''; Win64: ''; Fires: False),
    (Name: 'c3'; Head: '{$IFDEF X}{$APPTYPE CONSOLE}{$ENDIF}'; Kind: 'program'; Body: RunAll; AppType: 'Application'; Win32: ''; Win64: ''; Fires: False),
    (Name: 'c4'; Head: '{$APPTYPE CONSOLE}{$IFDEF X}{$APPTYPE GUI}{$ENDIF}'; Kind: 'program'; Body: RunAll; AppType: 'Application'; Win32: ''; Win64: ''; Fires: False),
    (Name: 'c5'; Head: ''; Kind: 'program'; Body: '  AllocConsole; RunAll;'; AppType: 'Application'; Win32: ''; Win64: ''; Fires: False),
    (Name: 'c6'; Head: ''; Kind: 'program'; Body: RunAll; AppType: 'Console'; Win32: ''; Win64: 'true'; Fires: False),
    (Name: 'g1'; Head: '// {$APPTYPE CONSOLE}'; Kind: 'program'; Body: RunAll; AppType: 'Application'; Win32: ''; Win64: ''; Fires: True),
    (Name: 'g2'; Head: ''; Kind: 'program'; Body: '  Application.Title:= ''{$APPTYPE CONSOLE}'';'; AppType: 'Application'; Win32: ''; Win64: ''; Fires: True),
    (Name: 'g3'; Head: '{$APPTYPE CONSOLE}{$APPTYPE GUI}'; Kind: 'program'; Body: RunAll; AppType: 'Application'; Win32: ''; Win64: ''; Fires: True),
    (Name: 'g4'; Head: '{$APPTYPE GUI}'; Kind: 'program'; Body: RunAll; AppType: 'Console'; Win32: 'true'; Win64: 'true'; Fires: True),
    (Name: 'g5'; Head: ''; Kind: 'program'; Body: RunAll; AppType: 'Console'; Win32: ''; Win64: ''; Fires: True),
    (Name: 'g6'; Head: ''; Kind: 'program'; Body: RunAll; AppType: 'Application'; Win32: 'true'; Win64: ''; Fires: True),
    (Name: 'g7'; Head: ''; Kind: 'program'; Body: RunAll; AppType: 'Application'; Win32: 'false'; Win64: 'false'; Fires: True),
    (Name: 'l1'; Head: '{$APPTYPE CONSOLE}'; Kind: 'library'; Body: ''; AppType: 'Application'; Win32: ''; Win64: ''; Fires: True));

function Dpr(const pCase: TConsoleCase): string;
begin
  Result:= pCase.Kind + ' App;'#10 + pCase.Head + #10'uses'#10'  UUse in ''UUse.pas'';'#10'begin'#10 + pCase.Body + #10'end.'#10;
end;

function Dproj(const pAppType, pWin32, pWin64: string): string;
begin
  var C32: string:= (if pWin32 <> '' then '<DCC_ConsoleTarget>' + pWin32 + '</DCC_ConsoleTarget>' else '');
  var C64: string:= (if pWin64 <> '' then '<DCC_ConsoleTarget>' + pWin64 + '</DCC_ConsoleTarget>' else '');
  Result:= '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '    <PropertyGroup>'#10 +
    '        <ProjectGuid>{5E1B6C1B-1541-4C0E-9A55-0123456789AB}</ProjectGuid>'#10 +
    '        <MainSource>App.dpr</MainSource>'#10 +
    '        <Config Condition="''$(Config)''==''''">Debug</Config>'#10 +
    '        <Platform Condition="''$(Platform)''==''''">Win64</Platform>'#10 +
    '        <TargetedPlatforms>3</TargetedPlatforms>'#10 +
    '        <AppType>' + pAppType + '</AppType>'#10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''">'#10 +
    '        <Base>true</Base>'#10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="(''$(Platform)''==''Win64'' and ''$(Base)''==''true'') or ''$(Base_Win64)''!=''''">'#10 +
    '        <Base_Win64>true</Base_Win64>'#10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Debug'' or ''$(Cfg_1)''!=''''">'#10 +
    '        <Cfg_1>true</Cfg_1>'#10 +
    '        <CfgParent>Base</CfgParent>'#10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Base)''!=''''">'#10 +
    '        <DCC_Namespace>System;Vcl;$(DCC_Namespace)</DCC_Namespace>'#10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Base_Win32)''!=''''">'#10 +
    '        <VerInfo_Locale>1033</VerInfo_Locale>'#10 +
    '        ' + C32 + #10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Base_Win64)''!=''''">'#10 +
    '        <VerInfo_Locale>1033</VerInfo_Locale>'#10 +
    '        ' + C64 + #10 +
    '    </PropertyGroup>'#10 +
    '    <ItemGroup>'#10 +
    '        <DelphiCompile Include="App.dpr"><MainSource>MainSource</MainSource></DelphiCompile>'#10 +
    '        <DCCReference Include="UUse.pas"/>'#10 +
    '    </ItemGroup>'#10 +
    '</Project>'#10;
end;

function LintHits(pFx: TC4Fx; const pFile: string; const pExtra: array of string): Integer;
begin
  var A: TArray<string>:= ['lint', pFile, '--json'];
  for var X: string in pExtra do
    A:= A + [X];
  Result:= TT2i.Hits(TT2i.Eng(pFx, A).StdOut, Rule);
end;

function LintAllHits(pFx: TC4Fx; const pDb: string; const pExtra: array of string): Integer;
begin
  var A: TArray<string>:= ['lint-all', '--db', pDb, '--json'];
  for var X: string in pExtra do
    A:= A + [X];
  Result:= TT2i.Hits(TT2i.Eng(pFx, A).StdOut, Rule);
end;

procedure TDLT2i1ConsoleTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2iconsole');
  try
    for var C: TConsoleCase in Cases do
    begin
      Fx.Put(C.Name + '\UUse.pas', UnitText);
      Fx.Put(C.Name + '\App.dpr', Dpr(C));
      Fx.Put(C.Name + '\App.dproj', Dproj(C.AppType, C.Win32, C.Win64));
      var Db: string:= Fx.P(C.Name + '\App.sqlite');
      Fx.IndexProject(Fx.P(C.Name + '\App.dproj'), Db);
      FRec.Add(C.Name + ':db', TFile.Exists(Db), 'no index for case ' + C.Name);
      var W: Integer:= (if C.Fires then 1 else 0);
      var N1: Integer:= LintHits(Fx, Fx.P(C.Name + '\UUse.pas'), ['--db', Db]);
      var N2: Integer:= LintAllHits(Fx, Db, []);
      FRec.Add(C.Name + ':a', N1 = W, 'lint: want ' + IntToStr(W) + ' got ' + IntToStr(N1));
      FRec.Add(C.Name + ':b', N2 = W, 'lint-all: want ' + IntToStr(W) + ' got ' + IntToStr(N2));
    end;
    var DbC: string:= Fx.P('c1\App.sqlite');
    var DbG: string:= Fx.P('g0\App.sqlite');
    FRec.Add('r1', (LintAllHits(Fx, DbC, ['--rule', Rule]) = 0) and (LintAllHits(Fx, DbG, ['--rule', Rule]) = 1), 'lint-all --rule: console is not silent or GUI does not fire');
    // another project's console .dpr in the GUI project's folder does not speak for it
    Fx.Put('g0\Tool.dpr', 'program Tool;'#10'{$APPTYPE CONSOLE}'#10'begin'#10'end.'#10);
    FRec.Add('n1', LintHits(Fx, Fx.P('g0\UUse.pas'), ['--db', DbG]) = 1, 'GUI project beside a console .dpr: lint does not fire');
    FRec.Add('n2', LintAllHits(Fx, DbG, []) = 1, 'GUI project beside a console .dpr: lint-all does not fire');
    // no program known: the file's own text decides, as before
    Fx.Put('loose\UUse.pas', UnitText);
    FRec.Add('u1', LintHits(Fx, Fx.P('loose\UUse.pas'), ['--db', DbC]) = 1, 'loose file, --db of a console project it is not in: does not fire');
    var DbF: string:= Fx.P('folder.sqlite');
    Fx.Index(Fx.P('c1'), DbF);
    FRec.Add('u2', LintHits(Fx, Fx.P('c1\UUse.pas'), ['--db', DbF]) = 1, 'folder index (names no program): does not fire');
    // --project names the program
    FRec.Add('j1', LintHits(Fx, Fx.P('c1\UUse.pas'), ['--db', DbF, '--project', Fx.P('c1\App.dproj')]) = 0, 'lint --project <console .dproj>: not silent');
    FRec.Add('j2', LintHits(Fx, Fx.P('g0\UUse.pas'), ['--db', DbG, '--project', Fx.P('g0\App.dproj')]) = 1, 'lint --project <GUI .dproj>: does not fire');
    // the program text is read when linted, not when indexed
    Fx.Put('c1\App.dpr', Dpr(Cases[0]));
    FRec.Add('e1', LintHits(Fx, Fx.P('c1\UUse.pas'), ['--db', DbC]) = 1, 'the .dpr lost $APPTYPE CONSOLE (no reindex): lint does not fire');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2i1ConsoleTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2i1ConsoleTest.I1ConsoleCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function ConsoleIds: TArray<string>;
begin
  Result:= nil;
  for var C: TConsoleCase in Cases do
    Result:= Result + [C.Name + ':db', C.Name + ':a', C.Name + ':b'];
  Result:= Result + ['r1', 'n1', 'n2', 'u1', 'u2', 'j1', 'j2', 'e1'];
end;

initialization
  TC4Registry.Add('I1ConsoleCheck', ConsoleIds);
  TDUnitX.RegisterTestFixture(TDLT2i1ConsoleTest);

end.
