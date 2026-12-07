unit DLT.T4ds7.Tails167ClassrefLibraryCase;

/// <summary>Twin of run_v167_TAILS167_classref_library_case.ps1: a LIBRARY class-of parameter type is recognised in any spelling: a library row spelled exactly like the parameter's lower-case type text but of another kind (here a parameter named tlibbaseclass), or --case-sensitive, must not hide the correctly spelled TLibBaseClass (one cache entry for every spelling); classref_args keeps both library rows and the project row.</summary>
/// <remarks>All 10 checks (1:1; the runner's PASS= summary and final PASS lines are not checks). Fixtures LibUnit.pas.txt / ProjUnit.pas.txt of this area; scratch library and project indexes. Spawned engine. Category t4ds7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_TAILS167_classref_library_case.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds7')]
  TDLT4ds7Tails167ClassrefLibraryCaseTest = class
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
    procedure T1Tails167ClassrefLibraryCaseCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.Process,
  DLT.T3s1.Common,
  System.RegularExpressions,
  DLT.T4ds7.Common;

type
  /// <summary>One project run: the classref-args count of its index summary, the plain rows of classref_args and the index output.</summary>
  TRefRun = record
    Count: Integer;
    Rows: string;
    Out: string;
  end;

function HasRow(const pR: TRefRun; const pSig: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pR.Rows, '(?m)^' + TRegEx.Escape(pSig) + '\s*$', []);
end;

function ProjectRun(pFx: TC4Fx; const pTag, pLib: string; const pExtra: array of string): TRefRun;
begin
  var Db: string:= pFx.P('p-' + pTag + '.sqlite');
  var A: TArray<string>:= ['index', pFx.P('proj'), '--db', Db, '--library-db', pFx.P(pLib + '.sqlite')];
  for var S: string in pExtra do
    A:= A + [S];
  Result.Out:= TT3.Go(pFx, A).Both.Replace(#13#10, #10);
  Result.Count:= -1;
  var M: TMatch:= TRegEx.Match(Result.Out, 'classref-args=(\d+)');
  if M.Success then
    Result.Count:= StrToInt(M.Groups[1].Value);
  Result.Rows:= TT3.Go(pFx, ['sql', '--query', 'SELECT p.signature FROM classref_args ca JOIN symbols p ON p.id = ca.param_symbol_id ORDER BY p.signature', '--db', Db]).Both.Replace(#13#10, #10);
end;

procedure TDLT4ds7Tails167ClassrefLibraryCaseTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds7classref');
  try
    var LibUnit: string:= TT47.Fix('LibUnit.pas.txt');
    Fx.Put('lib\LibUnit.pas', LibUnit.Replace('{COLLIDE-DECL}', '').Replace('{COLLIDE-IMPL}', ''));
    // The colliding library: a routine parameter spelled exactly like the lower-case type text.
    Fx.Put('libcoll\LibUnit.pas', LibUnit.Replace('{COLLIDE-DECL}', #10'procedure Probe(tlibbaseclass: Integer);'#10).Replace('{COLLIDE-IMPL}', #10'procedure Probe(tlibbaseclass: Integer);'#10'begin'#10'end;'#10));
    Fx.Put('proj\ProjUnit.pas', TT47.Fix('ProjUnit.pas.txt'));
    for var L: string in ['lib', 'libcoll'] do
    begin
      var R: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P(L), '--db', Fx.P(L + '.sqlite')]);
      FRec.Add('index library fixture ' + L + ' exits 0', R.ExitCode = 0, R.Both);
    end;
    // RED on the pre-fix engine: the lower-case spelling met first must not hide the library class-ref
    var R1: TRefRun:= ProjectRun(Fx, 'coll', 'libcoll', []);
    FRec.Add('r1 colliding library row: classref-args=3', R1.Count = 3, Format('count=%d'#10'%s', [R1.Count, R1.Rows]));  // dl:ok magic-literal@a289 -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
    FRec.Add('r1 colliding library row: rows for tlibbaseclass AND TLibBaseClass', HasRow(R1, 'tlibbaseclass') and HasRow(R1, 'TLibBaseClass'), R1.Rows);
    FRec.Add('c1 colliding library row: the project class-ref row stays', HasRow(R1, 'TLocalBaseClass'), R1.Rows);
    var R2: TRefRun:= ProjectRun(Fx, 'cs', 'lib', ['--case-sensitive']);
    FRec.Add('r2 --case-sensitive: classref-args=3', R2.Count = 3, Format('count=%d'#10'%s', [R2.Count, R2.Rows]));  // dl:ok magic-literal@bae3 -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
    FRec.Add('r2 --case-sensitive: rows for tlibbaseclass AND TLibBaseClass', HasRow(R2, 'tlibbaseclass') and HasRow(R2, 'TLibBaseClass'), R2.Rows);
    FRec.Add('c2 --case-sensitive: the project class-ref row stays', HasRow(R2, 'TLocalBaseClass'), R2.Rows);
    // controls: default flags, plain library
    var R3: TRefRun:= ProjectRun(Fx, 'plain', 'lib', []);
    FRec.Add('c3 plain library: classref-args=3', R3.Count = 3, Format('count=%d'#10'%s', [R3.Count, R3.Out]));  // dl:ok magic-literal@d663 -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
    FRec.Add('c4 plain library: rows for tlibbaseclass, TLibBaseClass, TLocalBaseClass', HasRow(R3, 'tlibbaseclass') and HasRow(R3, 'TLibBaseClass') and HasRow(R3, 'TLocalBaseClass'), R3.Rows);
  finally
    Fx.Free;
  end;
end;


procedure TDLT4ds7Tails167ClassrefLibraryCaseTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds7Tails167ClassrefLibraryCaseTest.T1Tails167ClassrefLibraryCaseCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Tails167ClassrefLibraryCaseCheck', [
    'r1 colliding library row: classref-args=3',
    'r1 colliding library row: rows for tlibbaseclass AND TLibBaseClass',
    'c1 colliding library row: the project class-ref row stays',
    'r2 --case-sensitive: classref-args=3',
    'r2 --case-sensitive: rows for tlibbaseclass AND TLibBaseClass',
    'c2 --case-sensitive: the project class-ref row stays',
    'c3 plain library: classref-args=3',
    'c4 plain library: rows for tlibbaseclass, TLibBaseClass, TLocalBaseClass',
    'index library fixture lib exits 0',
    'index library fixture libcoll exits 0']);
  TDUnitX.RegisterTestFixture(TDLT4ds7Tails167ClassrefLibraryCaseTest);

end.