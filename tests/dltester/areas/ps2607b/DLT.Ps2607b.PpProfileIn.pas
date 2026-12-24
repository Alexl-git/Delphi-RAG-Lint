unit DLT.Ps2607b.PpProfileIn;

/// <summary>Twin of run_pp_profile_in_guard.ps1 (LSP C10 / A7-L, Task 1): `pp-profile --in &lt;file.pas&gt;` prints the define profile of the file's OWN project's ACTIVE build, as header lines (dproj= platform= config= source= digest=), a blank line and the sorted lowercased symbols. Cases a (file inside the project), b (loose file: built-ins, positive control that the profile is per file), c / c2 / c3 (.delphilsp.json beside the .dproj: a .dproj with markers wins, a marker-less or 0-byte one is replaced), d (marker Release), e (two .dproj: built-ins), f (marker-less: Release default), g (`--dproj` prints no header lines).</summary>
/// <remarks>All 32 checks of the runner, one test case each (the ids are the runner's messages), read from the stdout and stderr of the engine under test. Only a scratch folder is written; no index DB is opened. Category ps2607b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_pp_profile_in_guard.ps1 twin.</summary>
  [TestFixture]  // dl:ok middle-man@b7aa -- REVIEWED 2026-12-23 PS26-07B: DUnitX fixture shape: the runner calls SetupFixture, TearDownFixture and the provider test by RTTI, the recorder holds the verdicts
  [Category('ps2607b')]
  TDLPs2607bPpProfileInTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1PpProfileInCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  IDS: array[0..31] of string = (
    'a source=dproj', 'a config=Debug', 'a platform=Win32', 'a myfeature present', 'a win32 present', 'a win64 absent', 'a digest is 8 hex',
    'b source=builtins', 'b no myfeature', 'b has builtins',
    'c source=dproj', 'c platform=Win32', 'c myfeature present', 'c otherflag ABSENT',
    'c2 source=delphilsp', 'c2 platform=Win64', 'c2 otherflag present', 'c2 framework_vcl present', 'c2 myfeature ABSENT', 'c2 win64 present',
    'c3 source=delphilsp', 'c3 otherflag present',
    'd source=dproj', 'd config=Release', 'd myfeature absent',
    'e source=builtins', 'e no myfeature',
    'f source=dproj', 'f config=Release', 'f myfeature absent',
    'g no header lines', 'g myfeature present');
  LOADED_DEFAULTS = '(loaded defaults';
  JSON_TEXT = '{"settings":{"project":"file:///x/App.dpr","dllname":"dcc64370.dll","dccOptions":"-$O- -DOTHERFLAG;;FRAMEWORK_VCL -E.\\Win64\\Debug -I\"C:\\a b\\c\"","projectFiles":[]}}';

type
  /// <summary>One pp-profile --in answer: header keys, symbols after the blank line, raw text.</summary>
  TPpAnswer = record
    H: TDictionary<string, string>;
    Syms: TArray<string>;
    Raw: string;
  end;

/// <summary>The runner's New-Dproj: a project with Debug adding MYFEATURE; pWithMarkers false drops the Config / Platform defaults.</summary>
function DprojText(const pMarker: string; pWithMarkers: Boolean): string;
begin
  var Mk: string:= (if pWithMarkers then '        <Config Condition="''$(Config)''==''''">' + pMarker + '</Config>'#13#10 +
    '        <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10 else '');
  Result:= '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '    <PropertyGroup>'#13#10 +
    '        <ProjectGuid>{11111111-2222-3333-4444-555555555555}</ProjectGuid>'#13#10 + Mk +
    '        <MainSource>App.dpr</MainSource>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''">'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Debug'' or ''$(Cfg_1)''!=''''">'#13#10 +
    '        <CfgParent>Base</CfgParent>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Release'' or ''$(Cfg_2)''!=''''">'#13#10 +
    '        <CfgParent>Base</CfgParent>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Base)''!=''''">'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Cfg_1)''!=''''">'#13#10 +
    '        <DCC_Define>MYFEATURE;$(DCC_Define)</DCC_Define>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Cfg_2)''!=''''">'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '</Project>'#13#10;
end;

/// <summary>The first five lines of pRaw joined by a blank (the runner's failure detail).</summary>
function Head(const pRaw: string): string;
begin
  const HEAD_LINES: Integer = 5;
  Result:= string.Join(' ', Copy(pRaw.Split([#10]), 0, HEAD_LINES));
end;

/// <summary>True when pLine is one of the header lines (dproj / platform / config / source / digest) that only the --in path prints.</summary>
function IsHeaderLine(const pLine: string): Boolean;
begin
  Result:= False;
  for var Key: string in ['dproj=', 'platform=', 'config=', 'source=', 'digest='] do
    if StartsStr(Key, pLine) then
      Exit(True);
end;

/// <summary>Runs pp-profile with pArgs and splits the answer like the runner's PpIn.</summary>
function PpRun(pFx: TC4Fx; const pArgs: TArray<string>): TPpAnswer;
begin
  Result.H:= TDictionary<string, string>.Create;
  Result.Syms:= nil;
  var Lines: TArray<string>:= TT3.Go(pFx, pArgs).Both.Replace(#13#10, #10).Split([#10]);
  Result.Raw:= string.Join(#10, Lines);
  var Blank: Boolean:= False;
  for var L: string in Lines do
  begin
    if StartsStr(LOADED_DEFAULTS, L) then
      Continue;
    if L.Trim = '' then
    begin
      Blank:= True;
      Continue;
    end;
    var Eq: Integer:= L.IndexOf('=');
    var IsKey: Boolean:= (Eq > 0);
    for var I: Integer:= 0 to Eq - 1 do
      if not (CharInSet(L[I + 1], ['A'..'Z', 'a'..'z', '0'..'9', '_'])) then
        IsKey:= False;
    if (not Blank) and IsKey then
      Result.H.AddOrSetValue(L.Substring(0, Eq), L.Substring(Eq + 1).Trim)
    else if Blank then
      Result.Syms:= Result.Syms + [L.Trim];
  end;
end;

/// <summary>Header value or '' (a PowerShell hashtable miss is $null, which equals nothing).</summary>
function Hv(const pA: TPpAnswer; const pKey: string): string;
begin
  if not pA.H.TryGetValue(pKey, Result) then
    Result:= '';
end;

/// <summary>Case-insensitive membership (PowerShell -contains).</summary>
function Has(const pA: TPpAnswer; const pSym: string): Boolean;
begin
  Result:= MatchText(pSym, pA.Syms);
end;

/// <summary>True when pValue is exactly 8 lowercase hex digits.</summary>
function IsHex8(const pValue: string): Boolean;
begin
  Result:= Length(pValue) = 8;
  for var Ch: Char in pValue do
    if not CharInSet(Ch, ['0'..'9', 'a'..'f']) then
      Result:= False;
end;

procedure TDLPs2607bPpProfileInTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1PpProfileInCheck');
  var Fx: TC4Fx:= TC4Fx.Create('ps2607b-pp');
  try
    Fx.Put('proj\App.dproj', DprojText('Debug', True));
    Fx.Put('proj\App.dpr', 'program App;'#13#10'uses uUnit in ''uUnit.pas'';'#13#10'begin'#13#10'end.'#13#10);
    Fx.Put('proj\uUnit.pas', 'unit uUnit;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    Fx.Put('other\uLoose.pas', 'unit uLoose;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    var Unit1: string:= Fx.P('proj\uUnit.pas');
    var Dproj: string:= Fx.P('proj\App.dproj');
    var R: TPpAnswer;
    // a: file inside the project -> the project's ACTIVE build
    R:= PpRun(Fx, ['pp-profile', '--in', Unit1]);
    FRec.Add(IDS[0], SameText(Hv(R, 'source'), 'dproj'), Head(R.Raw));
    FRec.Add(IDS[1], SameText(Hv(R, 'config'), 'Debug'));
    FRec.Add(IDS[2], SameText(Hv(R, 'platform'), 'Win32'));
    FRec.Add(IDS[3], Has(R, 'myfeature'));
    FRec.Add(IDS[4], Has(R, 'win32'));
    FRec.Add(IDS[5], not Has(R, 'win64'));
    FRec.Add(IDS[6], IsHex8(Hv(R, 'digest')));
    R.H.Free;
    // b: loose file -> built-ins (positive control: per file, not per process)
    R:= PpRun(Fx, ['pp-profile', '--in', Fx.P('other\uLoose.pas')]);
    FRec.Add(IDS[7], SameText(Hv(R, 'source'), 'builtins'));
    FRec.Add(IDS[8], not Has(R, 'myfeature'));
    FRec.Add(IDS[9], Has(R, 'mswindows'));
    R.H.Free;
    // c: delphilsp.json beside a .dproj WITH markers: the .dproj wins (owner D1)
    Fx.Put('proj\App.delphilsp.json', JSON_TEXT);
    R:= PpRun(Fx, ['pp-profile', '--in', Unit1]);
    FRec.Add(IDS[10], SameText(Hv(R, 'source'), 'dproj'), Head(R.Raw));
    FRec.Add(IDS[11], SameText(Hv(R, 'platform'), 'Win32'));
    FRec.Add(IDS[12], Has(R, 'myfeature'));
    FRec.Add(IDS[13], not Has(R, 'otherflag'));
    R.H.Free;
    // c2: marker-less .dproj + JSON -> the JSON serves and REPLACES
    Fx.Put('proj\App.dproj', DprojText('Debug', False));
    R:= PpRun(Fx, ['pp-profile', '--in', Unit1]);
    FRec.Add(IDS[14], SameText(Hv(R, 'source'), 'delphilsp'), Head(R.Raw));
    FRec.Add(IDS[15], SameText(Hv(R, 'platform'), 'Win64'));
    FRec.Add(IDS[16], Has(R, 'otherflag'));
    FRec.Add(IDS[17], Has(R, 'framework_vcl'));
    FRec.Add(IDS[18], not Has(R, 'myfeature'));
    FRec.Add(IDS[19], Has(R, 'win64'));
    R.H.Free;
    // c3: 0-byte (unreadable) .dproj + JSON -> the JSON serves
    TFile.WriteAllBytes(Dproj, nil);
    R:= PpRun(Fx, ['pp-profile', '--in', Unit1]);
    FRec.Add(IDS[20], SameText(Hv(R, 'source'), 'delphilsp'), Head(R.Raw));
    FRec.Add(IDS[21], Has(R, 'otherflag'));
    R.H.Free;
    // d: JSON gone, marker -> Release
    TFile.Delete(Fx.P('proj\App.delphilsp.json'));
    Fx.Put('proj\App.dproj', DprojText('Release', True));
    R:= PpRun(Fx, ['pp-profile', '--in', Unit1]);
    FRec.Add(IDS[22], SameText(Hv(R, 'source'), 'dproj'));
    FRec.Add(IDS[23], SameText(Hv(R, 'config'), 'Release'));
    FRec.Add(IDS[24], not Has(R, 'myfeature'));
    R.H.Free;
    // e: two .dproj in one folder, no DB -> ambiguous -> built-ins
    Fx.Put('amb\A.dproj', DprojText('Debug', True));
    Fx.Put('amb\B.dproj', DprojText('Debug', True));
    Fx.Put('amb\uAmb.pas', 'unit uAmb;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    R:= PpRun(Fx, ['pp-profile', '--in', Fx.P('amb\uAmb.pas')]);
    FRec.Add(IDS[25], SameText(Hv(R, 'source'), 'builtins'));
    FRec.Add(IDS[26], not Has(R, 'myfeature'));
    R.H.Free;
    // f: marker-less .dproj -> Release default
    Fx.Put('proj\App.dproj', DprojText('Debug', False));
    R:= PpRun(Fx, ['pp-profile', '--in', Unit1]);
    FRec.Add(IDS[27], SameText(Hv(R, 'source'), 'dproj'));
    FRec.Add(IDS[28], SameText(Hv(R, 'config'), 'Release'));
    FRec.Add(IDS[29], not Has(R, 'myfeature'));
    R.H.Free;
    // g: the --dproj path prints symbols only (no header lines)
    Fx.Put('proj\App.dproj', DprojText('Debug', True));
    R:= PpRun(Fx, ['pp-profile', '--dproj', Dproj, '--platform', 'Win32', '--config', 'Debug']);
    var Header: Boolean:= False;
    for var L: string in R.Raw.Split([#10]) do
      if IsHeaderLine(L) and not StartsStr(LOADED_DEFAULTS, L) then
        Header:= True;
    FRec.Add(IDS[30], not Header, Head(R.Raw));
    // the runner reads the symbols of the --dproj run as every non-default line; here a symbol is a line of the answer
    FRec.Add(IDS[31], MatchText('myfeature', R.Raw.Replace(#13, '').Split([#10])));
    R.H.Free;
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2607bPpProfileInTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2607bPpProfileInTest.T1PpProfileInCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PpProfileInCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLPs2607bPpProfileInTest);

end.
