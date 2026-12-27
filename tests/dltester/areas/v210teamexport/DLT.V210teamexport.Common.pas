unit DLT.V210teamexport.Common;

/// <summary>What the team-export and team-site tests share: one small project in two checkouts and three points in time.</summary>
/// <remarks>Point 1: unit uA with two routines, each with an unused variable and an empty except block. Point 2: a third such
/// routine, in uB. Point 3: the first routine is repaired and the unused variable of the second is accepted with the
/// engine's own `allow`. Every project sits under a .git folder, so the fingerprint root is the checkout.</remarks>

interface

type
  /// <summary>A scratch folder with checkouts and a store.</summary>
  TTeamLab = record
    /// <summary>The scratch folder.</summary>
    Dir: string;
    /// <summary>The store team-export writes.</summary>
    Store: string;
    /// <summary>Makes the scratch folder.</summary>
    /// <returns>The empty lab.</returns>
    class function New: TTeamLab; static;
    /// <summary>Writes the sources of one point into a checkout and indexes them from nothing.</summary>
    /// <param name="pCheckout">The folder name of the checkout, may be nested.</param>
    /// <param name="pPoint">1, 2 or 3.</param>
    procedure SetPoint(const pCheckout: string; pPoint: Integer);
    /// <summary>The project folder of a checkout.</summary>
    /// <param name="pCheckout">The folder name.</param>
    /// <returns>The full path.</returns>
    function ProjectDir(const pCheckout: string): string;
    /// <summary>The index of a checkout.</summary>
    /// <param name="pCheckout">The folder name.</param>
    /// <returns>The full path.</returns>
    function Db(const pCheckout: string): string;
    /// <summary>The flags that name a checkout's project and index, without a library.</summary>
    /// <param name="pCheckout">The folder name.</param>
    /// <returns>--project, --db and --library-db with their values.</returns>
    function Source(const pCheckout: string): TArray<string>;
    /// <summary>Runs team-export on a checkout as revision r&lt;pPoint&gt;, committed on day pPoint of March 2026.</summary>
    /// <param name="pCheckout">The folder name.</param>
    /// <param name="pPoint">The point the checkout is at.</param>
    /// <param name="pExtra">More flags.</param>
    /// <returns>The exit code.</returns>
    function Export(const pCheckout: string; pPoint: Integer; const pExtra: TArray<string> = nil): Integer;
    /// <summary>The bundle file of a point.</summary>
    /// <param name="pPoint">The point.</param>
    /// <returns>The full path of the zip.</returns>
    function BundleFile(pPoint: Integer): string;
    /// <summary>Sets and exports the three points in order.</summary>
    /// <param name="pCheckout">The folder name.</param>
    procedure ExportAll(const pCheckout: string);
    /// <summary>Runs team-site on the store.</summary>
    /// <param name="pOut">The folder name of the pages.</param>
    /// <returns>The full path of the pages.</returns>
    function Site(const pOut: string): string;
  end;

/// <summary>The text of one file in a zip.</summary>
/// <param name="pZip">The zip.</param>
/// <param name="pEntry">The entry.</param>
/// <returns>The text; '' when the entry is missing.</returns>
function ZipText(const pZip, pEntry: string): string;

/// <summary>Replaces a text in one entry of a zip; the test fails when it is not there.</summary>
/// <param name="pZip">The zip, rewritten in place.</param>
/// <param name="pEntry">The entry.</param>
/// <param name="pOld">The text to find.</param>
/// <param name="pNew">Its replacement.</param>
procedure PatchZip(const pZip, pEntry, pOld, pNew: string);

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Zip,
  DUnitX.TestFramework,
  DLT.WorkDir,
  DLT.Engine;

const
  APP_NAME = 'App';
  LAST_POINT = 3;

function ZipText(const pZip, pEntry: string): string;
begin
  var Zip:= TZipFile.Create;
  try
    Zip.Open(pZip, zmRead);
    if Zip.IndexOf(pEntry) < 0 then
      Exit('');
    var Bytes: TBytes;
    Zip.Read(pEntry, Bytes);
    Result:= TEncoding.UTF8.GetString(Bytes);
  finally
    Zip.Free;
  end;
end;

procedure PatchZip(const pZip, pEntry, pOld, pNew: string);
begin
  var Zip:= TZipFile.Create;
  var Names: TArray<string>;
  var Texts: TArray<TBytes>;
  try
    Zip.Open(pZip, zmRead);
    Names:= Zip.FileNames;
    SetLength(Texts, Length(Names));
    for var I:= 0 to High(Names) do
    begin
      Zip.Read(Names[I], Texts[I]);
      if Names[I] = pEntry then
      begin
        var Text:= TEncoding.UTF8.GetString(Texts[I]);
        Assert.Contains(Text, pOld, 'setup: nothing to patch');
        Texts[I]:= TEncoding.UTF8.GetBytes(Text.Replace(pOld, pNew));
      end;
    end;
    Zip.Close;
    Zip.Open(pZip, zmWrite);
    for var I:= 0 to High(Names) do
      Zip.Add(Texts[I], Names[I]);
    Zip.Close;
  finally
    Zip.Free;
  end;
end;

function Routine(pNo: Integer; pFaulty: Boolean): string;
begin
  var Name:= 'P' + pNo.ToString;
  Result:= 'procedure ' + Name + ';'#13#10 + (if pFaulty then 'var'#13#10'  Unused' + pNo.ToString + ': Integer;'#13#10 else '') +
    'begin'#13#10'  try'#13#10'    ' + Name + ';'#13#10'  except'#13#10 + (if pFaulty then '' else '    raise;'#13#10) +
    '  end;'#13#10'end;'#13#10;
end;

procedure PutUnit(const pDir, pName, pRoutines: string);
begin
  TDirectory.CreateDirectory(pDir);
  TFile.WriteAllText(TPath.Combine(pDir, pName + '.pas'), 'unit ' + pName +
    ';'#13#10'interface'#13#10'implementation'#13#10 + pRoutines + 'end.'#13#10, TEncoding.ASCII);
end;

{ the program and its .dproj over the units named }
procedure PutProject(const pDir: string; const pUnits: TArray<string>);
begin
  var Uses_:= '';
  var Members:= '';
  for var Path in pUnits do
  begin
    Uses_:= Uses_ + (if Uses_ = '' then '' else ','#13#10) + '  ' + TPath.GetFileNameWithoutExtension(Path) + ' in ''' + Path + '''';
    Members:= Members + '<DCCReference Include="' + Path + '"/>';
  end;
  TFile.WriteAllText(TPath.Combine(pDir, APP_NAME + '.dpr'), 'program ' + APP_NAME + ';'#13#10'uses'#13#10 + Uses_ +
    ';'#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(pDir, APP_NAME + '.dproj'),
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>' + APP_NAME +
    '.dpr</MainSource></PropertyGroup><ItemGroup><DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource>' +
    '</DelphiCompile>' + Members + '</ItemGroup></Project>'#13#10, TEncoding.ASCII);
end;

class function TTeamLab.New: TTeamLab;
begin
  Result.Dir:= TDLWorkDir.New('v210teamexport');
  Result.Store:= TPath.Combine(Result.Dir, 'store');
end;

function TTeamLab.ProjectDir(const pCheckout: string): string;
begin
  Result:= TPath.Combine(TPath.Combine(Dir, pCheckout), 'app');
end;

function TTeamLab.Db(const pCheckout: string): string;
begin
  Result:= TPath.Combine(ProjectDir(pCheckout), '_D-RAG\' + APP_NAME + '.sqlite');
end;

function TTeamLab.Source(const pCheckout: string): TArray<string>;
begin
  Result:= ['--project', TPath.Combine(ProjectDir(pCheckout), APP_NAME + '.dproj'), '--db', Db(pCheckout), '--library-db', 'none'];
end;

procedure TTeamLab.SetPoint(const pCheckout: string; pPoint: Integer);
const
  UNUSED_2 = '  Unused2: Integer;';
begin
  var Project:= ProjectDir(pCheckout);
  for var Gone in [TPath.Combine(Project, '_D-RAG'), TPath.Combine(Project, 'src')] do
    if TDirectory.Exists(Gone) then
      TDirectory.Delete(Gone, True);
  TDirectory.CreateDirectory(TPath.Combine(Project, '_D-RAG'));
  TDirectory.CreateDirectory(TPath.Combine(Dir, pCheckout + '\.git'));
  PutUnit(TPath.Combine(Project, 'src\a'), 'uA', Routine(1, pPoint < LAST_POINT) + Routine(2, True));
  var Units: TArray<string>:= ['src\a\uA.pas'];
  if pPoint > 1 then
  begin
    PutUnit(TPath.Combine(Project, 'src\b'), 'uB', Routine(3, True));
    Units:= Units + ['src\b\uB.pas'];
  end;
  PutProject(Project, Units);
  { OFF by default since 2.9; the config names them for team-export and lint-all alike }
  TFile.WriteAllText(TPath.Combine(Project, 'drag-lint-lint.json'), '{ "enabled": ["empty-except", "try-except-swallowed"] }', TEncoding.ASCII);
  if pPoint = LAST_POINT then
  begin
    var UnitFile:= TPath.Combine(Project, 'src\a\uA.pas');
    var Lines:= TFile.ReadAllLines(UnitFile);
    var Line:= 0;
    while Lines[Line] <> UNUSED_2 do
      Inc(Line);
    var Allowed:= TDLEngine.Run(['allow', UnitFile, '--fix-line', (Line + 1).ToString, '--fix-rule', 'unused-local', '--reason', 'kept',
      '--apply'], Dir);
    Assert.Contains(TFile.ReadAllText(UnitFile), 'dl:ok', 'setup: allow: ' + Allowed.Both);
  end;
  var Indexed:= TDLEngine.Run(['index', '--project', TPath.Combine(Project, APP_NAME + '.dproj'), '--db', Db(pCheckout)], Dir);
  Assert.IsTrue(TFile.Exists(Db(pCheckout)), 'setup: no index: ' + Indexed.Both);
end;

function TTeamLab.Export(const pCheckout: string; pPoint: Integer; const pExtra: TArray<string>): Integer;
begin
  Result:= TDLEngine.Run(TArray<string>.Create('team-export', '--output', Store, '--revision', 'r' + pPoint.ToString, '--commit-time',
    Format('2026-03-%.2dT10:00:00Z', [pPoint])) + Source(pCheckout) + pExtra, Dir).ExitCode;
end;

function TTeamLab.BundleFile(pPoint: Integer): string;
begin
  Result:= TPath.Combine(Store, APP_NAME + '\r' + pPoint.ToString + '.zip');
end;

procedure TTeamLab.ExportAll(const pCheckout: string);
begin
  for var Point:= 1 to LAST_POINT do
  begin
    SetPoint(pCheckout, Point);
    Assert.AreEqual(0, Export(pCheckout, Point), 'team-export of point ' + Point.ToString);
  end;
end;

function TTeamLab.Site(const pOut: string): string;
begin
  Result:= TPath.Combine(Dir, pOut);
  var Run:= TDLEngine.Run(['team-site', '--store', Store, '--output', Result], Dir);
  Assert.AreEqual(0, Run.ExitCode, 'team-site: ' + Run.Both);
end;

end.
