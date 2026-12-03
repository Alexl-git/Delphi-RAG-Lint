unit DLT.T2c2.ContextCallersDedupAndVersion;

/// <summary>`context` Callers section: a single call site is listed ONCE (the call ref and its member-access
/// twin at one position collapse), two distinct sites give two callers, --max-callers still caps after the
/// dedupe, and the header names the running engine version (not the stale v0.18).</summary>
/// <remarks>Twin of tests\autotest\run_context_callers_dedup_and_version.ps1 (11 checks -> 11 tests, same
/// expectations). Category t2c2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_context_callers_dedup_and_version.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c2')]
  TDLT2c2ContextCallersDedupAndVersionTest = class
  strict private
    FDbA: string;
    FDbB: string;
    FRefsAtSite: Integer;
    FA: string;
    FB: string;
    FCap: string;
    FVerNum: string;
    FVersionText: string;
    function CallerCount(const pText: string): Integer;
    function CallerLines(const pText: string): TArray<string>;
  public
    /// <summary>Builds the two fixtures and every bundle once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>V fixture index A was built.</summary>
    [Test] procedure IndexABuilt;
    /// <summary>V fixture index B was built.</summary>
    [Test] procedure IndexBBuilt;
    /// <summary>V the fixture holds more than one ref at the single call site (else T1 is vacuous).</summary>
    [Test] procedure FixtureHasTwoRefsAtOneSite;
    /// <summary>T1 a single call site is listed once: Callers (1).</summary>
    [Test] procedure SingleSiteListedOnce;
    /// <summary>T1b exactly one caller line is printed.</summary>
    [Test] procedure SingleSiteOneLine;
    /// <summary>P1 POSITIVE CONTROL two distinct sites give Callers (2).</summary>
    [Test] procedure TwoSitesTwoCallers;
    /// <summary>P1b the two lines name two different positions.</summary>
    [Test] procedure TwoSitesTwoPositions;
    /// <summary>P2 --max-callers 1 prints exactly one caller line.</summary>
    [Test] procedure MaxCallersStillCaps;
    /// <summary>V --version printed a version number.</summary>
    [Test] procedure VersionPrinted;
    /// <summary>T2 the bundle header names the running engine.</summary>
    [Test] procedure HeaderNamesRunningEngine;
    /// <summary>T2b the header no longer claims v0.18.</summary>
    [Test] procedure HeaderNotStale;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.FX,
  DLT.T2c2.Common;

const
  UW_TEXT = '''
    unit uW;

    interface

    type
      TW = class
      public
        class procedure Save(const AName: string);
      end;

    implementation

    class procedure TW.Save(const AName: string);
    begin
    end;

    end.
    ''';
  USE_ONE = '''
    unit uUse;

    interface

    procedure Run;

    implementation

    uses uW;

    procedure Run;
    begin
      TW.Save('a');
    end;

    end.
    ''';
  USE_TWO = '''
    unit uUse;

    interface

    procedure Run;

    implementation

    uses uW;

    procedure Run;
    begin
      TW.Save('a');
      TW.Save('b');
    end;

    end.
    ''';
  TASK = 'modify uW.TW.Save';
  EXPECTED_TWO: Integer = 2;

function TDLT2c2ContextCallersDedupAndVersionTest.CallerCount(const pText: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pText, '## Callers \((\d+)\)', [roIgnoreCase]);
  Result:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
end;

function TDLT2c2ContextCallersDedupAndVersionTest.CallerLines(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pText.Split([#10]) do
    if TC2.Has(L, '^- .*uUse\.pas:\d+:\d+') then
      Result:= Result + [L];
end;

procedure TDLT2c2ContextCallersDedupAndVersionTest.SetupFixture;
begin
  var SrcA, SrcB: string;
  var DirA: string:= TC2.NewDir('CallersDedupA', SrcA);
  var DirB: string:= TC2.NewDir('CallersDedupB', SrcB);
  TC2.Put(SrcA, 'uW.pas', UW_TEXT);
  TC2.Put(SrcA, 'uUse.pas', USE_ONE);
  TC2.Put(SrcB, 'uW.pas', UW_TEXT);
  TC2.Put(SrcB, 'uUse.pas', USE_TWO);
  FDbA:= TPath.Combine(DirA, 'one.sqlite');
  FDbB:= TPath.Combine(DirB, 'two.sqlite');
  TC2.Index(SrcA, FDbA, DirA);
  TC2.Index(SrcB, FDbB, DirB);
  if TFile.Exists(FDbA) then
    FRefsAtSite:= StrToInt(TFX.Sql(FDbA, DirA, 'SELECT COUNT(*) AS n FROM refs r JOIN files f ON f.id = r.file_id ' +
      'WHERE r.name_text = ''Save'' AND f.path LIKE ''%uUse.pas''').Cell(0, 'n'));
  FA:= TC2.Ctx(FDbA, TASK, [], DirA).StdOut;
  FB:= TC2.Ctx(FDbB, TASK, [], DirB).StdOut;
  FCap:= TC2.Ctx(FDbB, TASK, ['--max-callers', '1'], DirB).StdOut;
  FVersionText:= TC2.Lf(TDLEngine.Run(['--version'], DirA).Both).Replace(#10, ' ');
  var M: TMatch:= TRegEx.Match(FVersionText, '(\d+\.\d+\.\d+[-\w]*)');
  FVerNum:= (if M.Success then M.Groups[1].Value else '');
end;

procedure TDLT2c2ContextCallersDedupAndVersionTest.IndexABuilt;
begin
  Assert.IsTrue(TFile.Exists(FDbA), FDbA);
end;

procedure TDLT2c2ContextCallersDedupAndVersionTest.IndexBBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDbB), FDbB);
end;

procedure TDLT2c2ContextCallersDedupAndVersionTest.FixtureHasTwoRefsAtOneSite;
begin
  Assert.IsTrue(FRefsAtSite >= EXPECTED_TWO, 'refs at the single call site: ' + FRefsAtSite.ToString + ' (T1 would be vacuous)');
end;

procedure TDLT2c2ContextCallersDedupAndVersionTest.SingleSiteListedOnce;
begin
  Assert.AreEqual(1, CallerCount(FA), 'Callers count');
end;

procedure TDLT2c2ContextCallersDedupAndVersionTest.SingleSiteOneLine;
begin
  Assert.AreEqual(1, Integer(Length(CallerLines(FA))), 'caller lines');
end;

procedure TDLT2c2ContextCallersDedupAndVersionTest.TwoSitesTwoCallers;
begin
  Assert.AreEqual(EXPECTED_TWO, CallerCount(FB), 'Callers count');
end;

procedure TDLT2c2ContextCallersDedupAndVersionTest.TwoSitesTwoPositions;
begin
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var L: string in CallerLines(FB) do
      Seen.AddOrSetValue(L.Substring(2).Trim, True);
    Assert.AreEqual(EXPECTED_TWO, Integer(Seen.Count), 'distinct caller lines');
  finally
    Seen.Free;
  end;
end;

procedure TDLT2c2ContextCallersDedupAndVersionTest.MaxCallersStillCaps;
begin
  Assert.AreEqual(1, Integer(Length(CallerLines(FCap))), 'caller lines under --max-callers 1');
end;

procedure TDLT2c2ContextCallersDedupAndVersionTest.VersionPrinted;
begin
  Assert.AreNotEqual('', FVerNum, FVersionText);
end;

procedure TDLT2c2ContextCallersDedupAndVersionTest.HeaderNamesRunningEngine;
begin
  Assert.IsTrue(TC2.Has(FA, 'Generated by drag-lint v' + TRegEx.Escape(FVerNum) + ' at '), 'version ' + FVerNum);
end;

procedure TDLT2c2ContextCallersDedupAndVersionTest.HeaderNotStale;
begin
  Assert.IsFalse(TC2.Has(FA, 'drag-lint v0\.18 '), 'the header still claims v0.18');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c2ContextCallersDedupAndVersionTest);

end.
