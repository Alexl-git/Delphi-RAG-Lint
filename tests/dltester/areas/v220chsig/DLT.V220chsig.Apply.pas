unit DLT.V220chsig.Apply;

/// <summary>change-signature --apply on the three gaps the 2.1 slices left: comments inside a rewritten argument or
/// parameter list, an added parameter whose name collides with a name the body already has, and method resolution
/// clauses (`procedure IFoo.Bar = Baz`).</summary>
/// <remarks>Every test writes its own fixture copy and runs the verb with --apply --no-compile-gate, then reads the bytes
/// back: a comment either travels with its argument, or the plan is refused (exit 2, `REFUSED (code)`) and every file is
/// byte for byte as it was. PlainApplyWrites is the positive control: the same fixture and flags DO write.
/// Category v220chsig.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common;

type
  /// <summary>change-signature --apply: comments, added-name collisions, resolution clauses.</summary>
  [TestFixture]
  [Category('v220chsig')]
  TDLV220chsigApplyTest = class
  strict private
    FFx: TT4e7Fx;
    FBefore: array[0..3] of string;
    function Apply(const pFlags: array of string): TC4Res;
    procedure AssertUnchanged(const pWhy: string);
  public
    /// <summary>Writes and indexes a fresh fixture project for each test.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the fixture.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Control: --apply on a routine with no comments and no collision writes the header and the call site.</summary>
    [Test] procedure PlainApplyWrites;
    /// <summary>A block comment inside an argument moves with that argument when the arguments are reordered.</summary>
    [Test] procedure BlockCommentTravelsWithItsArgument;
    /// <summary>A // comment inside a rewritten argument list refuses (comment-in-list): joined onto one line it would
    /// comment out the rest of the call. Nothing is written.</summary>
    [Test] procedure LineCommentInArgumentsRefuses;
    /// <summary>Removing an argument that carries a comment refuses (comment-in-list) instead of dropping the comment.</summary>
    [Test] procedure CommentOnRemovedArgumentRefuses;
    /// <summary>A comment inside a header's parameter list refuses (comment-in-list); the header is re-rendered from its
    /// parameters and would lose it.</summary>
    [Test] procedure CommentInHeaderRefuses;
    /// <summary>An added parameter named Result on a function refuses (bad-request): Result is the function's implicit
    /// local (E2004), even when the body never names it. The control name plans.</summary>
    [Test] procedure AddedResultOnFunctionRefuses;
    /// <summary>An added parameter named Self on a method refuses (bad-request): Self is the method's implicit local
    /// (E2004), even when the body never names it.</summary>
    [Test] procedure AddedSelfOnMethodRefuses;
    /// <summary>An added parameter named like a local variable of the body refuses at --apply; nothing is written.</summary>
    [Test] procedure AddedLocalNameRefusesAtApply;
    /// <summary>A method answering an interface member through a resolution clause refuses at --apply from the method, from
    /// the interface member, from an inherited method a subclass's clause names, and from an overload the clause picks.</summary>
    [Test] procedure ResolutionClauseRefusesAtApply;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  CRLF = #13#10;
  CFiles: array[0..3] of string = ('cs\cs.dpr', 'cs\uCsLib.pas', 'cs\uCsUse.pas', 'cs\uClause.pas');
  DPR = 'program cs;' + CRLF + CRLF + 'uses' + CRLF + '  uCsLib in ''uCsLib.pas'',' + CRLF +
    '  uCsUse in ''uCsUse.pas'',' + CRLF + '  uClause in ''uClause.pas'';' + CRLF + CRLF + 'begin' + CRLF +
    '  UseAll;' + CRLF + '  UseClause;' + CRLF + 'end.' + CRLF;
  LIB = 'unit uCsLib;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'type' + CRLF + '  TCalc = class' + CRLF +
    '  public' + CRLF +
    '    function Scale(A: Integer {count}): Integer;' + CRLF +
    '    function Mix(A, B: Integer): Integer;' + CRLF +
    '    function Mix2(A, B: Integer): Integer;' + CRLF +
    '    function Drop(A, B: Integer): Integer;' + CRLF +
    '    function Calc(A: Integer): Integer;' + CRLF +
    '    procedure Ping(A: Integer);' + CRLF +
    '    function Loc(A: Integer): Integer;' + CRLF +
    '  end;' + CRLF + CRLF + 'implementation' + CRLF + CRLF +
    'function TCalc.Scale(A: Integer {count}): Integer;' + CRLF + 'begin' + CRLF + '  Result := A * 2;' + CRLF + 'end;' + CRLF + CRLF +
    'function TCalc.Mix(A, B: Integer): Integer;' + CRLF + 'begin' + CRLF + '  Result := A + B;' + CRLF + 'end;' + CRLF + CRLF +
    'function TCalc.Mix2(A, B: Integer): Integer;' + CRLF + 'begin' + CRLF + '  Result := A - B;' + CRLF + 'end;' + CRLF + CRLF +
    'function TCalc.Drop(A, B: Integer): Integer;' + CRLF + 'begin' + CRLF + '  Result := A;' + CRLF + 'end;' + CRLF + CRLF +
    'function TCalc.Calc(A: Integer): Integer;' + CRLF + 'begin' + CRLF + '  Exit(A);' + CRLF + 'end;' + CRLF + CRLF +
    'procedure TCalc.Ping(A: Integer);' + CRLF + 'begin' + CRLF + '  Writeln(A);' + CRLF + 'end;' + CRLF + CRLF +
    'function TCalc.Loc(A: Integer): Integer;' + CRLF + 'var' + CRLF + '  pTag: Integer;' + CRLF + 'begin' + CRLF +
    '  pTag := A;' + CRLF + '  Result := pTag;' + CRLF + 'end;' + CRLF + CRLF +
    'end.' + CRLF;
  USE = 'unit uCsUse;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'procedure UseAll;' + CRLF + CRLF +
    'implementation' + CRLF + CRLF + 'uses' + CRLF + '  uCsLib;' + CRLF + CRLF + 'procedure UseAll;' + CRLF + 'var' + CRLF +
    '  C: TCalc;' + CRLF + 'begin' + CRLF + '  C := TCalc.Create;' + CRLF +
    '  Writeln(C.Scale(3));' + CRLF +
    '  Writeln(C.Mix(1 (* a *), 2 { b }));' + CRLF +
    '  Writeln(C.Mix2(1, // one' + CRLF + '    2));' + CRLF +
    '  Writeln(C.Drop(1, 2 { two }));' + CRLF +
    '  Writeln(C.Calc(1));' + CRLF +
    '  C.Ping(1);' + CRLF +
    '  Writeln(C.Loc(1));' + CRLF +
    'end;' + CRLF + CRLF + 'end.' + CRLF;
  CLAUSE = 'unit uClause;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'type' + CRLF +
    '  IPaint = interface' + CRLF + '    [''{6C1E0F59-7E4B-4B53-9C1B-2E8C1F0A1B11}'']' + CRLF +
    '    procedure Paint(N: Integer);' + CRLF + '  end;' + CRLF + CRLF +
    '  TBase = class(TInterfacedObject)' + CRLF + '  public' + CRLF + '    procedure DoPaint(N: Integer);' + CRLF + '  end;' + CRLF + CRLF +
    '  TDerived = class(TBase, IPaint)' + CRLF + '  public' + CRLF + '    procedure IPaint.Paint = DoPaint;' + CRLF + '  end;' + CRLF + CRLF +
    '  TOv = class(TInterfacedObject, IPaint)' + CRLF + '  public' + CRLF + '    procedure IPaint.Paint = Draw;' + CRLF +
    '    procedure Draw(N: Integer); overload;' + CRLF + '    procedure Draw(const S: string; K: Integer); overload;' + CRLF +
    '  end;' + CRLF + CRLF + 'procedure UseClause;' + CRLF + CRLF + 'implementation' + CRLF + CRLF +
    'procedure TBase.DoPaint(N: Integer);' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +
    'procedure TOv.Draw(N: Integer);' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +
    'procedure TOv.Draw(const S: string; K: Integer);' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF +
    'procedure UseClause;' + CRLF + 'var' + CRLF + '  B: TBase;' + CRLF + '  O: TOv;' + CRLF + 'begin' + CRLF +
    '  B := TBase.Create;' + CRLF + '  B.DoPaint(1);' + CRLF + '  O := TOv.Create;' + CRLF + '  O.Draw(2);' + CRLF +
    '  O.Draw(''x'', 1);' + CRLF + 'end;' + CRLF + CRLF + 'end.' + CRLF;

procedure TDLV220chsigApplyTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v220chsig');
  FFx.Put(CFiles[0], DPR);
  FFx.Put(CFiles[1], LIB);
  FFx.Put(CFiles[2], USE);
  FFx.Put(CFiles[3], CLAUSE);
  var Ix:= FFx.IndexProj(FFx.P('cs\cs.dpr'), FFx.P('cs.sqlite'), ['--library-db', 'none']);
  Assert.AreEqual(0, Ix.Code, 'index of the fixture project: ' + Ix.Out);
  for var I:= Low(FBefore) to High(FBefore) do FBefore[I]:= TFile.ReadAllText(FFx.P(CFiles[I]));
end;

procedure TDLV220chsigApplyTest.TearDown;
begin
  FreeAndNil(FFx);
end;

function TDLV220chsigApplyTest.Apply(const pFlags: array of string): TC4Res;
begin
  var Args: TArray<string>:= ['change-signature', '--db', FFx.P('cs.sqlite')];
  for var F in pFlags do Args:= Args + [F];
  Result:= FFx.Run(Args + ['--apply', '--no-compile-gate', '--no-backup', '--project', FFx.P('cs\cs.dpr')]);
end;

procedure TDLV220chsigApplyTest.AssertUnchanged(const pWhy: string);
begin
  for var I:= Low(FBefore) to High(FBefore) do
    Assert.AreEqual(FBefore[I], TFile.ReadAllText(FFx.P(CFiles[I])), pWhy + ': ' + CFiles[I] + ' was written');
end;

procedure TDLV220chsigApplyTest.PlainApplyWrites;
begin
  var R:= Apply(['--name', 'uCsLib.TCalc.Ping', '--add', 'pX: Integer=7']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(TFile.ReadAllText(FFx.P('cs\uCsLib.pas')), 'procedure TCalc.Ping(A: Integer; pX: Integer);', R.Out);
  Assert.Contains(TFile.ReadAllText(FFx.P('cs\uCsUse.pas')), '  C.Ping(1, 7);' + CRLF, R.Out);
end;

procedure TDLV220chsigApplyTest.BlockCommentTravelsWithItsArgument;
begin
  var R:= Apply(['--name', 'uCsLib.TCalc.Mix', '--order', 'B,A']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(TFile.ReadAllText(FFx.P('cs\uCsUse.pas')), '  Writeln(C.Mix(2 { b }, 1 (* a *)));' + CRLF, R.Out);
end;

procedure TDLV220chsigApplyTest.LineCommentInArgumentsRefuses;
begin
  var R:= Apply(['--name', 'uCsLib.TCalc.Mix2', '--order', 'B,A']);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.Contains(R.Out, 'REFUSED (comment-in-list)', R.Out);
  Assert.Contains(R.Out, 'uCsUse.pas:19', R.Out);
  AssertUnchanged('a refused plan writes nothing');
end;

procedure TDLV220chsigApplyTest.CommentOnRemovedArgumentRefuses;
begin
  var R:= Apply(['--name', 'uCsLib.TCalc.Drop', '--remove', 'B']);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.Contains(R.Out, 'REFUSED (comment-in-list)', R.Out);
  AssertUnchanged('a refused plan writes nothing');
end;

procedure TDLV220chsigApplyTest.CommentInHeaderRefuses;
begin
  var R:= Apply(['--name', 'uCsLib.TCalc.Scale', '--add', 'pF: Integer=1']);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.Contains(R.Out, 'REFUSED (comment-in-list)', R.Out);
  Assert.Contains(R.Out, 'uCsLib.pas:8', R.Out);
  AssertUnchanged('a refused plan writes nothing');
end;

procedure TDLV220chsigApplyTest.AddedResultOnFunctionRefuses;
begin
  var R:= Apply(['--name', 'uCsLib.TCalc.Calc', '--add', 'Result: Integer=1']);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.Contains(R.Out, 'REFUSED (bad-request)', R.Out);
  Assert.Contains(R.Out, 'Result', R.Out);
  AssertUnchanged('a refused plan writes nothing');
  var Ctl:= FFx.Run(['change-signature', '--db', FFx.P('cs.sqlite'), '--name', 'uCsLib.TCalc.Calc', '--add', 'pR: Integer=1']);
  Assert.AreEqual(0, Ctl.Code, 'control: another name plans: ' + Ctl.Out);
  var NoFunc:= FFx.Run(['change-signature', '--db', FFx.P('cs.sqlite'), '--name', 'uCsLib.TCalc.Ping', '--add', 'Result: Integer=1']);
  Assert.AreEqual(0, NoFunc.Code, 'a procedure has no Result: the name plans: ' + NoFunc.Out);
end;

procedure TDLV220chsigApplyTest.AddedSelfOnMethodRefuses;
begin
  var R:= Apply(['--name', 'uCsLib.TCalc.Ping', '--add', 'Self: Integer=1']);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.Contains(R.Out, 'REFUSED (bad-request)', R.Out);
  Assert.Contains(R.Out, 'Self', R.Out);
  AssertUnchanged('a refused plan writes nothing');
end;

procedure TDLV220chsigApplyTest.AddedLocalNameRefusesAtApply;
begin
  var R:= Apply(['--name', 'uCsLib.TCalc.Loc', '--add', 'pTag: Integer=1']);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.Contains(R.Out, 'REFUSED (bad-request)', R.Out);
  Assert.Contains(R.Out, 'pTag', R.Out);
  AssertUnchanged('a refused plan writes nothing');
end;

procedure TDLV220chsigApplyTest.ResolutionClauseRefusesAtApply;
const
  CTargets: array[0..3] of string = ('uClause.TBase.DoPaint', 'uClause.IPaint.Paint', 'uClause.TOv.Draw/1',
    'uClause.TOv.Draw/2');
begin
  for var T in CTargets do
  begin
    var R:= Apply(['--name', T, '--add', 'pX: Integer=1']);
    Assert.AreEqual(2, R.Code, T + ': ' + R.Out);
    Assert.Contains(R.Out, 'REFUSED (family-mismatch)', T + ': ' + R.Out);
    Assert.Contains(R.Out, 'resolution clause', T + ': ' + R.Out);
    AssertUnchanged(T + ': a refused plan writes nothing');
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220chsigApplyTest);

end.
