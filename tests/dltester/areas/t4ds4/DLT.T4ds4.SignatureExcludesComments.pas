unit DLT.T4ds4.SignatureExcludesComments;

/// <summary>Twin of run_signature_excludes_comments.ps1: a comment inside a routine header (a line comment after a parameter, a brace or paren-star block between parameters) is not part of symbols.signature (standalone routine and method, interface and implementation, procedural type, array const); a default value (pB: Integer = 3) is kept; hover shows no dl:ok.</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1 (ids = the runner's Check names; the four "signature carries no comment" rows are named by symbol). The fixture is the runner's own tests\autotest\fixtures\sigcomment, copied into the scratch folder; every engine call is a spawned engine. Category t4ds4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_signature_excludes_comments.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds4')]
  TDLT4ds4SignatureExcludesCommentsTest = class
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
    procedure T1SigCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  FIXTURE_SYMBOLS = 7;
  IDS: array[0..8] of string = (
    'symbols rows found for the 7 fixture symbols',
    'BlockCommented: signature carries no comment',
    'LineCommented: signature carries no comment',
    'MethodWithBlock: signature carries no comment',
    'MethodWithComment: signature carries no comment',
    'positive control: default value kept (pB: Integer = 3)',
    'procedural-type signature carries no inline block comment',
    'array const value carries no trailing line comment',
    'hover LineCommented shows no dl:ok');

/// <summary>The runner's `$r[1] -notmatch '//|\{|\(\*|dl:ok'` and `-match 'pB'`.</summary>
function CleanSig(const pSig: string): Boolean;
begin
  Result:= not (pSig.Contains('//') or pSig.Contains('{') or pSig.Contains('(*') or pSig.ToLower.Contains('dl:ok')) and pSig.ToLower.Contains('pb');
end;

/// <summary>The signature cell of the first row named pName.</summary>
function SigOf(const pRows: TTwinRows; const pName: string): string;
begin
  var Ix: TArray<Integer>:= pRows.Idx(['name', pName]);
  Result:= (if Length(Ix) > 0 then pRows.Cell(Ix[0], 'signature') else '');
end;

procedure TDLT4ds4SignatureExcludesCommentsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds4sigcomment');
  try
    Fx.CopyFixture('tests\autotest\fixtures\sigcomment', 'sigcomment');
    var Db: string:= Fx.P('s.sqlite');
    TT3.Go(Fx, ['index', Fx.P('sigcomment'), '--db', Db, '--library-db', 'none']);
    var Rows: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT name, signature FROM symbols WHERE name IN (''MethodWithComment'',''MethodWithBlock'',''LineCommented'',''BlockCommented'',''DefaultValued'',''TProcWithBlock'',''ArrConst'')');
    var Hover: string:= TT3.Go(Fx, ['hover', '--qname', 'uSigComment.LineCommented', '--db', Db, '--format', 'md']).Both;
    FRec.Add(IDS[0], Rows.Count >= FIXTURE_SYMBOLS, 'rows=' + IntToStr(Rows.Count));
    var Names: TArray<string>:= ['BlockCommented', 'LineCommented', 'MethodWithBlock', 'MethodWithComment'];
    for var I: Integer:= 0 to High(Names) do
    begin
      var Has: Boolean:= Rows.Has(['name', Names[I]]);
      var Sig: string:= SigOf(Rows, Names[I]);
      FRec.Add(IDS[I + 1], Has and CleanSig(Sig), 'sig=''' + Sig + '''');
    end;
    var Dv: string:= SigOf(Rows, 'DefaultValued');
    FRec.Add(IDS[5], Dv.Contains('pB: Integer = 3'), 'sig=''' + Dv + '''');
    var Pt: string:= SigOf(Rows, 'TProcWithBlock');
    FRec.Add(IDS[6], Pt.Contains('Info: DWORD') and not (Pt.Contains('{') or Pt.Contains('(*') or Pt.Contains('//')), 'sig=''' + Pt + '''');
    var Ac: string:= SigOf(Rows, 'ArrConst');
    FRec.Add(IDS[7], (Ac.Contains('1, 2') or Ac.Contains('1,2')) and not Ac.Contains('//'), 'sig=''' + Ac + '''');
    FRec.Add(IDS[8], Hover.Contains('`pB`') and not Hover.ToLower.Contains('dl:ok'), '');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds4SignatureExcludesCommentsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds4SignatureExcludesCommentsTest.T1SigCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SigCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds4SignatureExcludesCommentsTest);

end.
