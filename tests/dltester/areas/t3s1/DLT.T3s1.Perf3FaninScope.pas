unit DLT.T3s1.Perf3FaninScope;

/// <summary>Twin of run_v162_perf3_fanin_scope.ps1: `lint &lt;file&gt;` computes fan-in over only the classes that CAN couple to the file's classes (profile line "fan-in sources n of m class(es)"); lint-all still scans every class.</summary>
/// <remarks>Same seven checks as the runner (SANITY, F1, F2, F3, F3b, F4, F4b -> 7 tests). Fixture: THub, 21 classes in uUsers that hold a THub, 6 classes in uOther that never name it, a class-free uEmpty (generated here, as the runner does). The engine is SPAWNED with --rules-dir at the repo rules; DRAGLINT_PROFILE is set around each call; stdout and stderr merged as the runner's 2&gt;&amp;1. Category t3s1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v162_perf3_fanin_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s1')]
  TDLT3s1Perf3FaninScopeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1Perf3FaninScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common;

const
  UserClasses = 21;
  OtherClasses = 6;

/// <summary>Class declarations TU1..TUn (or TO1..TOn), the runner's generated block.</summary>
function ClassBlock(const pPrefix: string; pCount: Integer; const pField: string): string;
begin
  Result:= '';
  for var I: Integer:= 1 to pCount do
    Result:= Result + (if I > 1 then #10 else '') + '  ' + pPrefix + IntToStr(I) + ' = class'#10'  public'#10'    ' + pField + #10'  end;';
end;

/// <summary>The "fan-in sources n of m class(es)" profile numbers, -1/-1 when the line is missing.</summary>
procedure Scanned(const pText: string; out pN, pM: Integer);
begin
  var M: TMatch:= TRegEx.Match(pText, 'fan-in sources\s+(\d+) of (\d+) class\(es\)');
  pN:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
  pM:= (if M.Success then StrToInt(M.Groups[2].Value) else -1);
end;

procedure TDLT3s1Perf3FaninScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s1fanin');
  try
    Fx.Put('proj\uHub.pas', 'unit uHub;'#10#10'interface'#10#10'type'#10'  THub = class'#10'  end;'#10#10'implementation'#10#10'end.'#10);
    Fx.Put('proj\uUsers.pas', 'unit uUsers;'#10#10'interface'#10#10'uses'#10'  uHub;'#10#10'type'#10 + ClassBlock('TU', UserClasses, 'F: THub;') + #10#10'implementation'#10#10'end.'#10);
    Fx.Put('proj\uOther.pas', 'unit uOther;'#10#10'interface'#10#10'type'#10 + ClassBlock('TO', OtherClasses, 'N: Integer;') + #10#10'implementation'#10#10'end.'#10);
    Fx.Put('proj\uEmpty.pas', 'unit uEmpty;'#10#10'interface'#10#10'function Nothing: Integer;'#10#10'implementation'#10#10 +
      'function Nothing: Integer;'#10'begin'#10'  Result:= 0;'#10'end;'#10#10'end.'#10);
    var Db: string:= Fx.P('fi.sqlite');
    var Rules: string:= TDLPaths.Repo('rules');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('proj'), '--db', Db]);
    FRec.Add('SANITY: fixture indexed', Ix.ExitCode = 0, Ix.Both);

    var Hub: string:= TT3.Profiled(Fx, ['lint', Fx.P('proj\uHub.pas'), '--db', Db, '--rules-dir', Rules, '--enable', 'fan-in']);
    FRec.Add('F1  CONTROL: THub reported with Ca 21', Hub.Contains('THub is referenced by 21 other classes'), 'no fan-in line for THub');
    var N, M: Integer;
    Scanned(Hub, N, M);
    FRec.Add('F2  lint uHub.pas scans only classes that name THub', (N >= UserClasses) and (N < M), 'profile line "fan-in sources <n> of <m> class(es)" missing or not narrowed: ' + IntToStr(N) + ' of ' + IntToStr(M));

    var Emp: string:= TT3.Profiled(Fx, ['lint', Fx.P('proj\uEmpty.pas'), '--db', Db, '--rules-dir', Rules, '--enable', 'fan-in']);
    Scanned(Emp, N, M);
    FRec.Add('F3  lint uEmpty.pas (no class) scans 0 source classes', N = 0, 'profile line missing or non-zero: ' + IntToStr(N) + ' of ' + IntToStr(M));
    FRec.Add('F3b lint uEmpty.pas reports no fan-in', not TRegEx.IsMatch(Emp, 'is referenced by \d+ other classes'));

    var All: string:= TT3.Profiled(Fx, ['lint-all', '--db', Db, '--rules-dir', Rules, '--enable', 'fan-in']);
    Scanned(All, N, M);
    FRec.Add('F4  lint-all scans every class', (N > 0) and (N = M), IntToStr(N) + ' of ' + IntToStr(M));
    FRec.Add('F4b lint-all reports THub fan-in', All.Contains('THub is referenced by 21 other classes'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s1Perf3FaninScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s1Perf3FaninScopeTest.T1Perf3FaninScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Perf3FaninScopeCheck', ['SANITY: fixture indexed', 'F1  CONTROL: THub reported with Ca 21', 'F2  lint uHub.pas scans only classes that name THub',
    'F3  lint uEmpty.pas (no class) scans 0 source classes', 'F3b lint uEmpty.pas reports no fan-in', 'F4  lint-all scans every class', 'F4b lint-all reports THub fan-in']);
  TDUnitX.RegisterTestFixture(TDLT3s1Perf3FaninScopeTest);

end.
