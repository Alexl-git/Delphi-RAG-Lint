unit DLT.CR.BindNearestDcc;

/// <summary>What dcc64 itself says about the rule TCallResolver.NarrowToNearest encodes (E-BIND-NEAREST-WINS):
/// "a level with no `overload` directive hides every deeper level; a level with `overload` lets the lookup
/// go on". Each case is a whole program that must compile, or be refused. Case P (a wrong-typed call with no
/// hiding at all) is the positive control: it must be refused, so a harness that always answers "compiled"
/// fails. Case R runs the program: a renamed-parameter override is the overridden twin (a TBase reference
/// dispatches to TKid.M).</summary>
/// <remarks>Twin of tests\callresolve\run_bind_nearest_dcc.ps1. The old runner has 0 Check lines (a case
/// table whose rows print PASS / FAIL): one test per distinct assertion (9 cases P, A..H, plus R) = 10
/// tests. Spawns dcc64.exe through TDLProcess (the compiler is the subject; the engine is not used).
/// Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_bind_nearest_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrBindNearestDccTest = class
  strict private
    FWork: string;
    function Compile(const pId, pSource: string): Boolean;
  public
    /// <summary>Makes the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The case program compiles exactly when dcc is expected to accept it.</summary>
    /// <param name="pId">Case letter (P, A..H).</param>
    [Test]
    [TestCase('P control: no such overload anywhere (wrong argument type is refused)', 'P')]
    [TestCase('A no hiding: both base overloads reachable', 'A')]
    [TestCase('B kid without overload hides the base', 'B')]
    [TestCase('C kid with overload lets the lookup go on', 'C')]
    [TestCase('D override without overload does NOT hide the sibling overload', 'D')]
    [TestCase('E override with overload keeps the sibling visible', 'E')]
    [TestCase('F reintroduce without overload hides', 'F')]
    [TestCase('G override that renames its parameter (names take no part in override matching)', 'G')]
    [TestCase('H control: override that changes the parameter TYPE is refused', 'H')]
    procedure CaseCompiles(const pId: string);
    /// <summary>R renamed-param override is the overridden twin: a TBase ref dispatches to TKid.M (prints KID).</summary>
    [Test] procedure RenamedParamOverrideDispatches;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.WorkDir;

const
  DCC = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\dcc64.exe';  // dl:ok hardcoded-absolute-path@203b -- REVIEWED 2026-12-03 DTEST1a-3: the installed Delphi compiler path, as in the old runner; the test is skipped when absent
  CRLF = #13#10;
  BASE = '  TBase = class' + CRLF + '    procedure M(A: Integer); overload; virtual;' + CRLF +
    '    procedure M(const S: string); overload;' + CRLF + '  end;' + CRLF;
  IMPL_COMMON = 'procedure TBase.M(A: Integer); begin end;' + CRLF + 'procedure TBase.M(const S: string); begin end;' + CRLF;
  TIMEOUT_MS = 120000;

function KidClass(const pDecl: string): string;
begin
  Result:= '  TKid = class(TBase)' + CRLF + '    procedure ' + pDecl + ';' + CRLF + '  end;';
end;

function TDLCrBindNearestDccTest.Compile(const pId, pSource: string): Boolean;
begin
  var Dpr: string:= TPath.Combine(FWork, pId + '.dpr');
  TDLWorkDir.WriteAsciiCrlf(Dpr, pSource);
  var R: TDLProcResult:= TDLProcess.Run(DCC, ['-Q', '-CC', '-E' + FWork, '-NU' + FWork, '-NSSystem', Dpr], FWork, TIMEOUT_MS);
  Result:= (R.ExitCode = 0) and not R.TimedOut;
end;

procedure TDLCrBindNearestDccTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('nearestdcc');
end;

procedure TDLCrBindNearestDccTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrBindNearestDccTest.CaseCompiles(const pId: string);
begin
  Assert.IsTrue(TFile.Exists(DCC), 'no compiler at ' + DCC);
  var Kid: string:= '  TKid = class(TBase) end;';
  var Impl: string:= '';
  var Call: string:= 'K.M(''x'')';
  var Must: Boolean:= True;
  case pId[1] of
    'P':
      begin
        Call:= 'K.M(1.5)';
        Must:= False;
      end;
    'B':
      begin
        Kid:= KidClass('M(X: Double)');
        Impl:= 'procedure TKid.M(X: Double); begin end;';
        Must:= False;
      end;
    'C':
      begin
        Kid:= KidClass('M(X: Double); overload');
        Impl:= 'procedure TKid.M(X: Double); begin end;';
      end;
    'D':
      begin
        Kid:= KidClass('M(A: Integer); override');
        Impl:= 'procedure TKid.M(A: Integer); begin end;';
      end;
    'E':
      begin
        Kid:= KidClass('M(A: Integer); overload; override');
        Impl:= 'procedure TKid.M(A: Integer); begin end;';
      end;
    'F':
      begin
        Kid:= KidClass('M(A: Integer); reintroduce');
        Impl:= 'procedure TKid.M(A: Integer); begin end;';
        Must:= False;
      end;
    'G':
      begin
        Kid:= KidClass('M(B: Integer); override');
        Impl:= 'procedure TKid.M(B: Integer); begin end;';
        Call:= 'K.M(1)';
      end;
    'H':
      begin
        Kid:= KidClass('M(B: Double); override');
        Impl:= 'procedure TKid.M(B: Double); begin end;';
        Call:= 'K.M(1)';
        Must:= False;
      end;
  end;
  var Id: string:= 'p' + pId;
  var Src: string:= 'program ' + Id + ';' + CRLF + 'type' + CRLF + BASE + Kid + CRLF + IMPL_COMMON + Impl + CRLF +
    'var K: TKid;' + CRLF + 'begin' + CRLF + '  K:= TKid.Create;' + CRLF + '  ' + Call + ';' + CRLF + '  K.Free;' + CRLF + 'end.' + CRLF;
  Assert.AreEqual(Must, Compile(Id, Src), 'compiled vs expected (' + pId + ')');
end;

procedure TDLCrBindNearestDccTest.RenamedParamOverrideDispatches;
begin
  Assert.IsTrue(TFile.Exists(DCC), 'no compiler at ' + DCC);
  var Src: string:= 'program pR;' + CRLF + '{$APPTYPE CONSOLE}' + CRLF + 'type' + CRLF + '  TBase = class' + CRLF +
    '    procedure M(A: Integer); virtual;' + CRLF + '  end;' + CRLF + '  TKid = class(TBase)' + CRLF +
    '    procedure M(B: Integer); override;' + CRLF + '  end;' + CRLF +
    'procedure TBase.M(A: Integer); begin Write(''BASE''); end;' + CRLF +
    'procedure TKid.M(B: Integer); begin Write(''KID''); end;' + CRLF +
    'var B: TBase;' + CRLF + 'begin' + CRLF + '  B:= TKid.Create;' + CRLF + '  B.M(1);' + CRLF + '  B.Free;' + CRLF + 'end.' + CRLF;
  Compile('pR', Src);
  var Exe: string:= TPath.Combine(FWork, 'pR.exe');
  Assert.IsTrue(TFile.Exists(Exe), 'no exe built');
  var R: TDLProcResult:= TDLProcess.Run(Exe, [], FWork, TIMEOUT_MS);
  Assert.AreEqual('KID', R.StdOut.Trim, False, 'renamed-param override output');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrBindNearestDccTest);

end.
