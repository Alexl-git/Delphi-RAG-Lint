unit DLT.V250querytextdir25.DirLiteral;

/// <summary>2.5 QUERYTEXTDIR25 (INBOX-query-text-misses-directive-literals): a string literal whose text is a compiler
/// directive ('{$DEFINE X}', '(*$X*)') is stored and found by query --text. The INBOX miss was a filter, not the
/// directive: a literal declared in a const section has kind const, so `--kind literal` correctly leaves it out.
/// c1 a method-body literal '{$DEFINE ..}' is found (kind literal); c2 a '(*$..*)' body literal is found; c3 a const
/// literal '{$REGION ..' is found without --kind; c4 the same const literal is NOT a kind literal row (documented
/// kinds); c5 control: a plain literal is found; c6 a real directive outside a string is not returned as a literal.</summary>
/// <remarks>6 checks -> 6 tests, 1:1. Spawned engine on a scratch index of a generated fixture, never a real DB.
/// The index runs once in the fixture set-up. Category v250querytextdir25.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Directive-looking string literals are findable.</summary>
  [TestFixture]
  [Category('v250querytextdir25')]
  TDLTV250querytextdir25DirLiteralTest = class
  strict private
    FWork: string;
    FDb: string;
    function Hits(const pNeedle: string; const pKind: string): string;
  public
    /// <summary>Writes the fixture and indexes it once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>c1 a body literal holding a brace directive is a literal hit.</summary>
    [Test] procedure C1BraceDirectiveLiteralFound;
    /// <summary>c2 a body literal holding a paren-star directive is a literal hit.</summary>
    [Test] procedure C2ParenDirectiveLiteralFound;
    /// <summary>c3 a const-section literal holding a brace directive is found without --kind.</summary>
    [Test] procedure C3ConstDirectiveLiteralFound;
    /// <summary>c4 a const-section literal is kind const, so --kind literal does not return it.</summary>
    [Test] procedure C4ConstLiteralIsNotKindLiteral;
    /// <summary>c5 control: a plain literal is found.</summary>
    [Test] procedure C5PlainLiteralFound;
    /// <summary>c6 a real directive outside a string is not a literal hit.</summary>
    [Test] procedure C6RealDirectiveNotALiteral;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.FX,
  DLT.WorkDir;

const
  FIXTURE =
    'unit Dir1;' + #10 +
    'interface' + #10 +
    'const' + #10 +
    '  A_MARK = ''{$REGION ''''XQCONST '';' + #10 +
    'procedure P;' + #10 +
    'implementation' + #10 +
    '{$DEFINE XQREAL}' + #10 +
    'procedure P;' + #10 +
    'var S: string;' + #10 +
    'begin' + #10 +
    '  S:= ''{$DEFINE XQBRACE}'';' + #10 +
    '  S:= ''(*$XQPAREN*)'';' + #10 +
    '  S:= ''XQPLAIN'';' + #10 +
    'end;' + #10 +
    'end.' + #10;

function TDLTV250querytextdir25DirLiteralTest.Hits(const pNeedle: string; const pKind: string): string;
begin
  if pKind = '' then
    Result:= TDLEngine.Run(['query', '--text', pNeedle, '--substring', '--db', FDb], FWork).Both
  else
    Result:= TDLEngine.Run(['query', '--text', pNeedle, '--substring', '--kind', pKind, '--db', FDb], FWork).Both;
end;

procedure TDLTV250querytextdir25DirLiteralTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('querytextdir25');
  var Src:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'Dir1.pas'), FIXTURE);
  FDb:= TPath.Combine(FWork, 't.sqlite');
  TFX.Index(Src, FDb, FWork);
end;

procedure TDLTV250querytextdir25DirLiteralTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV250querytextdir25DirLiteralTest.C1BraceDirectiveLiteralFound;
begin
  var Out_:= Hits('XQBRACE', 'literal');
  Assert.IsTrue(Out_.Contains('{$DEFINE XQBRACE}') and Out_.Contains('Dir1.pas:11'), Out_.Trim);
end;

procedure TDLTV250querytextdir25DirLiteralTest.C2ParenDirectiveLiteralFound;
begin
  var Out_:= Hits('XQPAREN', 'literal');
  Assert.IsTrue(Out_.Contains('(*$XQPAREN*)') and Out_.Contains('Dir1.pas:12'), Out_.Trim);
end;

procedure TDLTV250querytextdir25DirLiteralTest.C3ConstDirectiveLiteralFound;
begin
  var Out_:= Hits('XQCONST', '');
  Assert.IsTrue(Out_.Contains('{$REGION') and Out_.Contains('Dir1.pas:4'), Out_.Trim);
end;

procedure TDLTV250querytextdir25DirLiteralTest.C4ConstLiteralIsNotKindLiteral;
begin
  var Out_:= Hits('XQCONST', 'literal');
  Assert.IsFalse(Out_.Contains('Dir1.pas:4'), Out_.Trim);
end;

procedure TDLTV250querytextdir25DirLiteralTest.C5PlainLiteralFound;
begin
  var Out_:= Hits('XQPLAIN', 'literal');
  Assert.IsTrue(Out_.Contains('Dir1.pas:13'), Out_.Trim);
end;

procedure TDLTV250querytextdir25DirLiteralTest.C6RealDirectiveNotALiteral;
begin
  var Out_:= Hits('XQREAL', '');
  Assert.IsFalse(Out_.Contains('Dir1.pas'), Out_.Trim);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV250querytextdir25DirLiteralTest);

end.
