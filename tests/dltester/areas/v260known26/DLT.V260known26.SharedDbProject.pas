unit DLT.V260known26.SharedDbProject;

/// <summary>KNOWN26 item 3: `index --project` on a database that several manifest sections share keeps the other sections'
/// files, refuses --rebuild and leaves the mark of an unfinished rebuild -- the protections `index --all` got in INDEXTAIL26.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One project section and one folder section over the same folder.</summary>
  [TestFixture]
  [Category('v260known26')]
  TDLTV260SharedDbProjectTest = class
  public
    /// <summary>A plain run keeps the folder section's unit, which is not in the project's closure.</summary>
    [Test] procedure Plain_KeepsTheOtherSection;
    /// <summary>--rebuild: exit 2, names the other section and the command for all of them, and no row is lost.</summary>
    [Test] procedure Rebuild_IsRefused;
    /// <summary>The mark of an unfinished rebuild survives, and stderr names the run that ends it.</summary>
    [Test] procedure Mark_Stays;
    /// <summary>Control: a file no section covers any more is still evicted.</summary>
    [Test] procedure Plain_StillEvictsAStaleFile;
    /// <summary>Control: a database only this project's section names is swept, rebuilt and unmarked as before.</summary>
    [Test] procedure OwnDb_Unchanged;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.WorkDir,
  DLT.V260known26.Common;

type
  TFixture = record
    Root: string;
    function At(const pRelative: string): string;
    function Index(pExit: Integer; const pExtra: TArray<string>): string;
    procedure IndexAll;
    procedure CheckRows(const pQuery: string; pExpected: Integer; const pWhy: string);
    procedure CheckFile(const pName: string; pExpected: Integer);
    procedure SetMark;
  end;

function TFixture.At(const pRelative: string): string;
begin
  Result:= TPath.Combine(Root, pRelative);
end;

function TFixture.Index(pExit: Integer; const pExtra: TArray<string>): string;
begin
  Result:= EngineExits(pExit, Root, ['index', '--project', At('p\App.dproj'), '--db', At('out\shared.sqlite')] + pExtra).Both;
end;

procedure TFixture.IndexAll;
begin
  EngineExits(0, Root, ['index', '--all', '--config', At('.drag-lint.json'), '--jobs', '1']);
end;

procedure TFixture.CheckRows(const pQuery: string; pExpected: Integer; const pWhy: string);
begin
  var R: TDLProcResult:= EngineExits(0, Root, ['sql', '--db', At('out\shared.sqlite'), '--json', '--query', pQuery]);
  Assert.Contains(R.StdOut.Replace(CRLF, '').Replace(' ', ''), '"rows":[[' + IntToStr(pExpected) + ']]', pWhy + ': ' + R.Both);
end;

procedure TFixture.CheckFile(const pName: string; pExpected: Integer);
begin
  CheckRows('SELECT count(*) AS n FROM files WHERE path LIKE ''%' + pName + '''', pExpected, pName);  // dl:ok sql-injection-concat@0864, sql-like-leading-wildcard@0864 -- REVIEWED 2026-12-24 KNOWN26: pName is a literal of this unit; the fixture has two rows
end;

{ What a killed `index --all --rebuild` leaves: section Loose's only root is missing, so its build fails. }
procedure TFixture.SetMark;
begin
  TDirectory.Move(At('p'), At('gone'));
  EngineExits(1, Root, ['index', '--all', '--config', At('.drag-lint.json'), '--jobs', '1', '--rebuild']);
  TDirectory.Move(At('gone'), At('p'));
end;

function MarkQuery: string;
begin
  Result:= 'SELECT count(*) AS n FROM schema_meta WHERE key = ''rebuild_in_progress'' AND value <> ''''';
end;

{ pShared: a second section, the whole folder p, writes the same database. }
function NewFixture(const pTag: string; pShared: Boolean): TFixture;  // dl:ok boolean-flag-parameter@a694 -- REVIEWED 2026-12-24 KNOWN26: the fixture and its one-section control
begin
  Result:= Default(TFixture);
  Result.Root:= TDLWorkDir.New(pTag);
  TDirectory.CreateDirectory(Result.At('out'));
  WriteSource(Result.At('p\InApp.pas'), UnitText('InApp', '', 'DoInApp'));
  WriteSource(Result.At('p\Loose.pas'), UnitText('Loose', '', 'DoLoose'));
  WriteSource(Result.At('p\App.dpr'), 'program App;' + CRLF + 'uses InApp in ''InApp.pas'';' + CRLF + 'begin' + CRLF + '  DoInApp;' + CRLF + 'end.' + CRLF);
  WriteSource(Result.At('p\App.dproj'), '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup>' +
    '<MainSource>App.dpr</MainSource></PropertyGroup><ItemGroup><DCCReference Include="InApp.pas"/></ItemGroup></Project>' + CRLF);
  var Sections: string:= '{ "name": "App", "db": "shared.sqlite", "include": ["' + Result.At('p\App.dproj').Replace('\', '\\') + '"] }';
  if pShared then
    Sections:= '{ "name": "LooseFolder", "db": "shared.sqlite", "include": ["' + Result.At('p').Replace('\', '\\') + '"] }, ' + Sections;
  WriteSource(Result.At('.drag-lint.json'), '{ "settings": { "defaultPlatform": "Win32" }, "indexes": { "outDir": "' +
    Result.At('out').Replace('\', '\\') + '", "sections": [ ' + Sections + ' ] } }');
  Result.IndexAll;
end;

procedure TDLTV260SharedDbProjectTest.Plain_KeepsTheOtherSection;
begin
  var Fx: TFixture:= NewFixture('v260kshplain', True);
  Fx.CheckFile('Loose.pas', 1);
  Fx.Index(0, []);
  Fx.CheckFile('Loose.pas', 1);
  Fx.CheckFile('InApp.pas', 1);
end;

procedure TDLTV260SharedDbProjectTest.Rebuild_IsRefused;
begin
  var Fx: TFixture:= NewFixture('v260kshreb', True);
  var Output: string:= Fx.Index(2, ['--rebuild']);
  Assert.Contains(Output, 'is shared with section(s) LooseFolder');
  Assert.Contains(Output, '--only "LooseFolder,App" --rebuild');
  Fx.CheckFile('Loose.pas', 1);
  Fx.CheckFile('InApp.pas', 1);
end;

procedure TDLTV260SharedDbProjectTest.Mark_Stays;
begin
  var Fx: TFixture:= NewFixture('v260kshmark', True);
  Fx.SetMark;
  Fx.CheckRows(MarkQuery, 1, 'the fixture: a failed rebuild leaves the mark');
  Assert.Contains(Fx.Index(0, []), 'index --all --only "LooseFolder,App"');
  Fx.CheckRows(MarkQuery, 1, 'one project does not end the rebuild');
  Fx.IndexAll;
  Fx.CheckRows(MarkQuery, 0, 'a run over every section does');
end;

procedure TDLTV260SharedDbProjectTest.Plain_StillEvictsAStaleFile;
begin
  var Fx: TFixture:= NewFixture('v260kshstale', True);
  TFile.Delete(Fx.At('p\Loose.pas'));
  Fx.Index(0, []);
  Fx.CheckFile('Loose.pas', 0);
  Fx.CheckFile('InApp.pas', 1);
end;

procedure TDLTV260SharedDbProjectTest.OwnDb_Unchanged;
begin
  var Fx: TFixture:= NewFixture('v260kshown', False);
  EngineExits(0, Fx.Root, ['index', Fx.At('p\App.dproj'), '--db', Fx.At('out\shared.sqlite')]);
  Assert.Contains(Fx.Index(0, ['--rebuild']), '--rebuild: cleared');
  Fx.CheckRows(MarkQuery, 0, 'the project ends its own rebuild');
  WriteSource(Fx.At('p\App.dproj'), TFile.ReadAllText(Fx.At('p\App.dproj')).Replace('InApp.pas', 'Loose.pas'));
  WriteSource(Fx.At('p\App.dpr'), TFile.ReadAllText(Fx.At('p\App.dpr')).Replace('InApp', 'Loose'));
  Fx.Index(0, []);
  Fx.CheckFile('InApp.pas', 0);
  Fx.CheckFile('Loose.pas', 1);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV260SharedDbProjectTest);

end.