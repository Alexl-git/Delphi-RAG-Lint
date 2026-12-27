unit DLT.V290Assert.Growth;

/// <summary>2.10: work that grew with the square or the cube of the size of one unit ends in time.</summary>
/// <remarks>Category v290assert. Before, on an idle machine: the chain of literals took more than ten minutes to index, the unit
/// with many variables several minutes to lint.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One long chain of literals, one unit with many variables.</summary>
  [TestFixture]
  [Category('v290assert')]
  TDLV290AssertGrowthTest = class
  private
    FFx: TC4Fx;
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>1900 literals in one expression: indexed in time, and every literal keeps its kind.</summary>
    [Test] procedure Index_LongLiteralChain_Ends;
    /// <summary>The kind of a literal is that of the nearest section: resourcestring, const, or by its text.</summary>
    [Test] procedure Index_LiteralKinds_AreThoseOfTheSection;
    /// <summary>4000 variables that 4000 routines write: one finding each, in time.</summary>
    [Test] procedure Lint_ManyGlobalVariables_Ends;
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T3s1.Common;

const
  RUN_MS    = 180000;
  LITERALS  = 1900;
  VARIABLES = 4000;
  LF        = #10;

function Repeated(const pText: string; pCount: Integer): string;
begin
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    for var I: Integer:= 1 to pCount do Text.Append(pText.Replace('%d', I.ToString));
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

procedure TDLV290AssertGrowthTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v290growth');
  FFx.Put('chain\Chain.pas', 'unit Chain;' + LF + LF + 'interface' + LF + LF + 'function Work(const pA: string): string;' + LF + LF +
    'implementation' + LF + LF + 'function Work(const pA: string): string;' + LF + 'begin' + LF + '  Result := pA' +
    Repeated(LF + '    + ''part%d'' + pA', LITERALS) + ';' + LF + 'end;' + LF + LF + 'end.' + LF);
  FFx.Put('kinds\Kinds.pas', 'unit Kinds;' + LF + LF + 'interface' + LF + LF + 'resourcestring' + LF + '  R = ''kindres %s'';' + LF + 'const' + LF +
    '  C = ''kindconst %s'';' + LF + LF + 'implementation' + LF + LF + 'procedure Work;' + LF + 'const' + LF + '  L = ''kindlocal'';' + LF + 'begin' + LF +
    '  Writeln(''kindformat %s'');' + LF + '  Writeln(''kindplain'');' + LF + 'end;' + LF + LF + 'end.' + LF);
  FFx.Put('vars\Vars.pas', 'unit Vars;' + LF + LF + 'interface' + LF + LF + 'var' + LF + Repeated('  G%d: Integer;' + LF, VARIABLES) + LF +
    'implementation' + LF + LF + Repeated('procedure P%d;' + LF + 'begin' + LF + '  G%d := 1;' + LF + 'end;' + LF + LF, VARIABLES) + 'end.' + LF);
end;

procedure TDLV290AssertGrowthTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV290AssertGrowthTest.Index_LongLiteralChain_Ends;
begin
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', FFx.P('chain'), '--db', FFx.P('chain.sqlite'), '--library-db', 'none'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Ran.ExitCode, Ran.StdErr);
  var Asked: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['sql', '--db', FFx.P('chain.sqlite'), '--json', '--query',
    'select count(*) from string_literals where kind = ''literal'''], FFx.Work, RUN_MS);
  Assert.Contains(Asked.StdOut, LITERALS.ToString, Asked.StdOut + Asked.StdErr);
end;

procedure TDLV290AssertGrowthTest.Index_LiteralKinds_AreThoseOfTheSection;
begin
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', FFx.P('kinds'), '--db', FFx.P('kinds.sqlite'), '--library-db', 'none'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Ran.ExitCode, Ran.StdErr);
  var Asked: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['sql', '--db', FFx.P('kinds.sqlite'), '--json', '--query',
    'select group_concat(kind || ''='' || text, '';'') from (select kind, text from string_literals where text like ''kind%'' order by start_line)'], FFx.Work, RUN_MS);
  Assert.Contains(Asked.StdOut, 'resourcestring=kindres %s;const=kindconst %s;const=kindlocal;format=kindformat %s;literal=kindplain', Asked.StdOut + Asked.StdErr);
end;

procedure TDLV290AssertGrowthTest.Lint_ManyGlobalVariables_Ends;
begin
  var Made: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', FFx.P('vars'), '--db', FFx.P('vars.sqlite'), '--library-db', 'none'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Made.ExitCode, Made.StdErr);
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['lint-all', '--db', FFx.P('vars.sqlite'), '--library-db', 'none', '--no-reindex', '--quiet',
    '--rule', 'mutable-global-variable'], FFx.Work, RUN_MS);
  Assert.Contains(Ran.StdOut, 'G4000', Ran.StdErr);
  Assert.Contains(Ran.StdOut, 'Only P4000 writes it');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290AssertGrowthTest);

end.
