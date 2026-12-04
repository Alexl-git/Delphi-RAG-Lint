unit DLT.T2a2.BareIdentUsesScopeGuard;

/// <summary>`typeat` on a bare member reference resolves through the file's own uses (the used base unit), not to an
/// identically named member of an indexed-but-unused decoy unit; controls: a local of the same name still wins, and
/// an uncontested symbol from an unused unit still resolves.</summary>
/// <remarks>Twin of tests\autotest\run_bare_ident_uses_scope_guard.ps1 (5 checks -> 5 tests, same expectations).
/// Category t2a2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_bare_ident_uses_scope_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a2')]
  TT2a2BareIdentUsesScopeGuardTest = class
  strict private
    FWork: string;
    FAppDb: string;
    FLibDb: string;
    FBothBuilt: Boolean;
    FDefect: string;
    FLocal: string;
    FSolo: string;
    function TypeAt(const pFile: string; pLine, pCol: Integer): string;
    function Locate(const pFile, pNeedle, pIdent: string; out pLine, pCol: Integer): Boolean;
    function Resolve(const pFile, pNeedle, pIdent: string): string;
  public
    /// <summary>Writes the units, builds both DBs, resolves the three probes.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Both indexes built.</summary>
    [Test] procedure BothIndexesBuilt;
    /// <summary>THE DEFECT: the bare member resolves to the USED unit, not the decoy.</summary>
    [Test] procedure BareMemberResolvesToUsedUnit;
    /// <summary>It is NOT the unit the file never uses.</summary>
    [Test] procedure NotTheUnusedUnit;
    /// <summary>CONTROL: a bare LOCAL of the same name still beats both units.</summary>
    [Test] procedure LocalStillWins;
    /// <summary>CONTROL: an UNCONTESTED symbol from an unused unit still resolves.</summary>
    [Test] procedure UncontestedStillResolves;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.T2a2;

const
  COL_INSIDE_IDENT = 4;

function TT2a2BareIdentUsesScopeGuardTest.TypeAt(const pFile: string; pLine, pCol: Integer): string;
begin
  var Out_: string:= TDLEngine.Run(['typeat', pFile + ':' + IntToStr(pLine) + ':' + IntToStr(pCol), '--db', FAppDb, '--db', FLibDb], FWork).StdOut;
  Result:= '';
  for var L: string in TT2.SplitLines(Out_) do
  begin
    var M: TMatch:= TRegEx.Match(L, '^\s*Resolved:\s*(.+?)\s*$', [roIgnoreCase]);
    if M.Success then
      Result:= M.Groups[1].Value;
  end;
end;

function TT2a2BareIdentUsesScopeGuardTest.Locate(const pFile, pNeedle, pIdent: string; out pLine, pCol: Integer): Boolean;
begin
  var Lines: TArray<string>:= TFile.ReadAllLines(pFile);
  pLine:= TT2.RowOf(Lines, pNeedle);
  pCol:= 0;
  Result:= pLine > 0;
  if Result then
    pCol:= Lines[pLine - 1].IndexOf(pIdent) + COL_INSIDE_IDENT;
end;

function TT2a2BareIdentUsesScopeGuardTest.Resolve(const pFile, pNeedle, pIdent: string): string;
begin
  var Line, Col: Integer;
  Result:= '';
  if Locate(pFile, pNeedle, pIdent, Line, Col) then
    Result:= TypeAt(pFile, Line, Col);
end;

procedure TT2a2BareIdentUsesScopeGuardTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a2usesscope');
  var LibDir: string:= TPath.Combine(FWork, 'lib');
  var AppDir: string:= TPath.Combine(FWork, 'app');
  TDirectory.CreateDirectory(LibDir);
  TDirectory.CreateDirectory(AppDir);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(LibDir, 'aaaDecoyUnit.pas'), TT2.Join([
    'unit aaaDecoyUnit;',
    '',
    'interface',
    '',
    'type',
    '  TDecoyStyle = (dsOne, dsTwo);',
    '',
    '  TDecoyLauncher = class',
    '  private',
    '    FWindowStateZZ: TDecoyStyle;',
    '  public',
    '    property WindowStateZZ: TDecoyStyle read FWindowStateZZ write FWindowStateZZ;',
    '  end;',
    '',
    'implementation',
    '',
    'end.'
    ]));
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(LibDir, 'zzzBaseUnit.pas'), TT2.Join([
    'unit zzzBaseUnit;',
    '',
    'interface',
    '',
    'type',
    '  TRealWindowState = (rwsNormal, rwsMinimized);',
    '',
    '  TBaseFormLike = class',
    '  private',
    '    FWindowStateZZ: TRealWindowState;',
    '  public',
    '    property WindowStateZZ: TRealWindowState read FWindowStateZZ write FWindowStateZZ;',
    '  end;',
    '',
    'implementation',
    '',
    'end.'
    ]));
  var Probe: string:= TPath.Combine(AppDir, 'uProbeForm.pas');
  TDLWorkDir.WriteAsciiCrlf(Probe, TT2.Join([
    'unit uProbeForm;',
    '',
    'interface',
    '',
    'uses',
    '  zzzBaseUnit;',
    '',
    'type',
    '  TMyForm = class(TBaseFormLike)',
    '  public',
    '    procedure RestoreWindow;',
    '  end;',
    '',
    'implementation',
    '',
    'procedure TMyForm.RestoreWindow;',
    'begin',
    '  if WindowStateZZ = rwsMinimized then',
    '    WindowStateZZ := rwsNormal;',
    'end;',
    '',
    'end.'
    ]));
  FLibDb:= TPath.Combine(FWork, 'lib.sqlite');
  FAppDb:= TPath.Combine(FWork, 'app.sqlite');
  TDLEngine.Run(['index', LibDir, '--db', FLibDb], FWork);
  TDLEngine.Run(['index', AppDir, '--db', FAppDb], FWork);
  FBothBuilt:= TFile.Exists(FLibDb) and TFile.Exists(FAppDb);
  FDefect:= Resolve(Probe, 'if WindowStateZZ = rwsMinimized then', 'WindowStateZZ');
  var LocalProbe: string:= TPath.Combine(AppDir, 'uLocalProbe.pas');
  TDLWorkDir.WriteAsciiCrlf(LocalProbe, TT2.Join([
    'unit uLocalProbe;',
    '',
    'interface',
    '',
    'uses',
    '  zzzBaseUnit;',
    '',
    'procedure WithLocal;',
    '',
    'implementation',
    '',
    'procedure WithLocal;',
    'var',
    '  WindowStateZZ: Integer;',
    'begin',
    '  WindowStateZZ := 1;',
    'end;',
    '',
    'end.'
    ]));
  TDLEngine.Run(['index', AppDir, '--db', FAppDb], FWork);
  FLocal:= Resolve(LocalProbe, 'WindowStateZZ := 1;', 'WindowStateZZ');
  var SoloProbe: string:= TPath.Combine(AppDir, 'uSolo.pas');
  TDLWorkDir.WriteAsciiCrlf(SoloProbe, TT2.Join([
    'unit uSolo;',
    '',
    'interface',
    '',
    'uses',
    '  zzzBaseUnit;',
    '',
    'procedure Go;',
    '',
    'implementation',
    '',
    'procedure Go;',
    'begin',
    '  Writeln(TDecoyStyle);',
    'end;',
    '',
    'end.'
    ]));
  TDLEngine.Run(['index', AppDir, '--db', FAppDb], FWork);
  FSolo:= Resolve(SoloProbe, 'Writeln(TDecoyStyle)', 'TDecoyStyle');
end;

procedure TT2a2BareIdentUsesScopeGuardTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TT2a2BareIdentUsesScopeGuardTest.BothIndexesBuilt;
begin
  Assert.IsTrue(FBothBuilt, 'lib.sqlite and app.sqlite written');
end;

procedure TT2a2BareIdentUsesScopeGuardTest.BareMemberResolvesToUsedUnit;
begin
  Assert.AreEqual('zzzBaseUnit.TBaseFormLike.WindowStateZZ', FDefect, 'resolved');
end;

procedure TT2a2BareIdentUsesScopeGuardTest.NotTheUnusedUnit;
begin
  Assert.IsFalse(TT2.Rx(FDefect, 'aaaDecoyUnit'), 'resolved=' + FDefect);
end;

procedure TT2a2BareIdentUsesScopeGuardTest.LocalStillWins;
begin
  Assert.IsTrue(TT2.Rx(FLocal, 'WithLocal'), 'resolved=' + FLocal);
end;

procedure TT2a2BareIdentUsesScopeGuardTest.UncontestedStillResolves;
begin
  Assert.IsTrue(TT2.Rx(FSolo, 'TDecoyStyle'), 'resolved=' + FSolo);
end;

initialization
  TDUnitX.RegisterTestFixture(TT2a2BareIdentUsesScopeGuardTest);

end.
