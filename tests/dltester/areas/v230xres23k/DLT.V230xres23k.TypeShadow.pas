unit DLT.V230xres23k.TypeShadow;

/// <summary>2.3 lane XRES23K: a project type that shares its name with a library type (Spring4D's Spring.Comparers
/// TComparer / TEqualityComparer records, its implementation-only IComparer / IEqualityComparer records) is the
/// type a text names only where Delphi's scope makes it so: the unit used LAST wins, a unit qualifier names that
/// unit, another unit's implementation-section type is invisible.</summary>
/// <remarks>One fixture project is written to a scratch folder and indexed with the platform library (read only;
/// DLTESTER_LIBRARY_DB names a copy, else the machine library). RED on the base: S1 (TComparer.Default bound to the
/// project record although System.Generics.Defaults is used after it), S2 (typed W.Start unbound), S3 (W.Mark bound
/// to the hidden project record), Q1 (qualified System.Generics.Defaults.TComparer bound to the project's), G1 / G2
/// (generic casts to IEqualityComparer unbound because a private project record has the name), C4 (a unit using only
/// the library: unbound, the generic text read bare took the out-of-scope project TComparer as its one global
/// guess). Positive controls C1-C3 (project unit used after the library: the project type, before and after); C5 the
/// chain's library Compare. Category v230xres23k.</remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework;

type
  /// <summary>Raised by the fixture setup when the fixture cannot be indexed.</summary>
  EX23kSetup = class(Exception);

  /// <summary>Project types against library types of the same name, by uses order and visibility.</summary>
  [TestFixture]
  [Category('v230xres23k')]
  TDLV230xres23kTypeShadow = class
  strict private
    FWork, FDb, FSetupError: string;
    function Probe(const pUnit: string; pLine: Integer; const pName: string): string;
  public
    /// <summary>Writes and indexes the fixture project.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>S1 `TComparer&lt;Integer&gt;.Default`, System.Generics.Defaults used after the project unit: the
    /// library's TComparer.Default.</summary>
    [Test] procedure S1LibraryUsedLaterWinsGeneric;
    /// <summary>S2 `W.Start`, W: TStopwatch, System.Diagnostics used after the project unit: the library's Start.</summary>
    [Test] procedure S2LibraryUsedLaterTypesVariable;
    /// <summary>S3 `W.Mark` there: the hidden project record's member is not reached -- unbound.</summary>
    [Test] procedure S3HiddenProjectMemberUnbound;
    /// <summary>Q1 `System.Generics.Defaults.TComparer&lt;T&gt;.Default` inside the project unit that declares its own
    /// TComparer: the qualifier names the library's.</summary>
    [Test] procedure Q1QualifierNamesLibraryUnit;
    /// <summary>G1 `IEqualityComparer&lt;T&gt;(P).Equals` in a unit using the project unit whose IEqualityComparer is
    /// implementation-only: the library's Equals.</summary>
    [Test] procedure G1CastPastPrivateProjectType;
    /// <summary>G2 the same cast in a unit not using the project unit: the library's Equals.</summary>
    [Test] procedure G2CastWithoutProjectUnit;
    /// <summary>C1 CONTROL `TComparer&lt;Integer&gt;.Default` with the project unit used last: the project record's.</summary>
    [Test] procedure C1ProjectUsedLaterWinsGeneric;
    /// <summary>C2 CONTROL `W.Mark` with the project unit used last: the project record's Mark.</summary>
    [Test] procedure C2ProjectUsedLaterTypesVariable;
    /// <summary>C3 CONTROL `W.Start` there: the project record has no Start -- unbound.</summary>
    [Test] procedure C3ProjectTypeLacksLibraryMember;
    /// <summary>C4 `TComparer&lt;Integer&gt;.Default` in a unit using only the library: the library's (RED on the base).</summary>
    [Test] procedure C4OnlyLibraryUsed;
    /// <summary>C5 CONTROL `TComparer&lt;Integer&gt;.Default.Compare` with the project unit last: the record's Default
    /// answers the library IComparer, whose Compare binds.</summary>
    [Test] procedure C5ProjectDefaultChainsToLibraryCompare;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.Paths;

const
  PROG = 'R23kFx';
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-21 v230 XRES23K: the platform library DB lives at this fixed machine path (XRES23J precedent); read only, DLTESTER_LIBRARY_DB overrides it
  ENV_LIBRARY = 'DLTESTER_LIBRARY_DB';
  MS_PER_MIN = 60000;
  STEP_TIMEOUT_MS = 5 * MS_PER_MIN;
  MSG_LEN = 900;
  LATE_UNIT = 'R23kLate.pas';
  EARLY_UNIT = 'R23kEarly.pas';
  ONLY_UNIT = 'R23kOnly.pas';
  CMP_UNIT = 'R23kCmp.pas';
  GEN_UNIT = 'R23kGen.pas';
  GEN_NO_UNIT = 'R23kGenNo.pas';
  LN_DEFAULT = 13;
  LN_COMPARE = 14;
  LN_START = 15;
  LN_MARK = 16;
  LN_QUALIFIED = 16;
  LN_GEN_CAST = 14;
  LN_GEN_NO_CAST = 13;
  LIB_DEFAULT = 'System.Generics.Defaults.TComparer.Default';
  PRJ_DEFAULT = 'R23kCmp.TComparer.Default';
  LIB_EQUALS = 'System.Generics.Defaults.IEqualityComparer.Equals';
  DPR =
    'program R23kFx;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  System.SysUtils,'#10 +
    '  R23kCmp in ''R23kCmp.pas'','#10'  R23kSw in ''R23kSw.pas'','#10 +
    '  R23kGen in ''R23kGen.pas'','#10'  R23kGenNo in ''R23kGenNo.pas'','#10 +
    '  R23kLate in ''R23kLate.pas'','#10'  R23kEarly in ''R23kEarly.pas'','#10 +
    '  R23kOnly in ''R23kOnly.pas'';'#10'begin'#10'  RunLate;'#10'  RunEarly;'#10'  RunOnly;'#10'end.'#10;
  { Spring.Comparers' shape: a generic record TComparer<T> in the interface, a private non-generic record named
    like the library interface in the implementation. }
  CMP =
    'unit R23kCmp;'#10'interface'#10'uses'#10'  System.Generics.Defaults;'#10'type'#10 +
    '  TComparer<T> = record'#10'    class function Default: IComparer<T>; static;'#10'  end;'#10 +
    'implementation'#10'type'#10'  IEqualityComparer = record'#10'    Dummy: Integer;'#10'  end;'#10 +
    'class function TComparer<T>.Default: IComparer<T>;'#10'begin'#10 +
    '  Result:= System.Generics.Defaults.TComparer<T>.Default;'#10'end;'#10'end.'#10;
  SW =
    'unit R23kSw;'#10'interface'#10'type'#10'  TStopwatch = record'#10'    procedure Mark;'#10'  end;'#10 +
    'implementation'#10'procedure TStopwatch.Mark;'#10'begin'#10'end;'#10'end.'#10;
  { %0:s the unit name, %1:s the implementation uses clause (or nothing) }
  GEN =
    'unit %0:s;'#10'interface'#10'uses'#10'  System.Generics.Defaults;'#10'type'#10 +
    '  T%0:sBox<T> = class'#10'    function Same(const P: IInterface; const A, B: T): Boolean;'#10'  end;'#10 +
    'implementation'#10'%1:s'#10'function T%0:sBox<T>.Same(const P: IInterface; const A, B: T): Boolean;'#10 +
    'begin'#10'  Result:= IEqualityComparer<T>(P).Equals(A, B);'#10'end;'#10'end.'#10;
  { %0:s the unit name, %1:s the uses list, %2:s the routine }
  SCOPE_UNIT =
    'unit %0:s;'#10'interface'#10'uses'#10'  %1:s;'#10'procedure %2:s;'#10'implementation'#10'procedure %2:s;'#10 +
    'var'#10'  C: IComparer<Integer>;'#10'  W: TStopwatch;'#10'  I: Integer;'#10'begin'#10 +
    '  C:= TComparer<Integer>.Default;'#10 +
    '  I:= TComparer<Integer>.Default.Compare(1, 2);'#10 +
    '  W.Start;'#10 +
    '  W.Mark;'#10 +
    '  if (I > 0) and (C <> nil) then Exit;'#10'end;'#10'end.'#10;

function Engine(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, '', STEP_TIMEOUT_MS);
end;

procedure TDLV230xres23kTypeShadow.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v230xres23k');
  try
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, PROG + '.dpr'), DPR);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, CMP_UNIT), CMP);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'R23kSw.pas'), SW);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, GEN_UNIT), Format(GEN, ['R23kGen', 'uses'#10'  R23kCmp;']));
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, GEN_NO_UNIT), Format(GEN, ['R23kGenNo', '']));
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, LATE_UNIT), Format(SCOPE_UNIT,
      ['R23kLate', 'System.Generics.Defaults, System.Diagnostics, R23kCmp, R23kSw', 'RunLate']));
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, EARLY_UNIT), Format(SCOPE_UNIT,
      ['R23kEarly', 'R23kCmp, R23kSw, System.Generics.Defaults, System.Diagnostics', 'RunEarly']));
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, ONLY_UNIT), Format(SCOPE_UNIT,
      ['R23kOnly', 'System.Generics.Defaults, System.Diagnostics', 'RunOnly']));
    FDb:= TPath.Combine(FWork, 'r23k.sqlite');
    var Lib: string:= GetEnvironmentVariable(ENV_LIBRARY);
    if Lib = '' then Lib:= LIBRARY_DB;
    var Ix: TDLProcResult:= Engine(['index', '--project', TPath.Combine(FWork, PROG + '.dpr'), '--db', FDb,
      '--library-db', Lib]);
    if not TFile.Exists(FDb) then
      raise EX23kSetup.Create('index made no db: ' + Copy(Ix.Both, 1, MSG_LEN));
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-21 v230 XRES23K: not swallowed: FSetupError keeps the message and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV230xres23kTypeShadow.TearDownFixture;
begin
  if FWork <> '' then
    TDLWorkDir.Drop(FWork);
end;

{ The project symbol (qualified name) or else the external target bound by the call / member access named pName
  on line pLine of unit pUnit; '' when unbound. The bound row wins when the name has several refs there. }
function TDLV230xres23kTypeShadow.Probe(const pUnit: string; pLine: Integer; const pName: string): string;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Sql: string:= 'SELECT MAX(COALESCE((SELECT qualified_name FROM symbols WHERE id = r.symbol_id), ' +
    'r.external_target, ''-'')) FROM refs r JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%\' + pUnit +
    ''' AND r.start_line = ' + IntToStr(pLine) + ' AND r.name_text = ''' + pName +
    ''' AND r.kind IN (''call'', ''member-access'')';
  var Run: TDLProcResult:= Engine(['sql', '--query', Sql, '--db', FDb, '--json']);
  var M: TMatch:= TRegEx.Match(Run.StdOut, '"rows"\s*:\s*\[\s*\[\s*"([^"]*)"');
  if not M.Success then
    raise EX23kSetup.Create('sql gave no row for ' + pName + ': ' + Copy(Run.Both, 1, MSG_LEN));
  Result:= if M.Groups[1].Value = '-' then '' else M.Groups[1].Value;
end;

procedure TDLV230xres23kTypeShadow.S1LibraryUsedLaterWinsGeneric;
begin
  Assert.AreEqual(LIB_DEFAULT, Probe(EARLY_UNIT, LN_DEFAULT, 'Default'), 'TComparer<Integer>.Default, library last');
end;

procedure TDLV230xres23kTypeShadow.S2LibraryUsedLaterTypesVariable;
begin
  Assert.AreEqual('System.Diagnostics.TStopwatch.Start', Probe(EARLY_UNIT, LN_START, 'Start'), 'W.Start, library last');
end;

procedure TDLV230xres23kTypeShadow.S3HiddenProjectMemberUnbound;
begin
  Assert.AreEqual('', Probe(EARLY_UNIT, LN_MARK, 'Mark'), 'W.Mark, library last');
end;

procedure TDLV230xres23kTypeShadow.Q1QualifierNamesLibraryUnit;
begin
  Assert.AreEqual(LIB_DEFAULT, Probe(CMP_UNIT, LN_QUALIFIED, 'Default'), 'System.Generics.Defaults.TComparer<T>.Default');
end;

procedure TDLV230xres23kTypeShadow.G1CastPastPrivateProjectType;
begin
  Assert.AreEqual(LIB_EQUALS, Probe(GEN_UNIT, LN_GEN_CAST, 'Equals'), 'IEqualityComparer<T>(P).Equals, uses R23kCmp');
end;

procedure TDLV230xres23kTypeShadow.G2CastWithoutProjectUnit;
begin
  Assert.AreEqual(LIB_EQUALS, Probe(GEN_NO_UNIT, LN_GEN_NO_CAST, 'Equals'), 'IEqualityComparer<T>(P).Equals');
end;

procedure TDLV230xres23kTypeShadow.C1ProjectUsedLaterWinsGeneric;
begin
  Assert.AreEqual(PRJ_DEFAULT, Probe(LATE_UNIT, LN_DEFAULT, 'Default'));
end;

procedure TDLV230xres23kTypeShadow.C2ProjectUsedLaterTypesVariable;
begin
  Assert.AreEqual('R23kSw.TStopwatch.Mark', Probe(LATE_UNIT, LN_MARK, 'Mark'));
end;

procedure TDLV230xres23kTypeShadow.C3ProjectTypeLacksLibraryMember;
begin
  Assert.AreEqual('', Probe(LATE_UNIT, LN_START, 'Start'));
end;

procedure TDLV230xres23kTypeShadow.C4OnlyLibraryUsed;
begin
  Assert.AreEqual(LIB_DEFAULT, Probe(ONLY_UNIT, LN_DEFAULT, 'Default'));
end;

procedure TDLV230xres23kTypeShadow.C5ProjectDefaultChainsToLibraryCompare;
begin
  Assert.AreEqual('System.Generics.Defaults.IComparer.Compare', Probe(LATE_UNIT, LN_COMPARE, 'Compare'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230xres23kTypeShadow);

end.