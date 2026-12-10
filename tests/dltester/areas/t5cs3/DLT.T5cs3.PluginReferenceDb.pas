unit DLT.T5cs3.PluginReferenceDb;

/// <summary>Twin of tests\plugin\run_plugin_reference_db.ps1: the IDE plugin's per-user reference index comes from drag-lint-plugin.ini, never from a literal (ReferenceDbTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.ReferenceDb.pas), plus the runner's four source anchors.</summary>
/// <remarks>21 tests: the 17 checks of ReferenceDbTests.dpr (they replace the runner's one "ReferenceDbTests" exit-code check) and the runner's 4 source anchors. The scratch root comes from DLT.Temp instead of %TEMP%. Category t5cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_plugin_reference_db.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs3')]
  TDLT5cs3PluginReferenceDbTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs the program and the source anchors once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs3PluginReferenceDbCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Temp,
  DragLint.Plugin.ReferenceDb;

const
  CHECKS = 21;

var
  Ini: string;

procedure Check(const AName, AActual, AExpected: string); overload;
begin
  S3Check(Format('%s -- got "%s", want "%s"', [AName, AActual, AExpected]), AActual = AExpected);
end;

procedure Check(const AName: string; AOk: Boolean; const ADetail: string = ''); overload;
begin
  S3Check(AName + ' ' + ADetail, AOk);
end;

{ The answer, or the exception class: a raise is a failed case, never a crashed test. }
function Ask(const AIni, AProjectDb: string): string;
begin
  try
    Result:= ReferenceDbFor(AIni, AProjectDb);
  except
    on E: Exception do
      Result:= 'raised ' + E.ClassName;
  end;
end;

procedure WriteIni(const ALines: TArray<string>);
begin
  TFile.WriteAllText(Ini, '[Databases]' + sLineBreak + string.Join(sLineBreak, ALines), TEncoding.ANSI);
end;

/// <summary>ReferenceDbTests.dpr main block over a DLT.Temp root.</summary>
procedure RunProgram(const pRoot: string);
begin
  var Root: string:= pRoot;
  Ini:= TPath.Combine(Root, 'drag-lint-plugin.ini');
  var Db: string:= TPath.Combine(Root, 'Old.sqlite');
  var ProjectDb: string:= TPath.Combine(Root, 'NewApp\CLIENT\_D-RAG\Client.sqlite');
  TFile.WriteAllText(Db, 'x');
  { 1 }
  Check('1a path under APPDATA', PluginIniPath(Root), TPath.Combine(Root, 'drag-lint\drag-lint-plugin.ini'));
  Check('1b no APPDATA: no path', PluginIniPath(''), '');
  { 2 }
  WriteIni(['ReferenceDb=' + Db, 'ReferenceDbFor=NewApp']);
  Check('2a both keys, database on disk', Ask(Ini, ProjectDb), Db);
  WriteIni(['referencedb=' + Db, 'REFERENCEDBFOR=newapp\client']);
  Check('2b key and path case ignored', Ask(Ini, ProjectDb), Db);
  { 3 }
  Check('3a no INI file', Ask(TPath.Combine(Root, 'absent.ini'), ProjectDb), '');
  Check('3b no INI path', Ask('', ProjectDb), '');
  WriteIni(['ReferenceDbFor=NewApp']);
  Check('3c no ReferenceDb key', Ask(Ini, ProjectDb), '');
  WriteIni(['ReferenceDb=', 'ReferenceDbFor=NewApp']);
  Check('3d empty ReferenceDb', Ask(Ini, ProjectDb), '');
  WriteIni(['ReferenceDb=' + Db]);
  Check('3e no ReferenceDbFor key', Ask(Ini, ProjectDb), '');
  WriteIni(['ReferenceDb=' + Db, 'ReferenceDbFor=']);
  Check('3f empty ReferenceDbFor', Ask(Ini, ProjectDb), '');
  WriteIni(['ReferenceDb=' + Db + '.gone', 'ReferenceDbFor=NewApp']);
  Check('3g database not on disk', Ask(Ini, ProjectDb), '');
  WriteIni(['ReferenceDb=' + Root, 'ReferenceDbFor=NewApp']);
  Check('3h a folder is not a database', Ask(Ini, ProjectDb), '');
  WriteIni(['ReferenceDb=' + Db, 'ReferenceDbFor=OtherApp']);
  Check('3i another project', Ask(Ini, ProjectDb), '');
  WriteIni(['ReferenceDb=' + Db, 'ReferenceDbFor=NewApp']);
  Check('3j no project database', Ask(Ini, ''), '');
  TFile.WriteAllText(Ini, '');
  Check('3k empty INI file', Ask(Ini, ProjectDb), '');
  { 4 }
  WriteIni(['ReferenceDb=' + Db, 'ReferenceDbFor=NewApp']);
  var Lock: TFileStream:= TFileStream.Create(Ini, fmOpenReadWrite or fmShareExclusive);
  try
    Check('4a locked INI file', Ask(Ini, ProjectDb), '');
  finally
    Lock.Free;
  end;
  TFile.WriteAllBytes(Ini, TEncoding.UTF8.GetPreamble + [High(Byte)]);
  Check('4b undecodable INI file', Ask(Ini, ProjectDb), '');
end;

/// <summary>The runner's literal scan: comments dropped, string literals kept, then any literal naming a private path or project.</summary>
function PrivateLiteralHits(const pSrcDir: string): string;
begin
  Result:= '';
  for var F: string in TDirectory.GetFiles(pSrcDir, '*.pas') do
  begin
    var T: string:= TFile.ReadAllText(F);
    var Code: TStringBuilder:= TStringBuilder.Create;
    try
      var Last: Integer:= 1;
      for var M: TMatch in TRegEx.Matches(T, '(?s)''[^''\r\n]*''|\{.*?\}|\(\*.*?\*\)|//[^\r\n]*') do
      begin
        Code.Append(Copy(T, Last, M.Index - Last));
        if M.Value.StartsWith('''') then
          Code.Append(M.Value);
        Last:= M.Index + M.Length;
      end;
      Code.Append(Copy(T, Last, MaxInt));
      for var M: TMatch in TRegEx.Matches(Code.ToString, '(?i)''[^''\r\n]*(C:\\Projects\\|Micronite|ORM3|M2022)[^''\r\n]*''') do
        Result:= Result + ExtractFileName(F) + ': ' + M.Value + ' | ';
    finally
      Code.Free;
    end;
  end;
end;

/// <summary>The runner's section 2: source anchors.</summary>
procedure RunAnchors;
begin
  var SrcDir: string:= TDLPaths.Repo('src\delphi-plugin');
  var Db: string:= TFile.ReadAllText(TPath.Combine(SrcDir, 'DragLint.Plugin.DbResolver.pas'));
  var Dpk: string:= TFile.ReadAllText(TPath.Combine(SrcDir, 'dclDragLintWizard.dpk'));
  var Proj: string:= TFile.ReadAllText(TPath.Combine(SrcDir, 'dclDragLintWizard.dproj'));
  Check('ResolveActiveIndexDbs asks ReferenceDbFor', C4Rx(Db,
    '(?s)function ResolveActiveIndexDbs\(const ASettings: TDragLintSettings\): TArray<string>;\s+var.{0,3500}?ReferenceDbFor\(PluginIniPath\(GetEnvironmentVariable\(''APPDATA''\)\), ManifestDb\)'));
  Check('the package contains the unit', C4Rx(Dpk, 'DragLint\.Plugin\.ReferenceDb in ''DragLint\.Plugin\.ReferenceDb\.pas'''));
  Check('the project lists the unit', C4Rx(Proj, 'DCCReference Include="DragLint\.Plugin\.ReferenceDb\.pas"'));
  var Hits: string:= PrivateLiteralHits(SrcDir);
  Check('no private path or project name in a plugin string literal', Hits = '', Hits);
end;

procedure TDLT5cs3PluginReferenceDbTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Rec:= FRec;
  try
    RunProgram(TDLTemp.NewTestDir('T5cs3PluginReferenceDb', 'program'));
    RunAnchors;
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs3PluginReferenceDbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs3PluginReferenceDbTest.T5cs3PluginReferenceDbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs3PluginReferenceDbCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs3PluginReferenceDbTest);

end.
