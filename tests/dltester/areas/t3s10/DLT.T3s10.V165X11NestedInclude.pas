unit DLT.T3s10.V165X11NestedInclude;

/// <summary>Twin of run_v165_X11_nested_include.ps1 (1.65 EXT165-PARSE row X11, REV-163c "not established: nested includes"): an include that only forwards to a NESTED include (`{$I Outer.inc}` with Outer.inc = `{$I Inner.inc}`) must act like the depth-0 include of Inner.inc in the three filled positions -- a routine BODY, an EXPRESSION and a USES-list entry. Fixtures: `inline` (include text pasted in, the reference), `one` (the same hosts including Inner*.inc directly at depth 0, the positive control) and `inc` (nested): symbols and uses must equal the reference, no host may report a parse error.</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1 (ids = the runner's Check names). Each fixture folder is copied to a scratch folder and indexed by a SPAWNED engine (DLT.T3s1.Common TT3); symbols and uses are read with `sql --json` (rows are positional, mapped on the column names); the host parse errors are the DIAG lines of the index log. Category t3s10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_X11_nested_include.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s10')]
  TDLT3s10V165X11NestedIncludeTest = class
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
    procedure T1X11Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.TwinKit;

const
  FIXTURE_REL = 'tests\fixtures\v165\x11-nested-include\';
  HOSTS: array[0..2] of string = ('uNestBody.pas', 'uNestExpr.pas', 'uNestUses.pas');
  QUERY_SYMS = 'SELECT s.qualified_name AS qn, s.kind AS k, s.start_line AS ln FROM symbols s JOIN files f ON f.id = s.file_id WHERE f.path LIKE ''%.pas'' ORDER BY s.qualified_name, s.kind, s.start_line';
  QUERY_USES = 'SELECT u.unit_name AS n FROM unit_uses u JOIN files f ON f.id = u.file_id WHERE f.path LIKE ''%uNestUses.pas'' ORDER BY 1';
  ID_REF = 'reference: inline hosts parse-errors=0';
  ID_ONE_SYMS = 'positive control: depth-0 include symbols equal the inline twin';
  ID_ONE_USES = 'positive control: depth-0 uses-list include yields Types';
  ID_NESTED_SYMS = 'X11 nested-include host symbols equal the inline twin';
  ID_W = 'X11 uNestExpr.W survives the nested expression include';
  ID_NESTED_USES = 'X11 nested uses-list include yields Types';

type
  /// <summary>One indexed fixture: its DB, the index log and the "Done. Files:" summary line.</summary>
  TIdx = record
    Db: string;
    Log: string;
    Summary: string;
  end;

function IdHost(const pHost: string): string;
begin
  Result:= 'X11 ' + pHost + ' no parse error through a nested include';
end;

/// <summary>The runner's V163-Index: copies one fixture folder into the scratch folder and indexes it.</summary>
function IndexFixture(pFx: TC4Fx; const pName: string): TIdx;
begin
  pFx.CopyFixture(FIXTURE_REL + pName, pName);
  Result.Db:= pFx.P(pName + '.sqlite');
  Result.Log:= TT3.Go(pFx, ['index', pFx.P(pName), '--db', Result.Db]).Both;
  Result.Summary:= '';
  for var L: string in Result.Log.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, '^Done\. Files:', [roIgnoreCase]) then
      Result.Summary:= L;
end;

/// <summary>The runner's Syms: 'qn/k/ln' per symbol row of the .pas files, joined with commas.</summary>
function Syms(pFx: TC4Fx; const pDb: string): string;
begin
  var Rows: TTwinRows:= TT3.Sql(pFx, pDb, QUERY_SYMS);
  Result:= '';
  for var I: Integer:= 0 to Rows.Count - 1 do
    Result:= Result + (if I = 0 then '' else ',') + Rows.Cell(I, 'qn') + '/' + Rows.Cell(I, 'k') + '/' + Rows.Cell(I, 'ln');
end;

/// <summary>The runner's Uses: the unit names used by uNestUses.pas, joined with commas.</summary>
function UsesOf(pFx: TC4Fx; const pDb: string): string;
begin
  var Rows: TTwinRows:= TT3.Sql(pFx, pDb, QUERY_USES);
  Result:= '';
  for var I: Integer:= 0 to Rows.Count - 1 do
    Result:= Result + (if I = 0 then '' else ',') + Rows.Cell(I, 'n');
end;

/// <summary>The runner's HostErr: the DIAG lines of the index log that name the host file and a parse error.</summary>
function HostErr(const pLog, pHost: string): string;
begin
  Result:= '';
  for var L: string in pLog.Replace(#13#10, #10).Split([#10]) do
    if C4Rx(L, 'DIAG:') and C4Rx(L, TRegEx.Escape(pHost)) and C4Rx(L, 'parse error') then
    begin
      Result:= L.Trim;
      Exit;
    end;
end;

procedure TDLT3s10V165X11NestedIncludeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s10x11');
  try
    var Inl: TIdx:= IndexFixture(Fx, 'inline');
    var One: TIdx:= IndexFixture(Fx, 'one');
    var Nested: TIdx:= IndexFixture(Fx, 'inc');
    var SInl: string:= Syms(Fx, Inl.Db);
    var UInl: string:= UsesOf(Fx, Inl.Db);
    FRec.Add(ID_REF, C4Rx(Inl.Summary, 'parse-errors=0'), Inl.Summary);
    var SOne: string:= Syms(Fx, One.Db);
    FRec.Add(ID_ONE_SYMS, SOne = SInl, 'one=[' + SOne + '] inline=[' + SInl + ']');
    var UOne: string:= UsesOf(Fx, One.Db);
    FRec.Add(ID_ONE_USES, UOne = UInl, 'one=[' + UOne + '] inline=[' + UInl + ']');
    for var H: string in HOSTS do
    begin
      var E: string:= HostErr(Nested.Log, H);
      FRec.Add(IdHost(H), E = '', E);
    end;
    var SInc: string:= Syms(Fx, Nested.Db);
    FRec.Add(ID_NESTED_SYMS, SInc = SInl, 'inc=[' + SInc + '] inline=[' + SInl + ']');
    FRec.Add(ID_W, C4Rx(SInc, 'uNestExpr\.W/const/7'));
    var UInc: string:= UsesOf(Fx, Nested.Db);
    FRec.Add(ID_NESTED_USES, UInc = UInl, 'inc=[' + UInc + '] inline=[' + UInl + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s10V165X11NestedIncludeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s10V165X11NestedIncludeTest.T1X11Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1X11Check', [ID_REF, ID_ONE_SYMS, ID_ONE_USES, IdHost(HOSTS[0]), IdHost(HOSTS[1]), IdHost(HOSTS[2]), ID_NESTED_SYMS, ID_W, ID_NESTED_USES]);
  TDUnitX.RegisterTestFixture(TDLT3s10V165X11NestedIncludeTest);

end.