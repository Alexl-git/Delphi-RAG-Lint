unit DLT.V290Assert.Nesting;

/// <summary>2.10: a unit nested too deep is refused with a message that names it, and the other files of the run are done.</summary>
/// <remarks>Category v290assert. Before: `index` over the same folder ended with a stack overflow and lost every file; `lint` of
/// 30000 nested anonymous methods opened the "Assertion failed!" window of the C runtime and waited for a click.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>A folder with two units nested too deep and a sound one behind them.</summary>
  [TestFixture]
  [Category('v290assert')]
  TDLV290AssertNestingTest = class
  private
    FFx: TC4Fx;
    procedure Nested(const pUnit, pOpen, pClose: string; pLevels: Integer);
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A form with 1000 objects inside each other is named and left out; one with 100 is indexed.</summary>
    [Test] procedure Index_DeepForm_IsNamed;
    /// <summary>Exit 0, one line per refused unit with its name, and the last unit is in the index.</summary>
    [Test] procedure Index_DeepUnitsAreNamed_TheOthersAreIndexed;
    /// <summary>`lint` of a refused unit ends by itself, not with success, and says which file and why.</summary>
    /// <param name="pUnit">The unit.</param>
    [Test]
    [TestCase('begin..end', 'ADeepBegin')]
    [TestCase('anonymous methods', 'BDeepAnon')]
    procedure Lint_DeepUnit_IsNamed(const pUnit: string);
    /// <summary>Control: 3000 nested begin..end are below the limit and are read.</summary>
    [Test] procedure Lint_BelowTheLimit_IsRead;
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T3s1.Common;

const
  RUN_MS       = 180000;
  DEEP_BEGIN   = 30000;
  DEEP_ANON    = 3000;
  BELOW_LIMIT  = 3000;
  TOO_DEEP     = 'nesting too deep';

procedure TDLV290AssertNestingTest.Nested(const pUnit, pOpen, pClose: string; pLevels: Integer);
begin
  var Body: TStringBuilder:= TStringBuilder.Create;
  try
    for var I: Integer:= 1 to pLevels do Body.Append(pOpen).Append(#10);
    for var I: Integer:= 1 to pLevels do Body.Append(pClose).Append(#10);
    FFx.Put('p\' + pUnit + '.pas', 'unit ' + pUnit + ';'#10#10'interface'#10#10'procedure Work;'#10#10'implementation'#10#10'procedure Work;'#10'begin'#10 +
      Body.ToString + 'end;'#10#10'end.'#10);
  finally
    Body.Free;
  end;
end;

procedure TDLV290AssertNestingTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v290assert');
  Nested('ADeepBegin', 'begin', 'end;', DEEP_BEGIN);
  Nested('BDeepAnon', 'G(procedure begin', 'end);', DEEP_ANON);
  Nested('Below', 'begin', 'end;', BELOW_LIMIT);
  Nested('ZLast', 'begin', 'end;', 1);
end;

procedure TDLV290AssertNestingTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV290AssertNestingTest.Index_DeepUnitsAreNamed_TheOthersAreIndexed;
begin
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', FFx.P('p'), '--db', FFx.P('p.sqlite'), '--library-db', 'none'], FFx.Work, RUN_MS);
  var Said: string:= Ran.StdOut + Ran.StdErr;
  Assert.AreEqual(0, Ran.ExitCode, Said);
  for var U: string in ['ADeepBegin.pas', 'BDeepAnon.pas'] do
  begin
    var Named: Boolean:= False;
    for var L: string in Said.Split([#10]) do Named:= Named or (L.Contains(U) and L.Contains(TOO_DEEP));
    Assert.IsTrue(Named, U + ' is named with the reason: ' + Said);
  end;
  var Asked: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['query', '--name', 'ZLast', '--exact', '--json', '--db', FFx.P('p.sqlite')], FFx.Work, RUN_MS);
  Assert.Contains(Asked.StdOut, 'ZLast.pas', 'the unit behind the refused ones is indexed');
end;

procedure TDLV290AssertNestingTest.Index_DeepForm_IsNamed;
const
  DEEP_FORM = 1000;
  REAL_FORM = 100;
begin
  for var Levels: Integer in [DEEP_FORM, REAL_FORM] do
    FFx.Put(Format('forms\Form%d.dfm', [Levels]), StringOfChar('*', Levels).Replace('*', 'object P: TPanel'#10) + StringOfChar('*', Levels).Replace('*', 'end'#10));
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', FFx.P('forms'), '--db', FFx.P('forms.sqlite'), '--library-db', 'none'], FFx.Work, RUN_MS);
  var Said: string:= Ran.StdOut + Ran.StdErr;
  Assert.AreEqual(0, Ran.ExitCode, Said);
  Assert.Contains(Said, TOO_DEEP);
  Assert.Contains(Said, Format('Form%d.dfm -> %0:d symbols', [REAL_FORM]));
  Assert.DoesNotContain(Said, Format('Form%d.dfm -> ', [DEEP_FORM]));
end;

procedure TDLV290AssertNestingTest.Lint_DeepUnit_IsNamed(const pUnit: string);
begin
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['lint', FFx.P('p\' + pUnit + '.pas')], FFx.Work, RUN_MS);
  var Said: string:= Ran.StdOut + Ran.StdErr;
  Assert.Contains(Said, TOO_DEEP);
  Assert.Contains(Said, pUnit + '.pas');
  Assert.IsTrue((Ran.ExitCode > 0) and (Ran.ExitCode < 256), 'an exit code of the program, not of a crash: ' + Ran.ExitCode.ToString);
end;

procedure TDLV290AssertNestingTest.Lint_BelowTheLimit_IsRead;
begin
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['lint', FFx.P('p\Below.pas')], FFx.Work, RUN_MS);
  Assert.DoesNotContain(Ran.StdOut + Ran.StdErr, TOO_DEEP);
  Assert.IsTrue((Ran.ExitCode >= 0) and (Ran.ExitCode < 256), Ran.StdErr);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290AssertNestingTest);

end.
