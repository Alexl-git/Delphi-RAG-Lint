unit DLT.V230g4libdecl.LibraryDeclared;

/// <summary>2.3 lane G4LIBDECL (finding G4 of COPYSEL2): a library or folder walk had no used-unit
/// source, so {$IF Declared(X)} on a symbol of another unit of the SAME walk was answered by the
/// no-evidence heuristic (always True) and {$IF X = 3} on its constant was never answered (always
/// False) -- the two fallbacks disagreed, and neither was what the compiler does. A walk now answers
/// the names from the source of its own units; a miss is evidence only when System itself is one of
/// them (the RTL walk), otherwise Declared() keeps the no-evidence answer.</summary>
/// <remarks>Fixture: lib\ (registry library, Win32) holds System.pas, G4Lib.pas (DL_G4_LEVEL = 3,
/// procedure G4LibProc) and G4Use.pas (uses G4Lib; four probes under IF Declared(G4LibProc),
/// IF Declared(G4NotThere), IF not Declared(G4NotThere), IF DL_G4_LEVEL = 3); fold\ holds G4Lib.pas
/// and G4Use.pas without System.pas, indexed as a folder section. One `index --all --jobs 1`.
/// LOCALAPPDATA and the Studio registry are private for the run and restored.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>A walk answers IF names from the source of its own units, as the compiler does.</summary>
  [TestFixture]
  [Category('v230g4libdecl')]
  TDLV230G4LibDeclTest = class
  strict private
    FLib    : string;
    FFold   : string;
    FLog    : string;
    FOldLocal: string;
    FOldReg : string;
  public
    /// <summary>Builds the fixture and indexes both sections once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the environment.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Library walk with System: Declared(lib symbol) True, Declared(absent) False,
    /// not Declared(absent) True, the used unit's constant answered.</summary>
    [Test] procedure L1_LibraryAnswersLikeTheCompiler;
    /// <summary>Folder walk without System: the used unit's constant and symbol are answered;
    /// an absent name keeps the no-evidence answer (System could declare it).</summary>
    [Test] procedure L2_FolderWithoutSystemKeepsNoEvidence;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.T2c4.Common,
  DLT.T4e4.Common;

const
  LocalEnv  = 'LOCALAPPDATA';
  RegEnv    = 'DRAGLINT_TEST_BDS_REGISTRY';
  ProbesSql = 'select name from symbols where name like ''Probe%'' order by 1';

{ The probe symbols of one DB, one per line, in name order. }
function Probes(const pExe, pCwd, pDb: string): string;
begin
  var Names: TArray<string>:= nil;
  for var Line: string in TT4.OutOf(pExe, pCwd, ['sql', '--query', ProbesSql, '--db', pDb]).Split([#13, #10]) do
    if Line.Trim.StartsWith('Probe') then Names:= Names + [Line.Trim + ';'];
  Result:= string.Join('', Names);
end;

function LibUnit: string;
begin
  Result:= TT4.L(['unit G4Lib;', 'interface', 'const', '  DL_G4_LEVEL = 3;', 'procedure G4LibProc;',
    'implementation', 'procedure G4LibProc;', 'begin', 'end;', 'end.']);
end;

function UseUnit: string;
begin
  Result:= TT4.L(['unit G4Use;', 'interface', 'uses G4Lib;',
    '{$IF Declared(G4LibProc)}', 'procedure ProbeDecl;', '{$IFEND}',
    '{$IF Declared(G4NotThere)}', 'procedure ProbeNot;', '{$IFEND}',
    '{$IF not Declared(G4NotThere)}', 'procedure ProbeNotNeg;', '{$IFEND}',
    '{$IF DL_G4_LEVEL = 3}', 'procedure ProbeConst;', '{$IFEND}',
    'implementation', 'end.']);
end;

procedure TDLV230G4LibDeclTest.SetupFixture;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v230-g4libdecl');
  try
    var Eng: string:= TT4.PrivateEngine(Fx, 'eng');
    var Root: string:= Fx.Work;
    var J: string:= Root.Replace('\', '/');
    Fx.Put('lib\System.pas', TT4.L(['unit System;', 'interface', 'implementation', 'end.']));
    Fx.Put('lib\G4Lib.pas', LibUnit);
    Fx.Put('lib\G4Use.pas', UseUnit);
    Fx.Put('fold\G4Lib.pas', LibUnit);
    Fx.Put('fold\G4Use.pas', UseUnit);
    TDirectory.CreateDirectory(Fx.P('out'));
    TDirectory.CreateDirectory(Fx.P('local'));
    var LibPath: string:= '{"Search Path":"' + Fx.P('lib').Replace('\', '\\') + '","Browsing Path":""}';
    Fx.Put('bds-registry.json', '{"37.0":{"RootDir":"C:\\NoStudio","Library":{"Win32":' + LibPath + ',"Win64":' + LibPath +
      '},"Environment Variables":{}}}');
    Fx.Put('eng\drag-lint.json', '{ "isolated": true, "settings": { "studio": "37.0", "defaultPlatform": "Win32", "maxJobs": 1 },' +
      ' "indexes": { "outDir": "' + J + '/out", "sections": [' +
      ' { "name": "Library", "db": "library-{platform}.sqlite", "source": "registry-libraries", "platforms": ["Win32"] },' +
      ' { "name": "Fold", "db": "fold.sqlite", "include": ["' + J + '/fold"] } ] } }');
    FOldLocal:= GetEnvironmentVariable(LocalEnv);
    FOldReg:= GetEnvironmentVariable(RegEnv);
    SetEnvironmentVariable(LocalEnv, PChar(Fx.P('local')));
    SetEnvironmentVariable(RegEnv, PChar(Fx.P('bds-registry.json')));
    FLog:= TT4.OutOf(Eng, Root, ['index', '--all', '--jobs', '1']);
    FLib := Probes(Eng, Root, Fx.P('out\library-Win32.sqlite'));
    FFold:= Probes(Eng, Root, Fx.P('out\fold.sqlite'));
  finally
    Fx.Free;
  end;
end;

procedure TDLV230G4LibDeclTest.TearDownFixture;
begin
  SetEnvironmentVariable(LocalEnv, if FOldLocal = '' then nil else PChar(FOldLocal));
  SetEnvironmentVariable(RegEnv, if FOldReg = '' then nil else PChar(FOldReg));
end;

procedure TDLV230G4LibDeclTest.L1_LibraryAnswersLikeTheCompiler;
begin
  Assert.AreEqual('ProbeConst;ProbeDecl;ProbeNotNeg;', FLib, 'library walk with System.pas: ' + FLog);
end;

procedure TDLV230G4LibDeclTest.L2_FolderWithoutSystemKeepsNoEvidence;
begin
  Assert.AreEqual('ProbeConst;ProbeDecl;ProbeNot;', FFold, 'folder walk without System.pas: ' + FLog);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230G4LibDeclTest);

end.
