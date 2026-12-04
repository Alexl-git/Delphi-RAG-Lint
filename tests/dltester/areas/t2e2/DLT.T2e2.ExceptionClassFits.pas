unit DLT.T2e2.ExceptionClassFits;

/// <summary>With an exceptions.unit config, raise-bare-exception names the existing class whose message matches (also after normalisation), says so when none fits, still reports the multi-line raise, and prints the plain rule text when the config has no exceptions key.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (5 Checks -> 5 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_exception_class_fits.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e2')]
  TDLT2fExceptionClassFitsTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Sanity: the section DB exists.</summary>
    [Test] procedure SectionDbExists;
    /// <summary>The near-duplicate message reports EInvoiceNotFound.</summary>
    [Test] procedure NearDuplicateNamesClass;
    /// <summary>A message matching nothing says so and names no class.</summary>
    [Test] procedure NoMatchSaysSo;
    /// <summary>Positive control: the multi-line raise is still reported (at least 3 findings).</summary>
    [Test] procedure MultiLineRaiseStillReported;
    /// <summary>With no exceptions key the message is the plain rule text.</summary>
    [Test] procedure NoExceptionsKeyIsPlainText;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

function BareRaiseLines(const pOut: string): TArray<string>;
begin
  Result:= [];
  for var L: string in pOut.Split([#10]) do
    if L.Contains('raise-bare-exception') then
      Result:= Result + [L];
end;

procedure TDLT2fExceptionClassFitsTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('excfits');
  TT2e.Put(TPath.Combine(FWork, 'exc\uExceptions.pas'), '''
    unit uExceptions;
    interface
    uses
      SysUtils;
    type
      EInvoiceNotFound = class(Exception)
      end;
      EPrinterOffline = class(Exception)
      end;
    implementation
    end.
    ''');
  TT2e.Put(TPath.Combine(FWork, 'app\uOrders.pas'), '''
    unit uOrders;
    interface
    procedure LoadInvoice(const AId: Integer);
    procedure CheckQuota(const S: string);
    procedure Split(const AId: Integer);
    implementation
    uses
      SysUtils, uExceptions;
    procedure LoadInvoice(const AId: Integer);
    begin
      if AId = 0 then
        raise EInvoiceNotFound.Create('Invoice not found');
      if AId < 0 then
        raise Exception.Create('Invoice was not found');
    end;
    procedure CheckQuota(const S: string);
    begin
      raise Exception.Create('Disk quota exceeded on ~~' + S + '~~');
    end;
    procedure Split(const AId: Integer);
    begin
      raise Exception.Create(
        'Invoice was not found');
    end;
    end.
    '''.Replace('~', #39));
  var Cfg: string:= TPath.Combine(FWork, 'manifest.drag-lint.json');
  TT2e.Put(Cfg, '''
    {
      "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },
      "indexes": {
        "outDir": "out",
        "sections": [
          { "name": "SecApp", "db": "app.sqlite", "include": ["exc", "app"] }
        ]
      }
    }
    ''');
  var Db: string:= TPath.Combine(FWork, 'out\app.sqlite');
  var LintCfg: string:= TPath.Combine(FWork, 'drag-lint-lint.json');
  TT2e.Put(LintCfg, '{ "exceptions": { "unit": "uExceptions" } }');
  TT2e.Eng(['index', '--all', '--config', Cfg, '--only', 'SecApp', '--jobs', '1'], FWork);
  FO.Rec('SectionDbExists', TFile.Exists(Db), 'no ' + Db);
  var WithCfg: string:= TT2e.Eng(['lint-all', '--db', Db, '--config', LintCfg, '--quiet'], FWork).Both;
  var Lines: TArray<string>:= BareRaiseLines(WithCfg);
  var All: string:= string.Join(#10, Lines);
  FO.Rec('NearDuplicateNamesClass', All.Contains('EInvoiceNotFound'), 'Invoice was not found must normalise onto Invoice not found: ' + All);
  FO.Rec('NoMatchSaysSo', TRegEx.IsMatch(All, '(?i)no existing exception class'), 'must not silently pick the nearest class: ' + All);
  FO.Rec('MultiLineRaiseStillReported', Length(Lines) >= 3, 'got ' + IntToStr(Length(Lines)) + ' findings');  // dl:ok magic-literal@568e -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  var NoExcCfg: string:= TPath.Combine(FWork, 'no-exceptions-lint.json');
  TT2e.Put(NoExcCfg, '{ "_comment": "deliberately carries no exceptions key" }');
  var NoCfg: TArray<string>:= BareRaiseLines(TT2e.Eng(['lint-all', '--db', Db, '--config', NoExcCfg, '--quiet'], FWork).Both);
  var NoCfgLine: string:= '';
  if Length(NoCfg) > 0 then
    NoCfgLine:= NoCfg[0];
  FO.Rec('NoExceptionsKeyIsPlainText', NoCfgLine.Contains('raise a specific subclass') and not NoCfgLine.Contains('EInvoiceNotFound') and
    not TRegEx.IsMatch(NoCfgLine, '(?i)no existing exception class'), 'first line: ' + NoCfgLine);
end;

procedure TDLT2fExceptionClassFitsTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2fExceptionClassFitsTest.SectionDbExists;
begin
  FO.Expect('SectionDbExists');
end;

procedure TDLT2fExceptionClassFitsTest.NearDuplicateNamesClass;
begin
  FO.Expect('NearDuplicateNamesClass');
end;

procedure TDLT2fExceptionClassFitsTest.NoMatchSaysSo;
begin
  FO.Expect('NoMatchSaysSo');
end;

procedure TDLT2fExceptionClassFitsTest.MultiLineRaiseStillReported;
begin
  FO.Expect('MultiLineRaiseStillReported');
end;

procedure TDLT2fExceptionClassFitsTest.NoExceptionsKeyIsPlainText;
begin
  FO.Expect('NoExceptionsKeyIsPlainText');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2fExceptionClassFitsTest);

end.
