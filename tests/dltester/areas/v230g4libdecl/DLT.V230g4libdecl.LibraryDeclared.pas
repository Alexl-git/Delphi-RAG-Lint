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
    FFix    : string;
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
    /// <summary>2.3 DECLFIX23: in the library walk WITH System, a miss proves absence only when it is a miss: a
    /// compiler intrinsic (PAnsiChar, not in System.pas) is declared, a unit named by its unscoped name
    /// (HTTPApp for Web.HTTPApp) is answered from its source, and a name searched in a used unit the walk
    /// does not hold keeps the no-evidence answer. A name missing from units all held stays False.</summary>
    [Test] procedure L3_LibraryMissProvesOnlyAbsence;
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
  ProbesSql = 'select name from symbols where name like ''Probe%'' or name like ''Fix%'' order by 1';

{ The probe symbols of one DB, one per line, in name order. }
function Probes(const pExe, pCwd, pDb: string): string;
begin
  var Names: TArray<string>:= nil;
  for var Line: string in TT4.OutOf(pExe, pCwd, ['sql', '--query', ProbesSql, '--db', pDb]).Split([#13, #10]) do
  begin
    if Line.Trim.StartsWith('Probe') or Line.Trim.StartsWith('Fix') then
    begin
      Names:= Names + [Line.Trim + ';'];
    end;
  end;
  Result:= string.Join('', Names);
end;

{ DECLFIX23: the names of pRows (a Probes result) that start with pPrefix, in the same form. }
function OnlyPrefix(const pRows, pPrefix: string): string;
begin
  var Names: TArray<string>:= nil;
  for var S: string in pRows.Split([';'], TStringSplitOptions.ExcludeEmpty) do
  begin
    if S.StartsWith(pPrefix) then
    begin
      Names:= Names + [S + ';'];
    end;
  end;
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

{ DECLFIX23: Web.G4Http declares TG4Stream; G4Fix uses it by its unscoped name and tests an intrinsic. }
function ScopedUnit: string;
begin
  Result:= TT4.L(['unit Web.G4Http;', 'interface', 'type', '  TG4Stream = class', '  end;', 'implementation', 'end.']);
end;

function FixUnit: string;
begin
  Result:= TT4.L(['unit G4Fix;', 'interface', 'uses G4Http;',
    '{$IF NOT DECLARED(PAnsiChar)}', '{$DEFINE G4NoAnsi}', '{$IFEND}',
    '{$IFNDEF G4NoAnsi}', 'procedure FixAnsi;', '{$ENDIF}',
    '{$IF DECLARED(TG4Stream)}', 'procedure FixScoped;', '{$IFEND}',
    '{$IF DECLARED(G4NotThere2)}', 'procedure FixScopedNot;', '{$IFEND}',
    'implementation', 'end.']);
end;

function OutsideUnit: string;
begin
  Result:= TT4.L(['unit G4Out;', 'interface', 'uses G4NotInWalk;',
    '{$IF DECLARED(TG4Elsewhere)}', 'procedure FixOutside;', '{$IFEND}',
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
    Fx.Put('lib\Web.G4Http.pas', ScopedUnit);
    Fx.Put('lib\G4Fix.pas', FixUnit);
    Fx.Put('lib\G4Out.pas', OutsideUnit);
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
    var LibRows: string:= Probes(Eng, Root, Fx.P('out\library-Win32.sqlite'));
    FLib := OnlyPrefix(LibRows, 'Probe');
    FFold:= Probes(Eng, Root, Fx.P('out\fold.sqlite'));
    FFix := OnlyPrefix(LibRows, 'Fix');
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

procedure TDLV230G4LibDeclTest.L3_LibraryMissProvesOnlyAbsence;
begin
  Assert.AreEqual('FixAnsi;FixOutside;FixScoped;', FFix, 'library walk, misses that prove nothing: ' + FLog);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230G4LibDeclTest);

end.
