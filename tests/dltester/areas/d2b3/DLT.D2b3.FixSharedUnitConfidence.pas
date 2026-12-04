unit DLT.D2b3.FixSharedUnitConfidence;

/// <summary>Two project databases over one dl:shared unit converge: a certain caller from A is not downgraded by B (run_doc_fix_shared_unit_confidence.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_fix_shared_unit_confidence.ps1 (15 tests, same expectations). Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Identifies one recorded check of the fixture.</summary>
  TChkId = (ckSetupBothIndexes,
    ckSetupBLacksTypes,
    ckSetupAHoldsTypes,
    ckControlBMarker,
    ckControlADrift,
    ckControlACertain,
    ckControlAOneEntry,
    ckCaseBKeepsTagged,
    ckCaseBNoDowngrade,
    ckCaseBNoDrift,
    ckRound1Identical,
    ckRound1ZeroDrift,
    ckRound2Identical,
    ckRound2ZeroDrift,
    ckStillAsciiCrlf);

  /// <summary>Projects A and B document the same shared unit; A sees a type alias that B cannot.</summary>
  [TestFixture]
  [Category('d2b3')]
  TDLD2b3FixSharedUnitConfidenceTest = class
  strict private
    FWork: string;
    FFlags: array[TChkId] of Boolean;
    FMsgs: array[TChkId] of string;
    procedure Chk(pIdx: TChkId; pOk: Boolean; const pMsg: string);
    procedure Pass(pIdx: TChkId);
  public
    /// <summary>Runs the whole sequence once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>setup: both indexes built.</summary>
    [Test] procedure SetupBothIndexes;
    /// <summary>setup: B does NOT hold uTypes.</summary>
    [Test] procedure SetupBLacksTypes;
    /// <summary>setup: A DOES hold uTypes.TAlias.</summary>
    [Test] procedure SetupAHoldsTypes;
    /// <summary>CONTROL-B B renders the caller with the uncertainty marker.</summary>
    [Test] procedure ControlBMarker;
    /// <summary>CONTROL-A A sees the upgrade as drift.</summary>
    [Test] procedure ControlADrift;
    /// <summary>CONTROL-A A wrote the caller CERTAIN.</summary>
    [Test] procedure ControlACertain;
    /// <summary>CONTROL-A exactly one entry for the caller.</summary>
    [Test] procedure ControlAOneEntry;
    /// <summary>CASE-B B leaves A's tagged entry alone.</summary>
    [Test] procedure CaseBKeepsTagged;
    /// <summary>CASE-B and KEPT it certain.</summary>
    [Test] procedure CaseBNoDowngrade;
    /// <summary>CASE-B B reports no drift after its adoption.</summary>
    [Test] procedure CaseBNoDrift;
    /// <summary>CONVERGE round 1 A then B: byte-identical.</summary>
    [Test] procedure Round1Identical;
    /// <summary>CONVERGE round 1 A reports 0, B reports 0.</summary>
    [Test] procedure Round1ZeroDrift;
    /// <summary>CONVERGE round 2 A then B: byte-identical.</summary>
    [Test] procedure Round2Identical;
    /// <summary>CONVERGE round 2 A reports 0, B reports 0.</summary>
    [Test] procedure Round2ZeroDrift;
    /// <summary>the file is still 7-bit ASCII with CRLF.</summary>
    [Test] procedure StillAsciiCrlf;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Doc1.Util,
  DLT.Engine,
  DLT.WorkDir;

const
  CMaxAscii = 127;
  CShared = '''
unit uShared;   // dl:shared A, B
interface
type
  TShared = class
  public
    procedure Foo;
  end;
procedure Direct;
implementation
procedure TShared.Foo; begin end;
// A RESOLVED caller in every project, so B's list is MIXED: the ? marker
// renders only beside a resolved anchor (a wholly-guessed list is dropped).
procedure Direct;
var S: TShared;
begin
  S:= TShared.Create;
  S.Foo;
end;
end.
''';
  CTypes = '''
unit uTypes;
interface
uses uShared;
type
  TAlias = TShared;
implementation
end.
''';
  CCaller = '''
unit uCaller;
interface
procedure CallIt;
implementation
uses uShared, uTypes;
type
  TLocal = TAlias;
var V: TLocal;
procedure CallIt;
begin
  V.Foo;
end;
end.
''';
  CDprA = '''
program A;
uses uShared in 'uShared.pas', uTypes in 'aonly\uTypes.pas', uCaller in 'uCaller.pas';
begin
end.
''';
  CDprB = '''
program B;
uses uShared in 'uShared.pas', uCaller in 'uCaller.pas';
begin
end.
''';

procedure TDLD2b3FixSharedUnitConfidenceTest.Chk(pIdx: TChkId; pOk: Boolean; const pMsg: string);
begin
  FFlags[pIdx]:= pOk;
  FMsgs[pIdx]:= pMsg;
end;

procedure TDLD2b3FixSharedUnitConfidenceTest.Pass(pIdx: TChkId);
begin
  Assert.IsTrue(FFlags[pIdx], FMsgs[pIdx]);
end;

procedure TDLD2b3FixSharedUnitConfidenceTest.SetupFixture;
var
  UShared, DbA, DbB, Proj: string;

  procedure Reindex;
  begin
    TDLEngine.Run(['index', '--project', Proj + '\A.dpr', '--db', DbA], FWork);
    TDLEngine.Run(['index', '--project', Proj + '\B.dpr', '--db', DbB], FWork);
  end;

  function DriftOne(const pDb, pId: string): Integer;
  begin
    var O: string:= TD1.Spawn(['lint', UShared, '--db', pDb, '--project-rules', '--rule', pId], FWork).Both;
    var M: TMatch:= TRegEx.Match(O, '(\d+) finding\(s\)');
    Result:= if M.Success then StrToInt(M.Groups[1].Value) else -1;
  end;

  function Drift(const pDb: string): Integer;
  begin
    var A: Integer:= DriftOne(pDb, 'doc-drift');
    var B: Integer:= DriftOne(pDb, 'doc-engine-refresh');
    Result:= if (A < 0) or (B < 0) then -1 else A + B;
  end;

  procedure Fix(const pDb: string);
  begin
    TD1.Spawn(['lint', UShared, '--db', pDb, '--project-rules', '--rule', 'doc-engine-refresh', '--fix', '--apply', '--no-compile-gate'], FWork);
    Reindex;
  end;

  function CalledFromFoo: string;
  begin
    var Blk: string:= TD1.BlockAbove(TD1.Lines(TD1.Get(UShared)), 'procedure Foo;');
    var M: TMatch:= TRegEx.Match(Blk, '<para>Called from: ([^<]*)</para>');
    Result:= if M.Success then M.Groups[1].Value else '';
  end;

begin
  FWork:= TDLWorkDir.New('d2b3conf');
  Proj:= FWork + '\proj';
  TDirectory.CreateDirectory(Proj + '\aonly');
  UShared:= Proj + '\uShared.pas';
  TD1.Put(UShared, CShared);
  TD1.Put(Proj + '\aonly\uTypes.pas', CTypes);
  TD1.Put(Proj + '\uCaller.pas', CCaller);
  TD1.Put(Proj + '\A.dpr', CDprA);
  TD1.Put(Proj + '\B.dpr', CDprB);
  DbA:= FWork + '\A.sqlite';
  DbB:= FWork + '\B.sqlite';
  Reindex;
  Chk(ckSetupBothIndexes, TFile.Exists(DbA) and TFile.Exists(DbB), 'index missing');
  var Q: string:= TDLEngine.Run(['query', '--name', 'TAlias', '--db', DbB, '--exact'], FWork).StdOut;
  Chk(ckSetupBLacksTypes, not TD1.M(Q, 'uTypes'), 'TAlias present in B.sqlite');
  Q:= TDLEngine.Run(['query', '--name', 'TAlias', '--db', DbA, '--exact'], FWork).StdOut;
  Chk(ckSetupAHoldsTypes, TD1.M(Q, 'uTypes'), 'TAlias absent from A.sqlite');
  TD1.Spawn(['document', '--unit', UShared, '--db', DbB, '--apply'], FWork);
  Reindex;
  var Cf: string:= CalledFromFoo;
  Chk(ckControlBMarker, TD1.M(Cf, 'uCaller\.CallIt \(uCaller\.pas\) \?'), Cf);
  Chk(ckControlADrift, Drift(DbA) > 0, 'A sees no drift');
  Fix(DbA);
  Cf:= CalledFromFoo;
  Chk(ckControlACertain, TD1.M(Cf, 'uCaller\.CallIt \(uCaller\.pas\)') and not TD1.M(Cf, '\?'), Cf);
  Chk(ckControlAOneEntry, TRegEx.Matches(Cf, 'CallIt').Count = 1, Cf);
  Fix(DbB);
  Cf:= CalledFromFoo;
  Chk(ckCaseBKeepsTagged, TD1.M(Cf, '\[A\]uCaller\.CallIt'), Cf);
  Chk(ckCaseBNoDowngrade, not TD1.M(Cf, '\?'), Cf);
  Chk(ckCaseBNoDrift, Drift(DbB) = 0, 'B reports drift');
  for var Round: Integer:= 1 to 2 do
  begin
    var H0: string:= TD1.Md5(UShared);
    Fix(DbA);
    Fix(DbB);
    var H1: string:= TD1.Md5(UShared);
    Chk(if Round = 1 then ckRound1Identical else ckRound2Identical, H0 = H1, H0 + ' vs ' + H1);
    Chk(if Round = 1 then ckRound1ZeroDrift else ckRound2ZeroDrift, (Drift(DbA) = 0) and (Drift(DbB) = 0), 'drift after round ' + Round.ToString);
  end;
  var Bytes: TBytes:= TFile.ReadAllBytes(UShared);
  var High7: Boolean:= False;
  for var B: Byte in Bytes do
    if B > CMaxAscii then High7:= True;
  Chk(ckStillAsciiCrlf, (not High7) and (not TRegEx.IsMatch(TFile.ReadAllText(UShared, TEncoding.ANSI), '(?<!\r)\n')), 'bytes');
end;

procedure TDLD2b3FixSharedUnitConfidenceTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3FixSharedUnitConfidenceTest.SetupBothIndexes;
begin
  Pass(ckSetupBothIndexes);
end;

procedure TDLD2b3FixSharedUnitConfidenceTest.SetupBLacksTypes;
begin
  Pass(ckSetupBLacksTypes);
end;

procedure TDLD2b3FixSharedUnitConfidenceTest.SetupAHoldsTypes;
begin
  Pass(ckSetupAHoldsTypes);
end;

procedure TDLD2b3FixSharedUnitConfidenceTest.ControlBMarker;
begin
  Pass(ckControlBMarker);
end;

procedure TDLD2b3FixSharedUnitConfidenceTest.ControlADrift;
begin
  Pass(ckControlADrift);
end;

procedure TDLD2b3FixSharedUnitConfidenceTest.ControlACertain;
begin
  Pass(ckControlACertain);
end;

procedure TDLD2b3FixSharedUnitConfidenceTest.ControlAOneEntry;
begin
  Pass(ckControlAOneEntry);
end;

procedure TDLD2b3FixSharedUnitConfidenceTest.CaseBKeepsTagged;
begin
  Pass(ckCaseBKeepsTagged);
end;

procedure TDLD2b3FixSharedUnitConfidenceTest.CaseBNoDowngrade;
begin
  Pass(ckCaseBNoDowngrade);
end;

procedure TDLD2b3FixSharedUnitConfidenceTest.CaseBNoDrift;
begin
  Pass(ckCaseBNoDrift);
end;

procedure TDLD2b3FixSharedUnitConfidenceTest.Round1Identical;
begin
  Pass(ckRound1Identical);
end;

procedure TDLD2b3FixSharedUnitConfidenceTest.Round1ZeroDrift;
begin
  Pass(ckRound1ZeroDrift);
end;

procedure TDLD2b3FixSharedUnitConfidenceTest.Round2Identical;
begin
  Pass(ckRound2Identical);
end;

procedure TDLD2b3FixSharedUnitConfidenceTest.Round2ZeroDrift;
begin
  Pass(ckRound2ZeroDrift);
end;

procedure TDLD2b3FixSharedUnitConfidenceTest.StillAsciiCrlf;
begin
  Pass(ckStillAsciiCrlf);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3FixSharedUnitConfidenceTest);

end.
