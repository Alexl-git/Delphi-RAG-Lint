unit DLT.T2n1.FpOrm3;

/// <summary>Twin of run_v160_fp_orm3.ps1: four ORM3 false-positive shapes stay quiet while the true-positive control in the same fixture still fires (sql-injection-concat, used-before-assignment, duplicate-global-decl, hardcoded-connection-string).</summary>
/// <remarks>Same checks and expectations as the runner. The fixtures are the runner's here-strings, kept verbatim as tests\dltester\areas\t2n1\fixtures\fporm3_*.txt (a fixture line ending in // TP must carry a finding of the rule, every other line none). The engine runs in-process (TDLEngine); stdout and stderr are merged as the runner's 2&gt;&amp;1. Category t2n1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v160_fp_orm3.ps1 twin.</summary>
  [TestFixture]
  [Category('t2n1')]
  TDLT2n1FpOrm3Test = class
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
    procedure N5FpOrm3Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths;

/// <summary>The findings array of an engine output (from its first bracket); nil when none. The caller frees it.</summary>
function Findings(const pText: string): TJSONArray;
begin
  Result:= nil;
  var B: Integer:= pText.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(B));
  if J is TJSONArray then
    Result:= TJSONArray(J)
  else
    J.Free;
end;

/// <summary>Lines of the findings of one rule, unique and numerically sorted, comma-joined.</summary>
function LinesOf(const pText, pRule: string): string;
begin
  var L: TList<Integer>:= TList<Integer>.Create;
  var A: TJSONArray:= Findings(pText);
  try
    if A <> nil then
      for var V: TJSONValue in A do
        if (C4Str(V, 'rule') = pRule) and not L.Contains(C4Int(V, 'start_line')) then
          L.Add(C4Int(V, 'start_line'));
    L.Sort;
    Result:= '';
    for var N: Integer in L do
      Result:= Result + (if Result = '' then '' else ',') + IntToStr(N);
  finally
    A.Free;
    L.Free;
  end;
end;

/// <summary>Lines of a file that carry a // TP marker, comma-joined.</summary>
function MarkerLines(const pFile: string): string;
begin
  Result:= '';
  var Lines: TArray<string>:= TFile.ReadAllLines(pFile);
  for var I: Integer:= 0 to High(Lines) do
    if TRegEx.IsMatch(Lines[I], '//\s*TP\b') then
      Result:= Result + (if Result = '' then '' else ',') + IntToStr(I + 1);
end;

/// <summary>Runs `lint file --json --quiet --rules-dir --rule` and returns stdout and stderr.</summary>
function RunLint(pFx: TC4Fx; const pFile, pRule: string): string;
begin
  Result:= TDLEngine.Run(['lint', pFile, '--json', '--quiet', '--rules-dir', TDLPaths.Repo('rules'), '--rule', pRule], pFx.Work).Both;
end;

/// <summary>Copies a verbatim fixture text of this area into the scratch folder.</summary>
procedure PutFixture(pFx: TC4Fx; const pFixture, pTarget: string; const pFrom: string = ''; const pTo: string = '');
begin
  var T: string:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t2n1\fixtures\' + pFixture), TEncoding.ASCII);
  pFx.Put(pTarget, (if pFrom = '' then T else T.Replace(pFrom, pTo)));
end;

/// <summary>Records one exact-match check: the rule fires on the TP lines and nowhere else.</summary>
procedure CheckExact(pRec: TC4Rec; pFx: TC4Fx; const pTitle, pFile, pRule: string);
begin
  var Want: string:= MarkerLines(pFile);
  var Got: string:= LinesOf(RunLint(pFx, pFile, pRule), pRule);
  pRec.Add(pTitle + ' (fires exactly on the TP lines)', (Got = Want) and (Want <> ''), 'want [' + Want + '] got [' + Got + ']');
end;

/// <summary>Messages of the duplicate-global-decl findings whose message starts with a name, joined with a bar.</summary>
function DupMsg(pAll: TJSONArray; const pName: string): string;
begin
  Result:= '';
  if pAll = nil then
    Exit;
  for var V: TJSONValue in pAll do
    if (C4Str(V, 'rule') = 'duplicate-global-decl') and TRegEx.IsMatch(C4Str(V, 'message'), '^' + TRegEx.Escape(pName) + '\b') then
      Result:= Result + (if Result = '' then '' else ' | ') + C4Str(V, 'message');
end;

procedure TDLT2n1FpOrm3Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2nfporm3');
  try
    // shape 1: sql-injection-concat
    PutFixture(Fx, 'fporm3_uSqlArg.txt', 'uSqlArg.pas');
    CheckExact(FRec, Fx, 'sql-injection-concat', Fx.P('uSqlArg.pas'), 'sql-injection-concat');
    // shape 2: used-before-assignment
    PutFixture(Fx, 'fporm3_uFillRange.txt', 'uFillRange.pas');
    CheckExact(FRec, Fx, 'used-before-assignment', Fx.P('uFillRange.pas'), 'used-before-assignment');
    // shape 3: duplicate-global-decl
    PutFixture(Fx, 'fporm3_uPtr_template.txt', 'c3\uPtrA.pas', 'UNITNAME', 'uPtrA');
    PutFixture(Fx, 'fporm3_uPtr_template.txt', 'c3\uPtrB.pas', 'UNITNAME', 'uPtrB');
    Fx.Put('c3\uPtrA.pas', Fx.Text('c3\uPtrA.pas').Replace('LETTERTYPE', 'string'));
    Fx.Put('c3\uPtrB.pas', Fx.Text('c3\uPtrB.pas').Replace('LETTERTYPE', 'Integer'));
    Fx.Put('empty.json', '{ }');
    var Db3: string:= Fx.P('c3.sqlite');
    TDLEngine.Run(['index', Fx.P('c3'), '--db', Db3, '--quiet'], Fx.Work);
    FRec.Add('shape 3 scratch index built', TFile.Exists(Db3));
    var All3: TJSONArray:= Findings(TDLEngine.Run(['lint-all', '--db', Db3, '--config', Fx.P('empty.json'), '--json', '--quiet', '--rules-dir', TDLPaths.Repo('rules'), '--library-db', 'none'], Fx.Work).Both);
    try
      var Ptd: string:= DupMsg(All3, 'TPTableDiff');
      FRec.Add('TPTableDiff (^TTableDiff, which names the uncompared TRecDiff) is reported and NOT called identical', (Ptd <> '') and not Ptd.Contains('identical,') and Ptd.Contains('NOT compared'), Ptd);
      var Ppa: string:= DupMsg(All3, 'TPPlainArr');
      FRec.Add('CONTROL: TPPlainArr (^TPlainArr, builtin element type) still says identical', (Ppa <> '') and Ppa.Contains('identical,') and not Ppa.Contains('NOT compared'), Ppa);
      var Td: string:= DupMsg(All3, 'TTableDiff');
      FRec.Add('TTableDiff (names TRecDiff directly, another body per unit) says DECLARATIONS DIFFER since 1.69 EXT-FP', Td.Contains('DECLARATIONS DIFFER'), Td);
    finally
      All3.Free;
    end;
    // shape 4: hardcoded-connection-string
    PutFixture(Fx, 'fporm3_uConnLog.txt', 'uConnLog.pas');
    CheckExact(FRec, Fx, 'hardcoded-connection-string', Fx.P('uConnLog.pas'), 'hardcoded-connection-string');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2n1FpOrm3Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2n1FpOrm3Test.N5FpOrm3Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('N5FpOrm3Check', ['sql-injection-concat (fires exactly on the TP lines)', 'used-before-assignment (fires exactly on the TP lines)', 'shape 3 scratch index built',
    'TPTableDiff (^TTableDiff, which names the uncompared TRecDiff) is reported and NOT called identical', 'CONTROL: TPPlainArr (^TPlainArr, builtin element type) still says identical',
    'TTableDiff (names TRecDiff directly, another body per unit) says DECLARATIONS DIFFER since 1.69 EXT-FP', 'hardcoded-connection-string (fires exactly on the TP lines)']);
  TDUnitX.RegisterTestFixture(TDLT2n1FpOrm3Test);

end.
