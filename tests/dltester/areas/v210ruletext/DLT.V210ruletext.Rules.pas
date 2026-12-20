unit DLT.V210ruletext.Rules;

/// <summary>Tests of the 2.1 text, message and nil-test rules: one fixture per rule with hit lines and silent lines.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210ruletext')]
  TDLV210RuleTextTest = class
  public
    /// <summary>replace-without-effect: an empty pattern and a text replaced by itself are reported; a case-insensitive
    /// replacement, unreadable flags, a global and a receiver that is no string are silent.</summary>
    [Test] procedure ReplaceWithoutEffect;
    /// <summary>duplicate-dictionary-key: the second Add or AddOrSetValue of a constant key is reported; another key, a
    /// variable key, another dictionary, a use in between and a class that is no dictionary are silent.</summary>
    [Test] procedure DuplicateDictionaryKey;
    /// <summary>duplicate-dictionary-key with an index: an enum value of another unit is a constant, a function is not.</summary>
    [Test] procedure DuplicateDictionaryKeyIndexed;
    /// <summary>exception-empty-message: RTL classes and plain descendants are reported; EAbort, a class with its own
    /// constructor and an unknown class are silent.</summary>
    [Test] procedure ExceptionEmptyMessage;
    /// <summary>argument-exception-unknown-parameter: a parameter-shaped word that is nowhere in the routine is reported; a
    /// parameter, one of the enclosing routine, plain words and other exception classes are silent.</summary>
    [Test] procedure ArgumentExceptionUnknownParameter;
    /// <summary>nil-check-wrong-variable: a test of another variable after a lookup is reported; the right variable, the
    /// source of a cast and a tested variable that is used are silent.</summary>
    [Test] procedure NilCheckWrongVariable;
    /// <summary>self-nil-test: virtual, dynamic and overriding methods are reported; static methods, message handlers, final
    /// methods, sealed classes and helpers, which a nil reference can enter, are silent.</summary>
    [Test] procedure SelfNilTest;
    /// <summary>nested-comment-marker: a comment that swallowed code is reported; code commented out on purpose, repeated
    /// markers and the other kind of marker are silent.</summary>
    [Test] procedure NestedCommentMarker;
  end;

implementation

uses
  DLT.V210ruletext.Common;

const
  HIT = '// HIT';

// positive-control: replace-without-effect
procedure TDLV210RuleTextTest.ReplaceWithoutEffect;
begin
  TRuleTextFixture.Check('replace-without-effect', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'uses System.SysUtils, System.StrUtils;',
    'const',
    '  MARK = ''x'';',
    'var',
    '  G: string;',
    'procedure P(S, A, B: string; F: TReplaceFlags; R: TRegEx);',
    'begin',
    '  S:= StringReplace(S, ''a'', ''a'', [rfReplaceAll]);  // HIT',
    '  S:= System.SysUtils.StringReplace(S, '''', B, [rfReplaceAll, rfIgnoreCase]);  // HIT',
    '  S:= StringReplace(S, A, A, []);  // HIT',
    '  S:= StringReplace(S, MARK, MARK, []);  // HIT',
    '  S:= ReplaceStr(S, #13, #13);  // HIT',
    '  S:= ReplaceText(S, '''', ''b'');  // HIT',
    '  S:= S.Replace(''a'', ''a'');  // HIT',
    '  S:= S.Replace('''', ''a'', [rfReplaceAll]);  // HIT',
    '  S:= StringReplace(S, ''a'', ''A'', [rfReplaceAll]);',
    '  S:= StringReplace(S, ''a'', ''a'', [rfReplaceAll, rfIgnoreCase]);',
    '  S:= StringReplace(S, ''a'', ''a'', F);',
    '  S:= ReplaceText(S, ''a'', ''a'');',
    '  S:= StringReplace(S, ''a'', '''', [rfReplaceAll]);',
    '  S:= StringReplace(S, G, G, []);',
    '  S:= R.Replace(''a'', ''a'');',
    '  S:= StringReplace(S, A, B, []);',
    'end;',
    'end.']);
end;

// positive-control: duplicate-dictionary-key
procedure TDLV210RuleTextTest.DuplicateDictionaryKey;
begin
  TRuleTextFixture.Check('duplicate-dictionary-key', HIT, [
    'unit uFx;',
    'interface',
    'uses System.Generics.Collections;',
    'type',
    '  TE = (eA, eB);',
    '  TFoo = class',
    '    FMap: TDictionary<string, Integer>;',
    '    procedure P(D: TDictionary<string, Integer>; E: IDictionary<TE, Integer>; L: TPairs; K: string);',
    '  end;',
    'implementation',
    'const',
    '  KEY_ONE = ''one'';',
    'procedure TFoo.P(D: TDictionary<string, Integer>; E: IDictionary<TE, Integer>; L: TPairs; K: string);',
    'begin',
    '  D.Add(''a'', 1);',
    '  D.Add(''b'', 2);',
    '  K:= ''x'';',
    '  D.Add(''a'', 3);  // HIT',
    '  D.Add(''A'', 3);',
    '  D.Add(KEY_ONE, 1);',
    '  D.Add(KEY_ONE, 2);  // HIT',
    '  D.Add(K, 1);',
    '  D.Add(K, 2);',
    '  E.Add(eA, 1);',
    '  E.Add(TE.eB, 1);',
    '  E.AddOrSetValue(eA, 1);  // HIT',
    '  FMap.Add(''a'', 1);',
    '  FMap.Add(''a'', 1);  // HIT',
    '  Refill;',
    '  FMap.Add(''a'', 1);',
    '  L.Add(''a'', 1);',
    '  L.Add(''a'', 1);',
    '  D.Clear;',
    '  D.Add(''a'', 1);',
    '  if K = '''' then',
    '  begin',
    '    E.Add(eB, 1);',
    '  end;',
    '  E.Add(eB, 1);',
    'end;',
    'end.']);
end;

// positive-control: duplicate-dictionary-key
procedure TDLV210RuleTextTest.DuplicateDictionaryKeyIndexed;
begin
  TRuleTextFixture.Check('duplicate-dictionary-key', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'uses uOther, System.Generics.Collections;',
    'procedure P(D: TDictionary<Integer, Integer>);',
    'begin',
    '  D.Add(otOne, 1);',
    '  D.Add(otOne, 1);  // HIT',
    '  D.Add(NextKey, 1);',
    '  D.Add(NextKey, 1);',
    '  D.Add(Unknown, 1);',
    '  D.Add(Unknown, 1);',
    'end;',
    'end.'], [
    'unit uOther;',
    'interface',
    'type',
    '  TOther = (otOne, otTwo);',
    'function NextKey: Integer;',
    'implementation',
    'function NextKey: Integer;',
    'begin',
    '  Result:= Random(9);',
    'end;',
    'end.']);
end;

// positive-control: exception-empty-message
procedure TDLV210RuleTextTest.ExceptionEmptyMessage;
begin
  TRuleTextFixture.Check('exception-empty-message', HIT, [
    'unit uFx;',
    'interface',
    'uses System.SysUtils;',
    'type',
    '  EPlain = class(Exception);',
    '  EDeep = class(EPlain);',
    '  EOwn = class(Exception)',
    '  public',
    '    constructor Create(const AFile: string);',
    '  end;',
    '  EQuiet = class(EAbort);',
    'implementation',
    'procedure P(const S: string);',
    'begin',
    '  if S = ''1'' then raise Exception.Create('''');  // HIT',
    '  if S = ''2'' then raise System.SysUtils.EArgumentException.Create('''') at ReturnAddress;  // HIT',
    '  if S = ''3'' then raise EDeep.Create('''');  // HIT',
    '  if S = ''4'' then raise ENotSupportedException.CreateFmt('''', []);  // HIT',
    '  if S = ''5'' then raise Exception.Create(''text'');',
    '  if S = ''6'' then raise EAbort.Create('''');',
    '  if S = ''7'' then raise EQuiet.Create('''');',
    '  if S = ''8'' then raise EOwn.Create('''');',
    '  if S = ''9'' then raise EUnknown.Create('''');',
    '  if S = ''a'' then raise Exception.Create(S);',
    'end;',
    'end.']);
end;

// positive-control: argument-exception-unknown-parameter
procedure TDLV210RuleTextTest.ArgumentExceptionUnknownParameter;
begin
  TRuleTextFixture.Check('argument-exception-unknown-parameter', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'uses System.SysUtils;',
    'procedure P(AValue: TObject; pCount: Integer);',
    '  procedure Inner(AIndex: Integer);',
    '  begin',
    '    raise EArgumentException.Create(''AIndex does not fit pCount'');',
    '    raise EArgumentException.Create(''AOffset does not fit'');  // HIT',
    '  end;',
    'begin',
    '  if pCount = 1 then raise EArgumentNilException.Create(''AItem'');  // HIT',
    '  if pCount = 2 then raise EArgumentOutOfRangeException.CreateFmt(''%s is %d'', [''pSize'', pCount]);  // HIT',
    '  if pCount = 3 then raise EArgumentNilException.Create(''AValue'');',
    '  if pCount = 4 then raise EArgumentException.Create(''API and ASCII: Parameter missing, PDF, foo.AItem'');',
    '  if pCount = 5 then raise Exception.Create(''AItem'');',
    '  if pCount = 6 then raise EArgumentException.CreateRes(@SArgumentNil);',
    'end;',
    'end.']);
end;

// positive-control: nil-check-wrong-variable
procedure TDLV210RuleTextTest.NilCheckWrongVariable;
begin
  TRuleTextFixture.Check('nil-check-wrong-variable', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(X, G: TObject; Q: TDataSet);',
    'var',
    '  F: TField;',
    'begin',
    '  F:= Q.FindField(''A'');',
    '  if Assigned(G) then F.Clear;  // HIT',
    '  F:= TField(FindComponent(''A''));',
    '  if G <> nil then  // HIT',
    '  begin',
    '    F.Clear;',
    '  end;',
    '  var C:= X as TField;',
    '  if Assigned(G) then C.Clear;  // HIT',
    '  F:= Q.FindField(''A'');',
    '  if Assigned(F) then F.Clear;',
    '  F:= X as TField;',
    '  if Assigned(X) then F.Clear;',
    '  F:= Q.FindField(''A'');',
    '  if Assigned(G) then F.Assign(G);',
    '  F:= Q.FindField(''A'');',
    '  if Assigned(G) and Assigned(F) then F.Clear;',
    '  F:= Q.FindField(''A'');',
    '  if Assigned(G) then Beep;',
    '  F:= NewField;',
    '  if Assigned(G) then F.Clear;',
    'end;',
    'end.']);
end;

// positive-control: self-nil-test
procedure TDLV210RuleTextTest.SelfNilTest;
begin
  TRuleTextFixture.Check('self-nil-test', HIT, [
    'unit uFx;',
    'interface',
    'type',
    '  TFoo = class(TBase)',
    '    procedure V; virtual;',
    '    procedure D; dynamic;',
    '  public',
    '    function O: Boolean; override;',
    '    procedure S;',
    '    procedure M(var Msg: TMessage); message 1024;',
    '    procedure W(var Msg: TMessage); override;',
    '    procedure E; override; final;',
    '    procedure L; overload; virtual;',
    '    procedure L(I: Integer); overload;',
    '  end;',
    '  TShut = class sealed(TFoo)',
    '    procedure V; override;',
    '  end;',
    '  THelp = class helper for TFoo',
    '    procedure H;',
    '  end;',
    'implementation',
    'procedure TFoo.V;',
    '  procedure Inner;',
    '  begin',
    '    if Assigned(Self) then Beep;  // HIT',
    '  end;',
    'begin',
    '  if Self = nil then Exit;  // HIT',
    'end;',
    'procedure TFoo.D; begin if Self <> nil then Beep; end;  // HIT',
    'function TFoo.O: Boolean; begin Result:= Assigned(Self); end;  // HIT',
    'procedure TFoo.S; begin if Self = nil then Exit; end;',
    'procedure TFoo.M(var Msg: TMessage); begin if Self = nil then Exit; end;',
    'procedure TFoo.W(var Msg: TMessage); begin if Self = nil then Exit; end;',
    'procedure TFoo.E; begin if Self = nil then Exit; end;',
    'procedure TFoo.L; begin if Self = nil then Exit; end;',
    'procedure TFoo.L(I: Integer); begin if Self = nil then Exit; end;',
    'procedure TShut.V; begin if Self = nil then Exit; end;',
    'procedure THelp.H; begin if Self = nil then Exit; end;',
    'end.']);
end;

// positive-control: nested-comment-marker
procedure TDLV210RuleTextTest.NestedCommentMarker;
begin
  TRuleTextFixture.Check('nested-comment-marker', '// step', [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P;',
    'begin',
    '  A:= 1;  { first  // step',
    '  B:= 2;  { second }',
    '  Save;  (* first  // step',
    '  Load;',
    '  (* second *)',
    '  { A: closed by the wrong marker *)',
    '  B:= 2;',
    '  { next }',
    '  {',
    '  B:= 2;  { was commented out on purpose }',
    '  { explains the block below',
    '  B:= 2;  { and so is this }',
    '  { License text',
    '  { goes on here }',
    '  (* B:= 2;  { old }',
    '     C:= 3; *)',
    '  Go;  { text only',
    '         { more text }',
    'end;',
    'end.'], 11);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210RuleTextTest);

end.
