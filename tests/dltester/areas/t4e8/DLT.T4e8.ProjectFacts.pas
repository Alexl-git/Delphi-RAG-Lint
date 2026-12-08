unit DLT.T4e8.ProjectFacts;

/// <summary>Twin of run_project_facts.ps1: `project-facts` reads what a project's BUILD does from its .dproj (defines per
/// MSBuild group selection, output paths, packages, imports, the EurekaLog post-processor notice, --json, --db "referenced
/// by", exit codes). The fixture .dproj (Base / Base_Win32 / Base_Win64 / Cfg_1 / Cfg_2 / Cfg_2_Win64 groups, two .optset
/// imports) and its units are written into a scratch folder.</summary>
/// <remarks>The runner never starts a compiler (the FIXDCC tag came from the family), so the twin needs no gate: it drives the
/// engine on the process route (TDLProcess with TDLPaths.EngineExe), index into a scratch DB only. 32 checks -> 32 tests.
/// Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_project_facts.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8ProjectFactsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e8ProjectFactsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e8.Common;

type
  /// <summary>Facts' result.</summary>
  TFacts = record
    Exit_: Integer;
    Text: string;
  end;

const
  CRLF = #13#10;
  IMPORTS =
    '    <Import Project="$(BDS)\Bin\CodeGear.Delphi.Targets" Condition="Exists(''$(BDS)\Bin\CodeGear.Delphi.Targets'')"/>'#10 +
    '    <Import Project="$(APPDATA)\Embarcadero\$(BDSAPPDATABASEDIR)\$(PRODUCTVERSION)\UserTools.proj" ' +
    'Condition="Exists(''$(APPDATA)\Embarcadero\$(BDSAPPDATABASEDIR)\$(PRODUCTVERSION)\UserTools.proj'')"/>'#10 +
    '    <Import Project="rel.optset" Condition="''$(Cfg_2)''!='''' And Exists(''rel.optset'')"/>'#10 +
    '    <Import Project="dbg.optset" Condition="''$(Cfg_1)''!='''' And Exists(''dbg.optset'')"/>';
  GROUPS =
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''">'#10'        <Base>true</Base>'#10'    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Base)''!=''''">'#10'        <DCC_Define>BASEDEF;$(DCC_Define)</DCC_Define>'#10 +
    '        <DCC_ExeOutput>.\base\exe</DCC_ExeOutput>'#10'        <DCC_DcuOutput>.\base\dcu</DCC_DcuOutput>'#10'    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Base_Win32)''!=''''">'#10'        <DCC_Define>W32ONLY;$(DCC_Define)</DCC_Define>'#10 +
    '    </PropertyGroup>'#10'    <PropertyGroup Condition="''$(Base_Win64)''!=''''">'#10 +
    '        <DCC_Define>EUREKALOG_VER7;EUREKALOG;$(DCC_Define)</DCC_Define>'#10 +
    '        <DCC_UsePackage>rtl;vcl;$(DCC_UsePackage)</DCC_UsePackage>'#10'    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Cfg_1)''!=''''">'#10'        <DCC_Define>DBGDEF;$(DCC_Define)</DCC_Define>'#10 +
    '    </PropertyGroup>'#10'    <PropertyGroup Condition="''$(Cfg_2)''!=''''">'#10'        <DCC_Define>RELDEF;$(DCC_Define)</DCC_Define>'#10 +
    '    </PropertyGroup>'#10'    <PropertyGroup Condition="''$(Cfg_2_Win64)''!=''''">'#10 +
    '        <DCC_Define>X64REL;$(DCC_Define)</DCC_Define>'#10'        <DCC_ExeOutput>.\x64rel\exe</DCC_ExeOutput>'#10 +
    '    </PropertyGroup>'#10;
  EUREKA_IMPORT = '    <Import Project="$(APPDATA)\Neos Eureka S.r.l\EurekaLog 7\EurekaLog7.targets"/>'#10;
  ON_DEFS: array[0..4] of string = ('BASEDEF', 'EUREKALOG', 'RELDEF', 'X64REL', 'OPTREL');
  ON_SRC: array[0..4] of string = ('Base', 'Base_Win64', 'Cfg_2', 'Cfg_2_Win64', 'optset:rel.optset');
  OFF_WIN64: array[0..2] of string = ('DBGDEF', 'W32ONLY', 'OPTDBG');
  ON_WIN32: array[0..2] of string = ('W32ONLY', 'DBGDEF', 'OPTDBG');
  OFF_WIN32: array[0..2] of string = ('EUREKALOG', 'RELDEF', 'OPTREL');
  C_V = 'V Win64 Release report exits 0';
  C_BUILTIN = 'T1 a builtin is attributed to builtin (win64)';
  C_T3 = 'T3 the notice fires and names EurekaLog';
  C_T5A = 'T5 exe output is the LAST group that sets it (Cfg_2_Win64)';
  C_T5B = 'T5 dcu output falls back to Base';
  C_T5C = 'T5 packages come from Base_Win64 (rtl;vcl)';
  C_T5D = 'T5 all four imports are listed';
  C_T4 = 'T4 no post-processor notice where EurekaLog is not ON';
  C_P1A = 'P1 CONTROL EUREKALOG is ON in the control project too';
  C_P1B = 'P1 CONTROL with EurekaLog7.targets imported there is no notice';
  C_T6A = 'T6 --json carries EUREKALOG with source Base_Win64';
  C_T6B = 'T6 --json carries the notice';
  C_T6C = 'T6 --json imports have kinds';
  C_T7A = 'T7 --db lists uLog.pas as referencing ExceptionLog7';
  C_T7B = 'T7b and not uPlain.pas';
  C_T7C = 'T7c --json referenced_by.EurekaLog has one entry';
  C_T8A = 'T8 a missing --dproj exits 2';
  C_T8B = 'T8 a missing --db exits 2';

function Ids: TArray<string>;
begin
  Result:= [C_V];
  for var I: Integer:= 0 to High(ON_DEFS) do
    Result:= Result + ['T1 ' + ON_DEFS[I] + ' is ON, set by ' + ON_SRC[I]];
  for var K: string in OFF_WIN64 do
    Result:= Result + ['T1 ' + K + ' is NOT on for Win64 Release'];
  Result:= Result + [C_BUILTIN, C_T3, C_T5A, C_T5B, C_T5C, C_T5D];
  for var K: string in ON_WIN32 do
    Result:= Result + ['T2 ' + K + ' is ON for Win32 Debug'];
  for var K: string in OFF_WIN32 do
    Result:= Result + ['T2 ' + K + ' is NOT on for Win32 Debug'];
  Result:= Result + [C_T4, C_P1A, C_P1B, C_T6A, C_T6B, C_T6C, C_T7A, C_T7B, C_T7C, C_T8A, C_T8B];
end;

procedure W(const pPath, pText: string);
begin
  TFile.WriteAllText(pPath, TRegEx.Replace(pText.Replace(CRLF, #10), '\n', CRLF), TEncoding.ASCII);
end;

function Dproj(const pExtra: string): string;
begin
  Result:= GROUPS + IMPORTS + pExtra + #10'</Project>'#10;
end;

function Facts(const pDproj, pPlat, pCfg: string; const pExtra: array of string; const pWork: string): TFacts;
begin
  var A: TArray<string>:= ['project-facts', '--dproj', pDproj, '--platform', pPlat, '--config', pCfg];
  for var X: string in pExtra do
    A:= A + [X];
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, A, pWork);
  Result.Exit_:= R.ExitCode;
  Result.Text:= string.Join(#10, TT4e8.Lines(R.StdOut));
end;

function DefineLine(const pText, pName: string; out pSrc: string): Boolean;
begin
  Result:= False;
  pSrc:= '';
  for var L: string in pText.Split([#10]) do
  begin
    var M: TMatch:= TRegEx.Match(L, '^\s+' + TRegEx.Escape(pName) + '\s+(.+)$', [roIgnoreCase]);
    if M.Success then
    begin
      pSrc:= M.Groups[1].Value.Trim;
      Exit(True);
    end;
  end;
end;

function JsonCount(pJson: TJSONValue; const pArr: string; const pKey, pVal: string): Integer;
begin
  Result:= 0;
  var A: TJSONValue:= (pJson as TJSONObject).GetValue(pArr);
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
    begin
      if pKey = '' then
      begin
        if C4Rx(E.Value, pVal) then
          Inc(Result);
      end
      else if (E is TJSONObject) and (TJSONObject(E).GetValue(pKey) <> nil) and SameText(TJSONObject(E).GetValue(pKey).Value, pVal) then
        Inc(Result);
    end;
end;

procedure TDLT4e8ProjectFactsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e8projfacts');
  try
    try
      var Src: string:= Fx.P('src');
      TDirectory.CreateDirectory(Src);
      var App: string:= TPath.Combine(Src, 'App.dproj');
      W(App, Dproj(''));
      W(TPath.Combine(Src, 'Eureka.dproj'), Dproj(EUREKA_IMPORT));
      W(TPath.Combine(Src, 'rel.optset'), '<Project><PropertyGroup><DCC_Define>OPTREL;$(DCC_Define)</DCC_Define></PropertyGroup></Project>');
      W(TPath.Combine(Src, 'dbg.optset'), '<Project><PropertyGroup><DCC_Define>OPTDBG;$(DCC_Define)</DCC_Define></PropertyGroup></Project>');
      W(TPath.Combine(Src, 'uLog.pas'), 'unit uLog;'#10#10'interface'#10#10'procedure Go;'#10#10'implementation'#10#10 +
        'uses ExceptionLog7;'#10#10'procedure Go;'#10'begin'#10'end;'#10#10'end.'#10);
      W(TPath.Combine(Src, 'uPlain.pas'), 'unit uPlain;'#10#10'interface'#10#10'procedure Stop;'#10#10'implementation'#10#10 +
        'procedure Stop;'#10'begin'#10'end;'#10#10'end.'#10);
      var Dpr: string:= TPath.Combine(Src, 'App.dpr');
      W(Dpr, 'program App;'#10'uses'#10'  uLog in ''uLog.pas'','#10'  uPlain in ''uPlain.pas'';'#10'begin'#10'end.'#10);

      var R: TFacts:= Facts(App, 'win64', 'Release', [], Fx.Work);
      FRec.Add(C_V, R.Exit_ = 0, R.Text);
      for var I: Integer:= 0 to High(ON_DEFS) do
      begin
        var S: string;
        FRec.Add('T1 ' + ON_DEFS[I] + ' is ON, set by ' + ON_SRC[I], DefineLine(R.Text, ON_DEFS[I], S) and SameText(S, ON_SRC[I]),
          'got ''' + S + '''');
      end;
      var Dummy: string;
      for var K: string in OFF_WIN64 do
        FRec.Add('T1 ' + K + ' is NOT on for Win64 Release', not DefineLine(R.Text, K, Dummy));
      FRec.Add(C_BUILTIN, DefineLine(R.Text, 'win64', Dummy) and SameText(Dummy, 'builtin'));
      FRec.Add(C_T3, C4Rx(R.Text, '!\s+EurekaLog is compiled in'), R.Text);
      FRec.Add(C_T5A, C4Rx(R.Text, 'exe output : \.\\x64rel\\exe'));
      FRec.Add(C_T5B, C4Rx(R.Text, 'dcu output : \.\\base\\dcu'));
      FRec.Add(C_T5C, C4Rx(R.Text, 'packages\s+: 2 -- rtl;vcl'));
      FRec.Add(C_T5D, C4Rx(R.Text, 'imports \(4\)'));

      var R2: TFacts:= Facts(App, 'win32', 'Debug', [], Fx.Work);
      for var K: string in ON_WIN32 do
        FRec.Add('T2 ' + K + ' is ON for Win32 Debug', DefineLine(R2.Text, K, Dummy));
      for var K: string in OFF_WIN32 do
        FRec.Add('T2 ' + K + ' is NOT on for Win32 Debug', not DefineLine(R2.Text, K, Dummy));
      FRec.Add(C_T4, C4Rx(R2.Text, 'notices\s+: none'), R2.Text);

      var R3: TFacts:= Facts(TPath.Combine(Src, 'Eureka.dproj'), 'win64', 'Release', [], Fx.Work);
      FRec.Add(C_P1A, DefineLine(R3.Text, 'EUREKALOG', Dummy));
      FRec.Add(C_P1B, C4Rx(R3.Text, 'notices\s+: none'), R3.Text);

      var J: TJSONValue:= TJSONObject.ParseJSONValue(Facts(App, 'win64', 'Release', ['--json'], Fx.Work).Text);
      try
        var HasJ: Boolean:= J is TJSONObject;
        var Defs: Integer:= 0;
        if HasJ and (TJSONObject(J).GetValue('defines') is TJSONArray) then
          for var D: TJSONValue in TJSONArray(TJSONObject(J).GetValue('defines')) do
            if (D is TJSONObject) and SameText(TJSONObject(D).GetValue<string>('name', ''), 'EUREKALOG') and
               (TJSONObject(D).GetValue('sources') is TJSONArray) then
              for var Sx: TJSONValue in TJSONArray(TJSONObject(D).GetValue('sources')) do
                if SameText(Sx.Value, 'Base_Win64') then
                begin
                  Inc(Defs);
                  Break;
                end;
        FRec.Add(C_T6A, HasJ and (Defs = 1));
        FRec.Add(C_T6B, HasJ and (JsonCount(J, 'notices', '', 'EurekaLog') = 1));
        FRec.Add(C_T6C, HasJ and (JsonCount(J, 'imports', 'kind', 'optset') = 2));
      finally
        J.Free;
      end;

      var Db: string:= Fx.P('App.sqlite');
      TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', Dpr, '--db', Db], Fx.Work);
      var R4: TFacts:= Facts(App, 'win64', 'Release', ['--db', Db], Fx.Work);
      FRec.Add(C_T7A, C4Rx(R4.Text, 'uLog\.pas\s+\(ExceptionLog7\)'), R4.Text);
      FRec.Add(C_T7B, not C4Rx(R4.Text, 'uPlain\.pas'));
      var J4: TJSONValue:= TJSONObject.ParseJSONValue(Facts(App, 'win64', 'Release', ['--db', Db, '--json'], Fx.Work).Text);
      try
        var N: Integer:= 0;
        if J4 is TJSONObject then
        begin
          var Rb: TJSONValue:= TJSONObject(J4).GetValue('referenced_by');
          var Ek: TJSONValue:= (if Rb is TJSONObject then TJSONObject(Rb).GetValue('EurekaLog') else nil);
          if Ek is TJSONArray then
            N:= TJSONArray(Ek).Count
          else if Ek <> nil then
            N:= 1;
        end;
        FRec.Add(C_T7C, N = 1, 'count=' + N.ToString);
      finally
        J4.Free;
      end;

      var R5: TFacts:= Facts(TPath.Combine(Src, 'Missing.dproj'), 'win64', 'Release', [], Fx.Work);
      FRec.Add(C_T8A, R5.Exit_ = 2, 'got ' + R5.Exit_.ToString);
      var R6: TFacts:= Facts(App, 'win64', 'Release', ['--db', TPath.Combine(Fx.Work, 'none.sqlite')], Fx.Work);
      FRec.Add(C_T8B, R6.Exit_ = 2, 'got ' + R6.Exit_.ToString);
    except
      on E: Exception do
        TT4e8.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e8ProjectFactsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8ProjectFactsTest.TT4e8ProjectFactsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8ProjectFactsCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8ProjectFactsTest);

end.
