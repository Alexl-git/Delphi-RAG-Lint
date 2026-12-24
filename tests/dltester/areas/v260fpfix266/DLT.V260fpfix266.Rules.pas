unit DLT.V260fpfix266.Rules;

/// <summary>FPFIX26-6: ten rules that are OFF by default no longer report shapes that a reading of 1031 findings found to be
/// false. Every test holds the false shape next to a line that must still fire; a line marked `// HIT` is reported, every
/// other line is silent.</summary>
/// <remarks>The rules run by name, so the tests do not depend on their default.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One test per narrowed shape.</summary>
  [TestFixture]
  [Category('v260fpfix266')]
  TDLTV260FpFix266Test = class
  public
    /// <summary>string-equality-comparison: silent when both sides are in one letter case, through a call, a local, a function
    /// of the unit or a for-in list. A folded text against a literal of the other case, and a local a call may have written,
    /// still fire.</summary>
    [Test] procedure FoldedTextIsSilent;
    /// <summary>string-equality-comparison: silent for a value told apart by several codes of one letter case and for a
    /// command-line switch. Control text and a dataset field, one literal alone and codes in mixed case still fire.</summary>
    [Test] procedure ClosedCodeListIsSilent;
    /// <summary>magic-literal: silent inside an assertion; the same number in a condition, and a product Check, fire.</summary>
    [Test] procedure NumberInAssertionIsSilent;
    /// <summary>magic-literal: silent in a support unit of a test project; a product unit with Test in its name fires.</summary>
    [Test] procedure NumberInTestUnitIsSilent;
    /// <summary>feature-envy: silent for a class method and for a lead of three; a lead of four and no own access fire.</summary>
    [Test] procedure FeatureEnvyNeedsALead;
    /// <summary>separate-query-from-modifier: silent for a verb of doing, a write on first use and a setter returning Self;
    /// a query with a noun or adjective name that writes a field fires.</summary>
    [Test] procedure CommandsAndFirstUseAreSilent;
    /// <summary>argument-equals-default: silent for three rows of one table; a single call and a pair fire.</summary>
    [Test] procedure TableRowsAreSilent;
    /// <summary>case-without-else: silent for a character scanner and when the default is assigned above; a one-letter code
    /// (also `S[1]`), a number and a default in the other branch of an if fire.</summary>
    [Test] procedure ScannerAndDefaultAreSilent;
    /// <summary>type-alias-not-distinct: only an alias of an integer or string type fires, also through a second unit.</summary>
    [Test] procedure OnlyIdAliasesFire;
    /// <summary>weak-hash: silent for a name-based GUID and a change stamp; a file digest and a signed stamp decide nothing
    /// here: the first fires, the second belongs to weak-hash-for-secret.</summary>
    [Test] procedure GuidAndStampAreSilent;
    /// <summary>index-before-bounds-check: silent for a character test with a strict Length bound; the inclusive bound and an
    /// array of numbers fire.</summary>
    [Test] procedure LookAheadIsSilent;
    /// <summary>instability: the message does not call the class hard to change, and still names both counts.</summary>
    [Test] procedure InstabilityMessage;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir,
  DLT.V210ruletext.Common;

const
  HIT = '// HIT';
  R_STREQ = 'string-equality-comparison';
  R_MAGIC = 'magic-literal';
  R_ENVY  = 'feature-envy';
  R_ALIAS = 'type-alias-not-distinct';
  OTHER: array[0..3] of string = ('unit uOther;', 'interface', 'implementation', 'end.');

// positive-control: string-equality-comparison
procedure TDLTV260FpFix266Test.FoldedTextIsSilent;
begin
  TRuleTextFixture.Check(R_STREQ, HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'function Bare(const S: string): string;',
    'begin',
    '  if S = '''' then Exit('''');',
    '  Result:= LowerCase(Copy(S, 2, 9));',
    'end;',
    'function Raw(const S: string): string;',
    'begin',
    '  Result:= Copy(S, 2, 9);',
    'end;',
    'procedure P(const A, B: string; C: string);',
    'var',
    '  Low, Up, Mixed, Filled: string;',
    'begin',
    '  if LowerCase(A) = ''yes'' then Exit;',
    '  if A.ToLower = ''yes'' then Exit;',
    '  Low:= Trim(LowerCase(A));',
    '  if Low = ''yes'' then Exit;',
    '  Up:= UpperCase(A);',
    '  if ''YES'' = Up then Exit;',
    '  if Bare(A) = Low then Exit;',
    '  for var Item in [''and'', ''or''] do if Item = ''and'' then Exit;',
    '  C:= LowerCase(C);',
    '  if C = ''no'' then Exit;',
    '  if Low = ''Yes'' then Exit;  // HIT',
    '  if Low = Up then Exit;  // HIT',
    '  if Low = B then Exit;  // HIT',
    '  if Raw(A) = Low then Exit;  // HIT',
    '  Mixed:= LowerCase(A);',
    '  if B <> '''' then Mixed:= B;',
    '  if Mixed = ''yes'' then Exit;  // HIT',
    '  Filled:= '''';',
    '  Fill(A, Filled);',
    '  if Filled = ''yes'' then Exit;  // HIT',
    'end;',
    'procedure Q(C: string);',
    'begin',
    '  if C = ''no'' then Exit;  // HIT',
    '  C:= LowerCase(C);',
    'end;',
    'end.'], OTHER);
end;

// positive-control: string-equality-comparison
procedure TDLTV260FpFix266Test.ClosedCodeListIsSilent;
begin
  TRuleTextFixture.Check(R_STREQ, HIT, [
    'unit uFx;',
    'interface',
    'type',
    '  TRow = record',
    '    Kind: string;',
    '    Name: string;',
    '  end;',
    '  TEdit = class',
    '    Text: string;',
    '  end;',
    'implementation',
    'procedure P(const Op, One, Title: string; R: TRow; edtMode: TEdit; const Arg: string);',
    'begin',
    '  if Op = ''read'' then Exit',
    '  else if Op = ''write'' then Exit;',
    '  if R.Kind = ''TABLE'' then Exit;',
    '  if Arg = ''--width'' then Exit;',
    '  if edtMode.Text = ''Metric'' then Exit;  // HIT',
    '  if edtMode.Text = ''read'' then Exit  // HIT',
    '  else if edtMode.Text = ''write'' then Exit;  // HIT',
    '  if One = ''yes'' then Exit;  // HIT',
    '  if R.Name = ''yes'' then Exit;  // HIT',
    '  if Title = ''Yes'' then Exit;  // HIT',
    '  if Title = ''No'' then Exit;  // HIT',
    'end;',
    'procedure Q(R: TRow; edtMode: TEdit);',
    'begin',
    '  if R.Kind = ''VIEW'' then Exit;',
    '  var S:= edtMode.Text;',
    '  if S = ''on'' then Exit;  // HIT',
    '  if S = ''off'' then Exit;  // HIT',
    'end;',
    'end.'], OTHER);
end;

// positive-control: magic-literal
procedure TDLTV260FpFix266Test.NumberInAssertionIsSilent;
begin
  TRuleTextFixture.Check(R_MAGIC, HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(Retries: Integer);',
    'begin',
    '  Assert((Retries = 12) and (Retries < 40));',
    '  Assert.AreEqual<Integer>(12, Retries);',
    '  CheckEquals(12, Retries);',
    '  Check(''import'', Retries = 12);',
    '  Check(Retries > 37);  // HIT',
    '  if Retries > 37 then Exit;  // HIT',
    'end;',
    'end.']);
end;

// positive-control: magic-literal
procedure TDLTV260FpFix266Test.NumberInTestUnitIsSilent;

  procedure Lint(const pUnit: string; pCount: Integer);
  begin
    var LDir: string:= TDLWorkDir.New('v260fpfix266');
    try
      var LFile: string:= TPath.Combine(LDir, pUnit + '.pas');
      TFile.WriteAllText(LFile, 'unit ' + pUnit + ';'#13#10'interface'#13#10'implementation'#13#10'function F(A: Integer): Integer;'#13#10 +
        'begin'#13#10'  Result:= A + 37;'#13#10'end;'#13#10'end.'#13#10, TEncoding.ASCII);
      var LText: string:= TDLEngine.Run(['lint', LFile, '--rule', R_MAGIC, '--json'], LDir).StdOut;
      Assert.AreEqual<Integer>(pCount, Length(LText.Split(['"' + R_MAGIC + '"'])) - 1, pUnit + ': ' + LText);
    finally
      TDLWorkDir.Drop(LDir);
    end;
  end;

begin
  Lint('Test.Helpers.Fill', 0);
  Lint('Helpers.Fill', 1);
  Lint('TestStand', 1);
end;

// positive-control: feature-envy
procedure TDLTV260FpFix266Test.FeatureEnvyNeedsALead;
begin
  TRuleTextFixture.Check(R_ENVY, HIT, [
    'unit uFx;',
    'interface',
    'type',
    '  TTarget = class',
    '  public',
    '    procedure A;',
    '    procedure B;',
    '    procedure C;',
    '  end;',
    '  TUser = class',
    '  private',
    '    FCount: Integer;',
    '  public',
    '    class procedure Tool(T: TTarget);',
    '    procedure Near(T: TTarget);',
    '    procedure Far(T: TTarget);  // HIT',
    '    procedure Only(T: TTarget);  // HIT',
    '  end;',
    'implementation',
    'procedure TTarget.A; begin end;',
    'procedure TTarget.B; begin end;',
    'procedure TTarget.C; begin end;',
    'class procedure TUser.Tool(T: TTarget);',
    'begin',
    '  T.A; T.B; T.C; T.A; T.B; T.C;',
    'end;',
    'procedure TUser.Near(T: TTarget);',
    'begin',
    '  FCount:= 1;',
    '  T.A; T.B; T.C; T.A;',
    'end;',
    'procedure TUser.Far(T: TTarget);',
    'begin',
    '  FCount:= 1;',
    '  T.A; T.B; T.C; T.A; T.B;',
    'end;',
    'procedure TUser.Only(T: TTarget);',
    'begin',
    '  T.A; T.B; T.C;',
    'end;',
    'end.'], OTHER);
end;

// positive-control: separate-query-from-modifier
procedure TDLTV260FpFix266Test.CommandsAndFirstUseAreSilent;
begin
  TRuleTextFixture.Check('separate-query-from-modifier', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'function TFoo.NextID: Int64;',
    'begin',
    '  FContext:= 5;',
    '  Result:= FContext;',
    'end;',
    'function TFoo.Setup(A: Integer): TFoo;',
    'begin',
    '  FA:= A;',
    '  Result:= Self;',
    'end;',
    'function TFoo.IsThread(const S: string): Boolean;',
    'begin',
    '  if FReader = nil then FReader:= TReader.Create;',
    '  if not FLoaded then',
    '  begin',
    '    FLoaded:= True;',
    '    FReader.Load;',
    '  end;',
    '  var D:= FReader.Descends(S);',
    '  Result:= D = tdYes;',
    'end;',
    'function TFoo.Total: Integer;  // HIT',
    'begin',
    '  FCount:= FCount + 1;',
    '  Result:= FSum;',
    'end;',
    'function TFoo.GetName: string;  // HIT',
    'begin',
    '  if FState = nil then FOther:= 1;',
    '  Result:= FName;',
    'end;',
    'function TFoo.NewName(const S: string): string;  // HIT',
    'begin',
    '  FLast:= S;',
    '  Result:= S;',
    'end;',
    'function TFoo.RunCount: Integer;  // HIT',
    'begin',
    '  FAsked:= True;',
    '  Result:= FRuns;',
    'end;',
    'function TFoo.Parent(A: Integer): TFoo;  // HIT',
    'begin',
    '  FA:= A;',
    '  if A = 1 then Exit(FOwner);',
    '  Result:= Self;',
    'end;',
    'end.']);
end;

// positive-control: argument-equals-default
procedure TDLTV260FpFix266Test.TableRowsAreSilent;
begin
  TRuleTextFixture.Check('argument-equals-default', HIT, [
    'unit uFx;',
    'interface',
    'type',
    '  TRow = record end;',
    'function Rule(const Id: string; Enabled: Boolean = True): TRow;',
    'procedure Load(const Name: string; Deep: Boolean = True);',
    'implementation',
    'function Rule(const Id: string; Enabled: Boolean): TRow;',
    'begin',
    'end;',
    'procedure Load(const Name: string; Deep: Boolean);',
    'begin',
    'end;',
    'procedure P(L: TList<TRow>);',
    'var',
    '  A: TArray<TRow>;',
    'begin',
    '  L.Add(Rule(''a'', True));',
    '  L.Add(Rule(''b'', False));',
    '  { a comment between two rows }',
    '  L.Add(Rule(''c'', True));',
    '  A:= [Rule(''a'', True), Rule(''b'', False), Rule(''c'', True)];',
    '  Load(''x'', True);  // HIT',
    '  L.Clear;',
    '  Load(''x'', True);  // HIT',
    '  Load(''y'', True);  // HIT',
    'end;',
    'end.'], OTHER);
end;

// positive-control: case-without-else
procedure TDLTV260FpFix266Test.ScannerAndDefaultAreSilent;
begin
  TRuleTextFixture.Check('case-without-else', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'function F(const S: string; Ch: Char; Mode: Integer; R: TRow): string;',
    'var',
    '  Width: Integer;',
    'begin',
    '  case S[Mode] of',
    '    ''a'': Inc(Width);',
    '  end;',
    '  case Ch of',
    '    ''('': Inc(Width);',
    '    '')'': Dec(Width);',
    '  end;',
    '  Result:= ''error'';',
    '  if Mode > 0 then',
    '    case Mode of',
    '      1: Result:= ''one'';',
    '      2: begin Result:= ''two''; end;',
    '    end;',
    '  case R.Kind of  // HIT',
    '    ''A'': Inc(Width);',
    '    ''B'': Dec(Width);',
    '  end;',
    '  case S[1] of  // HIT',
    '    ''A'': Inc(Width);',
    '    ''B'': Dec(Width);',
    '  end;',
    '  case Mode of  // HIT',
    '    1: Result:= ''one'';',
    '    2: Width:= 2;',
    '  end;',
    '  if Mode = 9 then',
    '    Width:= 1',
    '  else',
    '    case Mode of  // HIT',
    '      1: Width:= 3;',
    '    end;',
    'end;',
    'end.']);
end;

// positive-control: type-alias-not-distinct
procedure TDLTV260FpFix266Test.OnlyIdAliasesFire;
begin
  TRuleTextFixture.Check(R_ALIAS, HIT, [
    'unit uFx;',
    'interface',
    'uses',
    '  uOther;',
    'type',
    '  TRec = record end;',
    '  TName = type string;',
    '  TPlanID = TSystID;  // HIT',
    '  TLabel = uOther.TCode;  // HIT',
    '  TTitle = TName;  // HIT',
    '  TKey = type TSystID;',
    '  TNumber = Int64;',
    '  TRecAlias = TRec;',
    '  TKindAlias = TKind;',
    '  TOtherAlias = TOtherRec;',
    '  TSystID = uOther.TSystID;',
    '  TForeign = TNobodyKnows;',
    'implementation',
    'end.'], [
    'unit uOther;',
    'interface',
    'type',
    '  TSystID = type Int64;',
    '  TText = string;',
    '  TCode = TText;',
    '  TKind = (kA, kB);',
    '  TOtherRec = record end;',
    'implementation',
    'end.']);
end;

// positive-control: weak-hash
procedure TDLTV260FpFix266Test.GuidAndStampAreSilent;
begin
  TRuleTextFixture.Check('weak-hash', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'function NameBasedGuid(const S: string): string;',
    'begin',
    '  Result:= GUIDToString(TGUID.Create(THashMD5.GetHashBytes(S)));',
    'end;',
    'procedure P(const S: string; var R: TRow);',
    'begin',
    '  R.Stamp:= THashSHA1.GetHashString(S);',
    'end;',
    'function FileDigest(const S: string): string;',
    'begin',
    '  Result:= THashSHA1.GetHashStringFromFile(S);  // HIT',
    'end;',
    'function SameContent(const A, B: string): Boolean;',
    'begin',
    '  Result:= THashMD5.GetHashString(A) = B;  // HIT',
    'end;',
    'end.']);
end;

// positive-control: index-before-bounds-check
procedure TDLTV260FpFix266Test.LookAheadIsSilent;
begin
  TRuleTextFixture.Check('index-before-bounds-check', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(const S, T: string; A: TArray<Integer>; I: Integer);',
    'begin',
    '  if (S[I] = ''.'') and (I < Length(S)) then Exit;',
    '  if (T[1] = ''$'') and (Length(T) > 1) then Exit;',
    '  if (S[I] = ''.'') and (I <= Length(S)) then Exit;  // HIT',
    '  if (S[I] = ''.'') and (Length(S) >= I) then Exit;  // HIT',
    '  if (A[I] = 0) and (I < Length(A)) then Exit;  // HIT',
    'end;',
    'end.']);
end;

procedure TDLTV260FpFix266Test.InstabilityMessage;
begin
  var LDir: string:= TDLWorkDir.New('v260fpfix266');
  try
    TFile.WriteAllText(TPath.Combine(LDir, 'uFx.pas'), string.Join(#13#10, ['unit uFx;', 'interface', 'type', '  T1 = class end;', '  T2 = class end;',
      '  T3 = class end;', '  T4 = class end;', '  T5 = class end;', '  T6 = class end;', '  TTop = class', '    F1: T1;', '    F2: T2;', '    F3: T3;',
      '    F4: T4;', '    F5: T5;', '    F6: T6;', '  end;', 'implementation', 'end.']), TEncoding.ASCII);
    var LDb: string:= TPath.Combine(LDir, 'fx.sqlite');
    Assert.AreEqual(0, TDLEngine.Run(['index', LDir, '--db', LDb], LDir).ExitCode, 'index');
    var LText: string:= TDLEngine.Run(['lint-all', '--db', LDb, '--library-db', 'none', '--rule', 'instability', '--json'], LDir).StdOut;
    Assert.IsTrue(LText.Contains('Unstable: TTop') and LText.Contains('Ce=6 efferent, Ca=0 afferent'), 'control: the class is reported: ' + LText);
    Assert.IsFalse(LText.Contains('hard to change'), 'an unstable class is the easy one to change: ' + LText);
    Assert.IsTrue(LText.Contains('keep stable code from depending on it'), LText);
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV260FpFix266Test);

end.
