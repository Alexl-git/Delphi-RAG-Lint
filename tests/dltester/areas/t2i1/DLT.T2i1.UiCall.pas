unit DLT.T2i1.UiCall;

/// <summary>ui-call-in-console-or-service asks the PROGRAM, as writeln-in-gui-app does: a {$APPTYPE CONSOLE} .dpr, or a .dproj with DCC_ConsoleTarget for the platform, is a console program (lint App.dpr: 1 finding, lint-all: 2); a GUI program, {$APPTYPE CONSOLE} inside a comment and a later {$APPTYPE GUI} give 0; a conditional {$APPTYPE CONSOLE} counts; a loose .dpr without --db is decided by its own text.</summary>
/// <remarks>Twin of tests\autotest\run_v1541_UICALL.ps1 (6 cases x 2 + 2 = 14 runner checks; +6 "index exists" guards = 20 tests). Every case is one project folder (App.dpr, UAsk.pas, App.dproj) indexed with `index --project`. The runs happen once, in the fixture set-up; category t2i1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1541_UICALL.ps1 twin.</summary>
  [TestFixture]
  [Category('t2i1')]
  TDLT2i1UiCallTest = class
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
    procedure I1UiCallCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2i1.Common;

type
  TUiCase = record
    Name: string;
    Head: string;
    Win64: string;
    Console: Boolean;
  end;

const
  Rule = 'ui-call-in-console-or-service';
  UnitText =
    'unit UAsk;'#10 + 'interface'#10 + 'procedure Ask;'#10 + 'implementation'#10 + 'uses'#10 + '  Vcl.Dialogs;'#10 +
    'procedure Ask;'#10 + 'begin'#10 + '  ShowMessage(''from the unit'');'#10 + 'end;'#10 + 'end.'#10;
  CrossUnitFindings = 2;
  Cases: array[0..5] of TUiCase = (
    (Name: 'c0'; Head: '{$APPTYPE CONSOLE}'; Win64: ''; Console: True),
    (Name: 'g0'; Head: ''; Win64: ''; Console: False),
    (Name: 'd1'; Head: ''; Win64: 'true'; Console: True),
    (Name: 'm1'; Head: '// {$APPTYPE CONSOLE}'; Win64: ''; Console: False),
    (Name: 'm2'; Head: '{$APPTYPE CONSOLE}{$APPTYPE GUI}'; Win64: ''; Console: False),
    (Name: 'm3'; Head: '{$IFDEF X}{$APPTYPE CONSOLE}{$ENDIF}'; Win64: ''; Console: True));

function Dpr(const pHead: string): string;
begin
  Result:= 'program App;'#10 + pHead + #10'uses'#10'  Vcl.Dialogs,'#10'  UAsk in ''UAsk.pas'';'#10'begin'#10'  ShowMessage(''direct'');'#10'  Ask;'#10'end.'#10;
end;

function Dproj(const pWin64: string): string;
begin
  var C64: string:= (if pWin64 <> '' then '<DCC_ConsoleTarget>' + pWin64 + '</DCC_ConsoleTarget>' else '');
  Result:= '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '    <PropertyGroup>'#10 +
    '        <ProjectGuid>{5E1B6C1B-1541-4C0E-9A55-0123456789AC}</ProjectGuid>'#10 +
    '        <MainSource>App.dpr</MainSource>'#10 +
    '        <Config Condition="''$(Config)''==''''">Debug</Config>'#10 +
    '        <Platform Condition="''$(Platform)''==''''">Win64</Platform>'#10 +
    '        <TargetedPlatforms>3</TargetedPlatforms>'#10 +
    '        <AppType>Application</AppType>'#10 +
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
    '    <PropertyGroup Condition="''$(Base_Win64)''!=''''">'#10 +
    '        <VerInfo_Locale>1033</VerInfo_Locale>'#10 +
    '        ' + C64 + #10 +
    '    </PropertyGroup>'#10 +
    '    <ItemGroup>'#10 +
    '        <DelphiCompile Include="App.dpr"><MainSource>MainSource</MainSource></DelphiCompile>'#10 +
    '        <DCCReference Include="UAsk.pas"/>'#10 +
    '    </ItemGroup>'#10 +
    '</Project>'#10;
end;

procedure TDLT2i1UiCallTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2iuicall');
  try
    for var C: TUiCase in Cases do
    begin
      Fx.Put(C.Name + '\UAsk.pas', UnitText);
      Fx.Put(C.Name + '\App.dpr', Dpr(C.Head));
      Fx.Put(C.Name + '\App.dproj', Dproj(C.Win64));
      var Db: string:= Fx.P(C.Name + '\App.sqlite');
      Fx.IndexProject(Fx.P(C.Name + '\App.dproj'), Db);
      FRec.Add(C.Name + ':db', TFile.Exists(Db), 'no index for case ' + C.Name);
      var N1: Integer:= TT2i.Hits(TT2i.Eng(Fx, ['lint', Fx.P(C.Name + '\App.dpr'), '--json', '--db', Db]).StdOut, Rule);
      var N2: Integer:= TT2i.Hits(TT2i.Eng(Fx, ['lint-all', '--db', Db, '--json']).StdOut, Rule);
      var W1: Integer:= (if C.Console then 1 else 0);
      var W2: Integer:= (if C.Console then CrossUnitFindings else 0);
      FRec.Add(C.Name + ':a', N1 = W1, 'lint App.dpr: want ' + IntToStr(W1) + ' got ' + IntToStr(N1));
      FRec.Add(C.Name + ':b', N2 = W2, 'lint-all: want ' + IntToStr(W2) + ' got ' + IntToStr(N2));
    end;
    // a loose .dpr (no index): its own text still decides
    Fx.Put('loose\App.dpr', Dpr('{$APPTYPE CONSOLE}'));
    var U1: Integer:= TT2i.Hits(TT2i.Eng(Fx, ['lint', Fx.P('loose\App.dpr'), '--json']).StdOut, Rule);
    FRec.Add('u1', U1 = 1, 'loose console .dpr, no --db: want 1 got ' + IntToStr(U1));
    Fx.Put('loose\App.dpr', Dpr('// {$APPTYPE CONSOLE}'));
    var U2: Integer:= TT2i.Hits(TT2i.Eng(Fx, ['lint', Fx.P('loose\App.dpr'), '--json']).StdOut, Rule);
    FRec.Add('u2', U2 = 0, 'loose .dpr, $APPTYPE only in a comment: want 0 got ' + IntToStr(U2));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2i1UiCallTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2i1UiCallTest.I1UiCallCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function UiIds: TArray<string>;
begin
  Result:= nil;
  for var C: TUiCase in Cases do
    Result:= Result + [C.Name + ':db', C.Name + ':a', C.Name + ':b'];
  Result:= Result + ['u1', 'u2'];
end;

initialization
  TC4Registry.Add('I1UiCallCheck', UiIds);
  TDUnitX.RegisterTestFixture(TDLT2i1UiCallTest);

end.
