unit DLT.T4cs5.SleepInVclScope;

/// <summary>Twin of run_sleep_in_vcl_scope.ps1: `sleep-in-vcl` fires where a VCL UI can exist and not in headless code. Positive controls: a unit with `uses Vcl.Forms` and a legacy form unit (uses Forms, `{$R *.dfm}`) each give exactly one finding; the defect case, a headless DUnitX unit with two Sleep calls and no VCL unit, gives none (the rule once matched ANY Sleep call and collected 11 findings that could not be true).</summary>
/// <remarks>3 runner checks -> 3 tests, 1:1. The findings are read from the text output of `lint &lt;file&gt;` (stdout only, as the runner's 2&gt;$null), by the `:line:col [severity] sleep-in-vcl:` shape. Spawned engine. Category t4cs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_sleep_in_vcl_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs5')]
  TDLT4cs5SleepInVclScopeTest = class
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
    procedure T1SleepInVclCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.T4cs5.Common;

const
  ID_VCL = 'namespaced `uses Vcl.Forms` fires';
  ID_DFM = 'a form unit with {$R *.dfm} fires';
  ID_HEADLESS = 'headless DUnitX unit fires 0 times';

/// <summary>The runner's SleepLines: the distinct line numbers of the sleep-in-vcl findings of a lint text output.</summary>
function SleepLines(const pStdOut: string): string;
begin
  var Seen: TList<Integer>:= TList<Integer>.Create;
  try
    for var L: string in pStdOut.Replace(#13#10, #10).Split([#10]) do
    begin
      var M: TMatch:= TRegEx.Match(L, ':(\d+):\d+\s+\[\w+\]\s+sleep-in-vcl:', [roIgnoreCase]);
      if M.Success and (Seen.IndexOf(StrToInt(M.Groups[1].Value)) < 0) then
        Seen.Add(StrToInt(M.Groups[1].Value));
    end;
    Seen.Sort;
    Result:= '';
    for var N: Integer in Seen do
      Result:= Result + (if Result = '' then '' else ', ') + IntToStr(N);
  finally
    Seen.Free;
  end;
end;

procedure TDLT4cs5SleepInVclScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs5sleepvcl');
  try
    // 1. in scope by a namespaced VCL uses clause
    Fx.Put('SleepVclForm.pas', '''
      unit SleepVclForm;

      interface

      uses
        Vcl.Forms, System.SysUtils;

      procedure Wait;

      implementation

      procedure Wait;
      begin
        Sleep(100);
      end;

      end.
      ''');
    // 2. in scope because the unit IS a form (legacy, non-namespaced uses clause)
    Fx.Put('SleepLegacyForm.pas', '''
      unit SleepLegacyForm;

      interface

      uses
        Forms, Classes;

      type
        TfrmLegacy = class(TForm)
        public
          procedure Wait;
        end;

      implementation

      {$R *.dfm}

      procedure TfrmLegacy.Wait;
      begin
        Sleep(250);
      end;

      end.
      ''');
    // 3. OUT of scope: headless test unit, no VCL anywhere (DataCopy's case)
    Fx.Put('SleepHeadlessTest.pas', string.Join(#13#10, [
      'unit SleepHeadlessTest;',
      '',
      'interface',
      '',
      'uses',
      '  DUnitX.TestFramework;',
      '',
      'type',
      '  [TestFixture]',
      '  TWatcherTests = class',
      '  public',
      '    [Test] procedure Watcher_settles;',
      '  end;',
      '',
      'implementation',
      '',
      'uses',
      '  System.SysUtils, System.Classes;',
      '',
      'procedure TWatcherTests.Watcher_settles;',
      'begin',
      '  Sleep(100);',
      '  Sleep(200);',
      'end;',
      '',
      'end.']));
    var Vcl: string:= SleepLines(S5Go(Fx, Fx.Work, ['lint', Fx.P('SleepVclForm.pas')]).StdOut);
    var Dfm: string:= SleepLines(S5Go(Fx, Fx.Work, ['lint', Fx.P('SleepLegacyForm.pas')]).StdOut);
    var Headless: string:= SleepLines(S5Go(Fx, Fx.Work, ['lint', Fx.P('SleepHeadlessTest.pas')]).StdOut);
    FRec.Add(ID_VCL, (Vcl <> '') and not Vcl.Contains(','), 'lines: ' + Vcl);
    FRec.Add(ID_DFM, (Dfm <> '') and not Dfm.Contains(','), 'lines: ' + Dfm);
    FRec.Add(ID_HEADLESS, Headless = '', 'lines: ' + Headless);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs5SleepInVclScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs5SleepInVclScopeTest.T1SleepInVclCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SleepInVclCheck', [ID_VCL, ID_DFM, ID_HEADLESS]);
  TDUnitX.RegisterTestFixture(TDLT4cs5SleepInVclScopeTest);

end.
