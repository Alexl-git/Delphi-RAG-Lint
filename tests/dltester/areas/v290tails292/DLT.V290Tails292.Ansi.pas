unit DLT.V290Tails292.Ansi;

/// <summary>2.9: project and settings files that an editor saved as ANSI (Windows-1252, umlauts) are read like UTF-8 ones. The strict
/// UTF-8 readers ended the run with EEncodingError or fell back to the defaults.</summary>
/// <remarks>Category v290tails292.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>A project whose files all carry an umlaut as one byte.</summary>
  [TestFixture]
  [Category('v290tails292')]
  TDLV290Tails292AnsiTest = class
  private
    FFx: TC4Fx;
    procedure PutAnsi(const pName, pText: string);
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index --project over an ANSI .dproj and .dpr.</summary>
    /// <param name="pProject">The project file.</param>
    [Test]
    [TestCase('dproj', 'App.dproj')]
    [TestCase('dpr', 'App.dpr')]
    procedure Index_Reads(const pProject: string);
    /// <summary>The project resolver reads the search path of an ANSI .dproj.</summary>
    [Test] procedure Resolver_ReadsDproj;
    /// <summary>A layers file (a settings file of the run) saved as ANSI is used.</summary>
    [Test] procedure SettingsFile_IsRead;
    /// <summary>The workspace configuration saved as ANSI is read.</summary>
    [Test] procedure WorkspaceFile_IsRead;
    /// <summary>The lookup settings of drag-lint-project.json saved as ANSI are read, without a warning.</summary>
    [Test] procedure ProjectSettings_AreRead;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DRagLint.Project.Resolver,
  DRagLint.Project.Settings,
  DRagLint.FieldRepo.LookupTier;

const
  RUN_MS  = 180000;
  CP_ANSI = 1252;
  UMLAUT  = #$00E4; { a with diaeresis: one byte in 1252, not valid UTF-8 on its own }

procedure TDLV290Tails292AnsiTest.PutAnsi(const pName, pText: string);
begin
  var Ansi: TEncoding:= TEncoding.GetEncoding(CP_ANSI);
  try
    ForceDirectories(ExtractFileDir(FFx.P(pName)));
    TFile.WriteAllBytes(FFx.P(pName), Ansi.GetBytes(pText.Replace(#10, #13#10)));
  finally
    Ansi.Free;
  end;
end;

procedure TDLV290Tails292AnsiTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v290ansi');
  FFx.Put('proj\OrderForm.pas', 'unit OrderForm;'#10#10'interface'#10#10'procedure ShowOrder;'#10#10'implementation'#10#10'procedure ShowOrder;'#10'begin'#10'  Beep;'#10'end;'#10#10'end.'#10);
  PutAnsi('proj\App.dpr', 'program App; // Gr' + UMLAUT + 'fe'#10#10'uses'#10'  OrderForm in ''OrderForm.pas'';'#10#10'begin'#10'  ShowOrder;'#10'end.'#10);
  PutAnsi('proj\App.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '  <!-- Gr' + UMLAUT + 'fe -->'#10'  <PropertyGroup>'#10'    <MainSource>App.dpr</MainSource>'#10 +
    '    <DCC_UnitSearchPath>.</DCC_UnitSearchPath>'#10'  </PropertyGroup>'#10'  <ItemGroup>'#10 +
    '    <DelphiCompile Include="App.dpr"><MainSource>MainSource</MainSource></DelphiCompile>'#10 +
    '    <DCCReference Include="OrderForm.pas"/>'#10'  </ItemGroup>'#10'</Project>'#10);
  PutAnsi('layers.json', '{"note":"Gr' + UMLAUT + 'fe","layers":[{"name":"UI","match":["*Form"]}],"allow":[]}');
  PutAnsi('ws\drag-lint-workspace.json', '{"name":"Gr' + UMLAUT + 'fe","projects":[]}');
  PutAnsi('proj\_D-RAG\drag-lint-project.json', '{"note":"Gr' + UMLAUT + 'fe","fieldrepo":{"lookup":{}}}');
end;

procedure TDLV290Tails292AnsiTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV290Tails292AnsiTest.Index_Reads(const pProject: string);
begin
  var Db: string:= FFx.P(ChangeFileExt(pProject, '') + ExtractFileExt(pProject).Substring(1) + '.sqlite');
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', '--project', FFx.P('proj\' + pProject), '--db', Db], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Ran.ExitCode, Ran.StdOut + Ran.StdErr);
  Assert.DoesNotContain(Ran.StdOut + Ran.StdErr, 'No mapping for the Unicode character');
  Ran:= TDLProcess.Run(TT3.Exe, ['query', '--name', 'ShowOrder', '--db', Db], FFx.Work, RUN_MS);
  Assert.Contains(Ran.StdOut, 'OrderForm', Ran.StdOut + Ran.StdErr);
end;

procedure TDLV290Tails292AnsiTest.Resolver_ReadsDproj;
begin
  var Resolver: TProjectResolver:= TProjectResolver.Create;
  try
    var Folders: TArray<string>:= Resolver.ResolveProjectOnly(FFx.P('proj\App.dproj'));
    Assert.IsTrue(Length(Folders) > 0, 'no folder of the project');
  finally
    Resolver.Free;
  end;
end;

procedure TDLV290Tails292AnsiTest.SettingsFile_IsRead;
begin
  var Db: string:= FFx.P('layers.sqlite');
  Assert.AreEqual(0, FFx.IndexProject(FFx.P('proj\App.dpr'), Db).Code, 'the project is indexed');
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['lint-project', '--db', Db, '--library-db', 'none', '--rule', 'layering-violation',
    '--layers', FFx.P('layers.json')], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Ran.ExitCode, Ran.StdOut + Ran.StdErr);
  Assert.DoesNotContain(Ran.StdOut + Ran.StdErr, 'skipped');
end;

procedure TDLV290Tails292AnsiTest.WorkspaceFile_IsRead;
begin
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['workspace', 'status', '--config', FFx.P('ws\drag-lint-workspace.json')], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Ran.ExitCode, Ran.StdOut + Ran.StdErr);
  Assert.Contains(Ran.StdOut, 'Projects:  0', Ran.StdErr);
end;

procedure TDLV290Tails292AnsiTest.ProjectSettings_AreRead;
begin
  var Settings: TProjectSettings:= TProjectSettings.Create(FFx.P('proj'));
  try
    var Lookup: TLookupSettings:= ReadLookupSettings(Settings);
    Assert.AreEqual(NativeInt(0), NativeInt(Length(Lookup.Warnings)), string.Join('; ', Lookup.Warnings));
  finally
    Settings.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290Tails292AnsiTest);

end.
