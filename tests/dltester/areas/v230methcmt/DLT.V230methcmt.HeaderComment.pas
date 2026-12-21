unit DLT.V230methcmt.HeaderComment;

/// <summary>Lane METHCMT (2.3, extraction): a comment inside a method implementation header's dotted name --
/// `procedure TFoo.{ IFooV1 }Bar;`, before the dot, between nested class names, a paren-star or a line comment --
/// no longer hides the body from its routine: the calls in that body name the method as their enclosing symbol,
/// exactly as under a header without the comment.</summary>
/// <remarks>Fixture tests\dltester\areas\v230methcmt\fixtures\cmt (uCmt = the INBOX repro, uCmt2 = the variants) is
/// copied to a scratch folder and indexed into a scratch DB. Every fixture line tagged `ENC:Q` must hold a call whose
/// enclosing symbol has qualified name Q. Positive controls: `TFoo.Baz` and the nested `TFoo.TBar.Ctl` (no comment,
/// right before the fix too). Category v230methcmt.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>A comment in a method header's name keeps the body's calls under that method.</summary>
  [TestFixture]
  [Category('v230methcmt')]
  TDLTV230MethcmtHeaderCommentTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V230MethcmtCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.TwinKit;

const
  CReproLine = 14; // uCmt.pas: the X call inside the commented TFoo.Bar header (INBOX repro)
  CControlLine = 18; // uCmt.pas: the X call inside the plain TFoo.Baz header
  CTaggedLines = 5; // uCmt2.pas: lines tagged ENC:
  CSql = 'SELECT r.start_line, r.name_text, COALESCE(s.qualified_name, ''<null>'') FROM refs r ' +
    'LEFT JOIN symbols s ON s.id = r.enclosing_symbol_id WHERE r.kind = ''call'' AND r.name_text IN (''X'', ''Y'') ' +
    'ORDER BY r.name_text, r.start_line';

{ The enclosing qualified name of the call named pName on pLine, or '' when there is no such row. }
function EnclAt(const pRows: TTwinRows; const pName: string; pLine: Integer): string;
begin
  Result:= '';
  for var Row in pRows.Rows do
    if SameText(Row[1], pName) and (Row[0] = IntToStr(pLine)) then Exit(Row[2]);
end;

{ "line:Q" for every uCmt2 line tagged ENC:Q. }
function TaggedKeys(const pText: string): TArray<string>;
begin
  Result:= nil;
  var Re: TRegEx:= TRegEx.Create('// ENC:([\w.]+)');
  var Lines: TArray<string>:= pText.Split([sLineBreak]);
  for var i:= 0 to High(Lines) do
  begin
    var M: TMatch:= Re.Match(Lines[i]);
    if M.Success then Result:= Result + [IntToStr(i + 1) + ':' + M.Groups[1].Value];
  end;
end;

procedure TDLTV230MethcmtHeaderCommentTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v230methcmt');
  try
    var Src: string:= Fx.P('cmt');
    Fx.CopyFixture('tests\dltester\areas\v230methcmt\fixtures\cmt', 'cmt');
    var Db: string:= Fx.P('cmt.sqlite');
    TT3.Go(Fx, ['index', Src, '--db', Db]);
    FRec.Add('x0 fixture indexed', TFile.Exists(Db), '');
    var Rows: TTwinRows:= TT3.Sql(Fx, Db, CSql);
    var Got: TArray<string>:= nil;
    for var Row in Rows.Rows do Got:= Got + [Row[1] + '@' + Row[0] + ':' + Row[2]];
    var Detail: string:= '(rows: ' + TTwinKit.Join(Got) + ')';
    FRec.Add('x1 positive control: the call under plain TFoo.Baz is enclosed by uCmt.TFoo.Baz',
      EnclAt(Rows, 'X', CControlLine) = 'uCmt.TFoo.Baz', Detail);
    FRec.Add('x2 INBOX repro: the call under TFoo.{ IFooV1 }Bar is enclosed by uCmt.TFoo.Bar',
      EnclAt(Rows, 'X', CReproLine) = 'uCmt.TFoo.Bar', Detail);
    var Want: TArray<string>:= TaggedKeys(TFile.ReadAllText(TPath.Combine(Src, 'uCmt2.pas')));
    var Have: TArray<string>:= nil;
    for var Row in Rows.Rows do
      if SameText(Row[1], 'Y') then Have:= Have + [Row[0] + ':' + Row[2]];
    var CheckTag: TFunc<string, Boolean>:=
      function(pQName: string): Boolean
      begin
        Result:= False;
        for var W in Want do
          if W.EndsWith(':' + pQName) then Exit(TTwinKit.Has(Have, W));
      end;
    var D2: string:= '(got: ' + TTwinKit.Join(Have) + '; want: ' + TTwinKit.Join(Want) + ')';
    FRec.Add('x3 positive control: the call under plain nested TFoo.TBar.Ctl is enclosed by it',
      CheckTag('uCmt2.TFoo.TBar.Ctl'), D2);
    FRec.Add('x4 a brace comment before the dot (TFoo{ c }.Qux)', CheckTag('uCmt2.TFoo.Qux'), D2);
    FRec.Add('x5 a brace comment between nested class names (TFoo.{ c }TBar.Baz)', CheckTag('uCmt2.TFoo.TBar.Baz'), D2);
    FRec.Add('x6 a paren-star comment after the dot (TFoo.(* c *)Quux)', CheckTag('uCmt2.TFoo.Quux'), D2);
    FRec.Add('x7 a line comment after the dot, name on the next line', CheckTag('uCmt2.TFoo.Line'), D2);
    FRec.Add('x8 every tagged uCmt2 line holds exactly its row (5 = 5)', (Length(Want) = CTaggedLines) and
      (Length(TTwinKit.Minus(Want, Have)) = 0) and (Length(TTwinKit.Minus(Have, Want)) = 0), D2);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV230MethcmtHeaderCommentTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV230MethcmtHeaderCommentTest.V230MethcmtCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V230MethcmtCheck', ['x0 fixture indexed',
    'x1 positive control: the call under plain TFoo.Baz is enclosed by uCmt.TFoo.Baz',
    'x2 INBOX repro: the call under TFoo.{ IFooV1 }Bar is enclosed by uCmt.TFoo.Bar',
    'x3 positive control: the call under plain nested TFoo.TBar.Ctl is enclosed by it',
    'x4 a brace comment before the dot (TFoo{ c }.Qux)',
    'x5 a brace comment between nested class names (TFoo.{ c }TBar.Baz)',
    'x6 a paren-star comment after the dot (TFoo.(* c *)Quux)',
    'x7 a line comment after the dot, name on the next line',
    'x8 every tagged uCmt2 line holds exactly its row (5 = 5)']);
  TDUnitX.RegisterTestFixture(TDLTV230MethcmtHeaderCommentTest);

end.
