unit DLT.V260typeawarecap26.Cap;

/// <summary>2.6 TYPEAWARECAP26: the type-aware checks stop at 200 findings of ONE rule in a file, so 250 findings of a
/// noisy rule do not hide a later finding of another rule, and a rule a profile keeps reports what a full run reports.</summary>
/// <remarks>One scratch fixture: 250 string compares (string-equality-comparison, not in the misra profile), then one
/// float compare (float-equality-comparison, in the misra profile). Category v260typeawarecap26.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The per-rule cap: a noisy rule before a quiet one, the cap itself, and default against misra.</summary>
  [TestFixture]  // dl:ok middle-man@e3d9 -- REVIEWED 2026-12-23 TYPEAWARECAP26: DLTester house shape (TC4Rec recorder + TestCaseProvider), the fixture forwards to the recorder by design
  [Category('v260typeawarecap26')]
  TDLTV260typeawarecap26CapTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixture, indexes it and lints it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V260typeawarecap26Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.TwinKit;

const
  CRLF      = #13#10;
  C_NOISY   = 'string-equality-comparison';
  C_QUIET   = 'float-equality-comparison';
  C_COUNT   = 250; { string compares in the noisy unit: more than the cap }
  C_CAP     = 200;
  C_FEW     = 5;
  C_INDEXED = 'index exits 0';
  C_LATE    = 'the float compare after 250 string compares is reported';
  C_CAPPED  = 'the noisy rule still stops at 200 in one file';
  C_FEWCTL  = 'control: 5 string compares and one float compare are all reported';
  C_MISRA   = 'misra reports the same float compares as the full run';
  C_DROPPED = 'control: misra drops the string compares';

/// <summary>A unit pName with pCompares string compares followed by one float compare.</summary>
function Noisy(const pName: string; pCompares: Integer): string;
begin
  Result:= 'unit ' + pName + ';' + CRLF + 'interface' + CRLF + 'procedure Run(const A, B: string; X: Double; var N: Integer);' + CRLF
    + 'implementation' + CRLF + 'procedure Run(const A, B: string; X: Double; var N: Integer);' + CRLF + 'begin' + CRLF
    + DupeString('  if A = B then Inc(N);' + CRLF, pCompares) + '  if X = 1.5 then Inc(N);' + CRLF + 'end;' + CRLF + 'end.' + CRLF;
end;

/// <summary>How many findings of pRule the lint-all JSON holds for the unit pUnit.</summary>
function CountOf(const pJson, pUnit, pRule: string): Integer;
begin
  Result:= TRegEx.Matches(pJson, '"rule":\s*"' + pRule + '",\s*"severity":\s*"[^"]*",\s*"file_path":\s*"[^"]*' + pUnit + '\.pas"').Count;
end;

procedure TDLTV260typeawarecap26CapTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v260typeawarecap26');
  try
    Fx.Put('src\uMany.pas', Noisy('uMany', C_COUNT));
    Fx.Put('src\uFew.pas', Noisy('uFew', C_FEW));
    FRec.Add(C_INDEXED, TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db]).ExitCode = 0, 'the scratch index failed');
    var Full: string:= TTwinKit.Eng(Fx, ['lint-all', '--db', Fx.Db, '--no-reindex', '--library-db', 'none', '--json', '--enable', C_NOISY]).StdOut;
    var Misra: string:= TTwinKit.Eng(Fx, ['lint-all', '--db', Fx.Db, '--no-reindex', '--library-db', 'none', '--json', '--profile', 'misra']).StdOut;
    var Late: Integer:= CountOf(Full, 'uMany', C_QUIET);
    var Many: Integer:= CountOf(Full, 'uMany', C_NOISY);
    FRec.Add(C_LATE, Late = 1, 'count=' + Late.ToString);
    FRec.Add(C_CAPPED, Many = C_CAP, 'count=' + Many.ToString);
    FRec.Add(C_FEWCTL, (CountOf(Full, 'uFew', C_NOISY) = C_FEW) and (CountOf(Full, 'uFew', C_QUIET) = 1),
      'string=' + CountOf(Full, 'uFew', C_NOISY).ToString + ' float=' + CountOf(Full, 'uFew', C_QUIET).ToString);
    FRec.Add(C_MISRA, (CountOf(Misra, 'uMany', C_QUIET) = 1) and (CountOf(Misra, 'uFew', C_QUIET) = 1),
      'uMany=' + CountOf(Misra, 'uMany', C_QUIET).ToString + ' uFew=' + CountOf(Misra, 'uFew', C_QUIET).ToString);
    FRec.Add(C_DROPPED, CountOf(Misra, 'uFew', C_NOISY) = 0, 'count=' + CountOf(Misra, 'uFew', C_NOISY).ToString);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV260typeawarecap26CapTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV260typeawarecap26CapTest.V260typeawarecap26Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V260typeawarecap26Check', [C_INDEXED, C_LATE, C_CAPPED, C_FEWCTL, C_MISRA, C_DROPPED]);
  TDUnitX.RegisterTestFixture(TDLTV260typeawarecap26CapTest);

end.