unit DLT.T4gs1.RaiseHandleTypes;

/// <summary>Twin of run_raise_handle_types.ps1: raise / handle rows carry the exception TYPE (receiver_text of reraise / raise-expr = the type of the nearest enclosing `on .. do`, symbol_id of raise / handle bound to the type), the rows equal TypeFacts.expected.tsv exactly, and the bound set survives `index --resolve-only`.</summary>
/// <remarks>Same 8 checks as the runner (one test per Check line; the runner's A-check id carries the row counts, here the counts are in the detail). PARTIAL: arm D of the runner needs -BaselineExe (an OLDER engine); the twin has no baseline engine, so arm D (other kinds identical, usages name-only, rename dry run) stays with the PowerShell runner. The fixture is tests\fixtures\raise-handle-types (copied; the runner copies *.pas and *.dpr). The engine is SPAWNED (DLT.T3s1.Common). Category t4gs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_raise_handle_types.ps1 twin.</summary>
  [TestFixture]
  [Category('t4gs1')]
  TDLT4gs1RaiseHandleTypesTest = class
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
    procedure T1RaiseHandleTypesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  CFactsSql = 'SELECT r.kind, r.name_text, r.start_line, r.start_col, COALESCE(r.receiver_text,'''') AS rt, ' +
    'COALESCE(s.qualified_name,'''') AS enclosing, COALESCE(b.qualified_name,'''') AS bound FROM refs r ' +
    'LEFT JOIN symbols s ON s.id = r.enclosing_symbol_id LEFT JOIN symbols b ON b.id = r.symbol_id ' +
    'WHERE r.kind IN (''raise'',''raise-expr'',''reraise'',''handle'',''handle-all'')';

/// <summary>The runner's Get-Facts: one `kind|name|line|col|rt|enclosing|bound` line per row.</summary>
function FactsOf(pFx: TC4Fx): TArray<string>;
begin
  Result:= nil;
  var Q: TTwinRows:= TT3.Sql(pFx, pFx.Db, CFactsSql);
  for var Row: TArray<string> in Q.Rows do
    Result:= Result + [string.Join('|', Row)];
end;

/// <summary>The runner's Compare-Exact: the two sets equal, case-sensitively, order ignored.</summary>
function SameSet(const pExp, pAct: TArray<string>): Boolean;
begin
  Result:= Length(pExp) = Length(pAct);
  if not Result then
    Exit;
  var E: TArray<string>:= Copy(pExp);
  var A: TArray<string>:= Copy(pAct);
  TArray.Sort<string>(E);
  TArray.Sort<string>(A);
  for var I: Integer:= 0 to Length(E) - 1 do
    if E[I] <> A[I] then
      Exit(False);
end;

/// <summary>The expected lines of TypeFacts.expected.tsv (tabs to bars; an unbound row gets its empty last field).</summary>
function ExpectedFacts: TArray<string>;
begin
  Result:= nil;
  var Lines: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo('tests\fixtures\raise-handle-types\TypeFacts.expected.tsv'), TEncoding.ASCII);
  for var I: Integer:= 1 to Length(Lines) - 1 do
    if Lines[I] <> '' then
    begin
      var L: string:= Lines[I].TrimRight.Replace(#9, '|');
      if Length(L.Split(['|'])) = 6 then  // dl:ok magic-literal@59fe -- REVIEWED 2026-12-06 DTEST4G: expected count, fixture line number or field index copied from the runner check
        L:= L + '|';  // dl:ok concat-in-loop@9332 -- REVIEWED 2026-12-06 DTEST4G: small fixed result list (runner Get-Facts result)
      Result:= Result + [L];
    end;
end;

function Field(const pLine: string; pIdx: Integer): string;
begin
  var P: TArray<string>:= pLine.Split(['|']);
  Result:= (if pIdx < Length(P) then P[pIdx] else '');
end;

procedure TDLT4gs1RaiseHandleTypesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4gs1raise');
  try
    Fx.CopyFixture('tests\fixtures\raise-handle-types', 'fixture');
    var Src: string:= Fx.P('fixture');
    FRec.Add('index exits 0', TT3.Go(Fx, ['index', Src, '--db', Fx.Db]).ExitCode = 0);
    var Actual: TArray<string>:= FactsOf(Fx);
    var Expected: TArray<string>:= ExpectedFacts;
    FRec.Add('A. rows equal TypeFacts.expected.tsv', SameSet(Expected, Actual),
      Format('%d expected, %d actual', [Length(Expected), Length(Actual)]));
    FRec.Add('B. control: the compare FAILS against the expected set minus one line', not SameSet(Copy(Expected, 1), Actual));
    var Stamped: Integer:= 0;
    var Bound: Integer:= 0;
    var Dup: TList<string>:= TList<string>.Create;
    try
      for var L: string in Actual do
      begin
        if (Field(L, 4) <> '') and (SameText(Field(L, 0), 'reraise') or SameText(Field(L, 0), 'raise-expr')) then  // dl:ok magic-literal@f284 -- REVIEWED 2026-12-06 DTEST4G: expected count, fixture line number or field index copied from the runner check
          Inc(Stamped);
        if Field(L, 6) <> '' then  // dl:ok magic-literal@3a42 -- REVIEWED 2026-12-06 DTEST4G: expected count, fixture line number or field index copied from the runner check
          Inc(Bound);
        if SameText(Field(L, 1), 'EDup') and (Dup.IndexOf(Field(L, 6)) < 0) then  // dl:ok magic-literal@d63c -- REVIEWED 2026-12-06 DTEST4G: expected count, fixture line number or field index copied from the runner check
          Dup.Add(Field(L, 6));  // dl:ok magic-literal@0b8c -- REVIEWED 2026-12-06 DTEST4G: expected count, fixture line number or field index copied from the runner check
      end;
      Dup.Sort;
      FRec.Add('B. stamped reraise / raise-expr rows = 3', Stamped = 3, 'rows=' + IntToStr(Stamped));  // dl:ok magic-literal@c877 -- REVIEWED 2026-12-06 DTEST4G: expected count, fixture line number or field index copied from the runner check
      FRec.Add('B. bound rows = 5', Bound = 5, 'rows=' + IntToStr(Bound));  // dl:ok magic-literal@8eba -- REVIEWED 2026-12-06 DTEST4G: expected count, fixture line number or field index copied from the runner check
      FRec.Add('B. two EDup bind to two symbols (ExcA.EDup, ExcB.EDup)', string.Join(',', Dup.ToArray) = 'ExcA.EDup,ExcB.EDup', string.Join(',', Dup.ToArray));
    finally
      Dup.Free;
    end;
    FRec.Add('C. index --resolve-only exits 0', TT3.Go(Fx, ['index', Src, '--db', Fx.Db, '--resolve-only']).ExitCode = 0);
    FRec.Add('C. the facts are identical after a resolve-only pass', SameSet(Expected, FactsOf(Fx)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4gs1RaiseHandleTypesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4gs1RaiseHandleTypesTest.T1RaiseHandleTypesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RaiseHandleTypesCheck', ['index exits 0',
    'A. rows equal TypeFacts.expected.tsv',
    'B. control: the compare FAILS against the expected set minus one line',
    'B. stamped reraise / raise-expr rows = 3',
    'B. bound rows = 5',
    'B. two EDup bind to two symbols (ExcA.EDup, ExcB.EDup)',
    'C. index --resolve-only exits 0',
    'C. the facts are identical after a resolve-only pass']);
  TDUnitX.RegisterTestFixture(TDLT4gs1RaiseHandleTypesTest);

end.
