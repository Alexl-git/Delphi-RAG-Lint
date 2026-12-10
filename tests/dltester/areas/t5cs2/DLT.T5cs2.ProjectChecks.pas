unit DLT.T5cs2.ProjectChecks;

/// <summary>Twin of tests\projectchecks\run_projectchecks_tests.ps1 : the runner compiles the console test program and runs it; this twin links the same engine units into DLTester1 and ports every Check of the program as one DUnitX test (39 tests, 1:1 with the runner's PASS/FAIL lines).</summary>
/// <remarks> The whole script runs ONCE in [SetupFixture]; each Check is recorded (TC4Rec) and one test case per check id asserts it. A duplicate check name gets the suffix ' #n' (n = occurrence). An exception that escapes a script step is counted and fails the extra test 'no exception escaped the script' (the runner prints EXCEPTION and exits 1). Scratch folders come from DLT.Temp. Category t5cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>tests\projectchecks\run_projectchecks_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs2')]
  TDLT5cs2ProjectChecksTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner's program.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure ProjectChecksCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Temp,
  DRagLint.Lint.ProjectChecks.Parse;

var
  GRec: TC4Rec;
  GSeen: TArray<string>;
  GExc: Integer;
  GTmp: string;

/// <summary>The runner's Check: records the outcome under its name (duplicates get ' #n').</summary>
procedure Check(const AName: string; ACond: Boolean);
var
  Id: string;
  N, K: Integer;
begin
  N:= 1;
  for K:= 0 to High(GSeen) do
    if GSeen[K] = AName then Inc(N);
  SetLength(GSeen, Length(GSeen) + 1);
  GSeen[High(GSeen)]:= AName;
  Id:= AName;
  if N > 1 then Id:= AName + ' #' + IntToStr(N);
  GRec.Add(Id, ACond, 'FAIL  ' + AName);
end;





function HasName(const AArr: TArray<string>; const AName: string): Boolean;
var
  S: string;
begin
  Result:= False;
  for S in AArr do
    if SameText(S, AName) then Exit(True);
end;

procedure TestNormUnit;
begin
  // FP-9: dotted unit names must normalize consistently on both sides so a
  // unit registered as 'Foo.ViewModel.pas' matches the used 'Foo.ViewModel'.
  Check('NormUnit dotted keeps last segment',
    NormUnit('Foo.ViewModel') = 'viewmodel');
  Check('NormUnit dotted .pas strips only source ext',
    NormUnit('Foo.ViewModel.pas') = 'viewmodel');
  Check('NormUnit dotted name == its .pas file',
    NormUnit('uDefineSerialNumbers.ViewModel') = NormUnit('uDefineSerialNumbers.ViewModel.pas'));
  Check('NormUnit RTL namespaced -> last segment',
    NormUnit('System.SysUtils') = 'sysutils');
  Check('NormUnit plain .pas',
    NormUnit('uMyUnit.pas') = 'umyunit');
  Check('NormUnit bare ident',
    NormUnit('Forms') = 'forms');
end;

procedure TestUsesParse;
const
  DPR =
    'program Demo;'#13#10 +
    'uses'#13#10 +
    '  uMain in ''uMain.pas'' {frmMAIN},'#13#10 +
    '  {$IFDEF EUREKALOG}'#13#10 +
    '  EMapWin32,'#13#10 +
    '  {$ENDIF}'#13#10 +
    '  uStations in ''uStations.pas'' {frmStations: TfrmStations}; // trailing'#13#10 +
    'begin'#13#10 +
    'end.'#13#10;
var
  Names: TArray<string>;
  Line : Integer;
begin
  Names:= ParseUsesFromContent(DPR, Line);
  // FP-8: real units survive...
  Check('uses keeps uMain',        HasName(Names, 'uMain'));
  Check('uses keeps EMapWin32',    HasName(Names, 'EMapWin32'));
  Check('uses keeps uStations',    HasName(Names, 'uStations'));
  // ...but form/type hints and directives are NOT extracted as units.
  Check('uses drops frmMAIN hint',      not HasName(Names, 'frmMAIN'));
  Check('uses drops frmStations hint',  not HasName(Names, 'frmStations'));
  Check('uses drops TfrmStations type', not HasName(Names, 'TfrmStations'));
  Check('uses drops IFDEF directive',   not HasName(Names, 'IFDEF'));
  Check('uses drops ENDIF directive',   not HasName(Names, 'ENDIF'));
  Check('uses drops EUREKALOG token',   not HasName(Names, 'EUREKALOG'));
  Check('uses start line is 2',         Line = 2);
end;

procedure TestStripComments;
begin
  // String literals must survive; brace/line/block comments become blanks of
  // equal length (so byte offsets and line numbers are preserved).
  Check('strip keeps string literal',
    Pos('''keep.pas''', StripPasCommentsKeepLayout('A in ''keep.pas'' {drop}')) > 0);  // dl:ok pos-for-contains@2148 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('strip preserves length',
    Length(StripPasCommentsKeepLayout('X{abc}Y')) = Length('X{abc}Y'));
  Check('strip removes brace body',
    Pos('abc', StripPasCommentsKeepLayout('X{abc}Y')) = 0);  // dl:ok pos-for-contains@8f40 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('strip removes line comment',
    Pos('gone', StripPasCommentsKeepLayout('keep // gone'#10'next')) = 0);  // dl:ok pos-for-contains@1ea6 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
  Check('strip keeps newline',
    Pos(#10, StripPasCommentsKeepLayout('keep // gone'#10'next')) > 0);  // dl:ok pos-for-contains@4b73 -- REVIEWED 2026-12-07 DTEST5C-LINT: Pos(..) > 0 kept as ported so the twin stays line-diffable against the legacy run_*.ps1
end;

procedure TestUsedUnitResolvable;
var
  MemberSet: TArray<string>;
  LibSet   : TArray<string>;
  IsMember : TFunc<string, Boolean>;
  IsLib    : TFunc<string, Boolean>;
  function R(const AUnit: string): TUnitResolution;
  begin Result := ResolveUsedUnit(AUnit, IsMember, IsLib); end;
begin
  MemberSet := ['takejob'];             // a sibling project unit already indexed
  LibSet    := ['dbtables', 'sysutils'];// what the Win32 library fixture "knows"
  // NOTE: IsMember/IsLib must be TFunc<string,Boolean>-typed local vars assigned
  // via anonymous-method literals, NOT nested `function` declarations -- dcc64
  // cannot implicitly convert a nested routine into a `reference to function`
  // value (E2555 "Cannot capture symbol"). The literals call the unit-level
  // HasName helper (defined above) since anonymous methods likewise cannot
  // capture a sibling *nested* routine, only outer local variables.
  IsMember := function(AN: string): Boolean begin Result := HasName(MemberSet, AN); end;
  IsLib    := function(AN: string): Boolean begin Result := HasName(LibSet, AN);    end;

  // Orpheus: not member, not lib, not alias, not RTL -> FLAG.
  Check('ovctcmmn is unresolvable', not R('ovctcmmn').Resolvable);
  Check('ovctcmmn via = none', R('ovctcmmn').Via = urvNone);

  // BDE on Win32: library knows dbtables -> resolvable.
  Check('Bde.DBTables resolvable via library (win32)', R('Bde.DBTables').Resolvable);
  Check('Bde.DBTables via = library', R('Bde.DBTables').Via = urvLibrary);

  // Standard alias: WinTypes -> resolvable via alias even if lib/member miss.
  Check('WinTypes resolvable via alias', R('WinTypes').Resolvable);
  Check('WinTypes via = alias', R('WinTypes').Via = urvAlias);

  // RTL namespace safety net: System.SysUtils, Vcl.Forms resolvable.
  Check('System.SysUtils resolvable via rtl-namespace or library',
    R('System.SysUtils').Resolvable);
  Check('Vcl.Forms resolvable via rtl-namespace', R('Vcl.Forms').Resolvable);
  Check('Vcl.Forms via = rtl-namespace', R('Vcl.Forms').Via = urvRtlNamespace);

  // Project member wins first.
  Check('TakeJob resolvable via project member', R('TakeJob').Resolvable);
  Check('TakeJob via = project-member', R('TakeJob').Via = urvProjectMember);

  // Alias table direct predicate.
  Check('IsStandardUnitAlias WinProcs', IsStandardUnitAlias('WinProcs'));
  Check('IsStandardUnitAlias DbiTypes', IsStandardUnitAlias('DbiTypes'));
  Check('IsStandardUnitAlias not-a-unit', not IsStandardUnitAlias('ovctcmmn'));

  // RTL namespace predicate (dotted + bare classics).
  Check('IsRtlNamespaceUnit System.Classes', IsRtlNamespaceUnit('System.Classes'));
  Check('IsRtlNamespaceUnit Winapi.Windows', IsRtlNamespaceUnit('Winapi.Windows'));
  Check('IsRtlNamespaceUnit bare Forms', IsRtlNamespaceUnit('Forms'));
  Check('IsRtlNamespaceUnit not ovctcmmn', not IsRtlNamespaceUnit('ovctcmmn'));
end;

procedure RunScript;
begin
  try
    TestNormUnit;
    TestUsesParse;
    TestStripComments;
    TestUsedUnitResolvable;
  except
    on E: Exception do
    begin
      Writeln('EXCEPTION ', E.ClassName, ': ', E.Message);
      Inc(GExc);
    end;
  end;
end;

procedure TDLT5cs2ProjectChecksTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  GRec:= FRec;
  GSeen:= nil;
  GExc:= 0;
  GTmp:= TDLTemp.NewTestDir('TDLT5cs2ProjectChecksTest', 'script');
  RunScript;
  FRec.Add('no exception escaped the script', GExc = 0, 'exceptions: ' + IntToStr(GExc));
end;

procedure TDLT5cs2ProjectChecksTest.TearDownFixture;
begin
  GRec:= nil;
  FRec.Free;
end;

procedure TDLT5cs2ProjectChecksTest.ProjectChecksCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('ProjectChecksCheck', [
    'NormUnit dotted keeps last segment',
    'NormUnit dotted .pas strips only source ext',
    'NormUnit dotted name == its .pas file',
    'NormUnit RTL namespaced -> last segment',
    'NormUnit plain .pas',
    'NormUnit bare ident',
    'uses keeps uMain',
    'uses keeps EMapWin32',
    'uses keeps uStations',
    'uses drops frmMAIN hint',
    'uses drops frmStations hint',
    'uses drops TfrmStations type',
    'uses drops IFDEF directive',
    'uses drops ENDIF directive',
    'uses drops EUREKALOG token',
    'uses start line is 2',
    'strip keeps string literal',
    'strip preserves length',
    'strip removes brace body',
    'strip removes line comment',
    'strip keeps newline',
    'ovctcmmn is unresolvable',
    'ovctcmmn via = none',
    'Bde.DBTables resolvable via library (win32)',
    'Bde.DBTables via = library',
    'WinTypes resolvable via alias',
    'WinTypes via = alias',
    'System.SysUtils resolvable via rtl-namespace or library',
    'Vcl.Forms resolvable via rtl-namespace',
    'Vcl.Forms via = rtl-namespace',
    'TakeJob resolvable via project member',
    'TakeJob via = project-member',
    'IsStandardUnitAlias WinProcs',
    'IsStandardUnitAlias DbiTypes',
    'IsStandardUnitAlias not-a-unit',
    'IsRtlNamespaceUnit System.Classes',
    'IsRtlNamespaceUnit Winapi.Windows',
    'IsRtlNamespaceUnit bare Forms',
    'IsRtlNamespaceUnit not ovctcmmn',
    'no exception escaped the script'
  ]);
  TDUnitX.RegisterTestFixture(TDLT5cs2ProjectChecksTest);

end.
