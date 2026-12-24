unit DLT.V260leakxfer26.Rules;

/// <summary>2.6 LEAKXFER26: object-leak is silent when the first statement of a try..except hands the object to a
/// routine that always disposes of it.</summary>
/// <remarks>
/// <para>The routine is one of the same unit; it frees the argument, stores it in a field or puts it in a JSON
/// container on every path that leaves it. Controls: a routine that does so on some paths only, and a call that
/// something before it can keep from running.</para>
/// <para>One index of one unit, one lint-all with the rule. Category v260leakxfer26.</para>
/// </remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.Paths,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>One index of the fixture unit, one lint-all.</summary>
  [TestFixture]
  [Category('v260leakxfer26')]
  TDLV260LeakXfer26RulesTest = class
  strict private
    FFx : TC4Fx;
    FAll: TArray<TTwinFind>;
    function Hits(const pLocal: string): Integer;
  public
    /// <summary>Writes the unit, indexes it and runs lint-all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The callee puts the argument in a JSON object it frees: silent.</summary>
    [Test] procedure Wrapped_Silent;
    /// <summary>The callee frees the argument on every path, an early Exit included: silent.</summary>
    [Test] procedure FreedInFinally_Silent;
    /// <summary>The callee stores the argument in a field: silent.</summary>
    [Test] procedure StoredInField_Silent;
    /// <summary>Control: the callee frees the argument on one path only.</summary>
    [Test] procedure FreedOnOnePath_Reported;
    /// <summary>Control: the callee can leave before its Free.</summary>
    [Test] procedure ExitBeforeFree_Reported;
    /// <summary>Control: the callee can raise before its Free.</summary>
    [Test] procedure RaiseBeforeFree_Reported;
    /// <summary>Control: the callee frees another object through the parameter.</summary>
    [Test] procedure ParameterReplaced_Reported;
    /// <summary>Control: the callee only copies the argument to a local.</summary>
    [Test] procedure StoredInLocal_Reported;
    /// <summary>Control: the callee frees a member of the argument.</summary>
    [Test] procedure MemberFreed_Reported;
    /// <summary>Control: the callee is overloaded, one overload keeps nothing.</summary>
    [Test] procedure Overloaded_Reported;
    /// <summary>Control: a statement before the hand-over can raise.</summary>
    [Test] procedure SecondStatement_Reported;
    /// <summary>Control: another argument is a call, which can raise first.</summary>
    [Test] procedure CallInArgument_Reported;
    /// <summary>Control: a second object in the same local is never freed.</summary>
    [Test] procedure CreatedAgain_Reported;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  CR = #13#10;

  CALLEES =
    'unit uXfer26;' + CR +
    'interface' + CR +
    'type' + CR +
    '  TJSONValue = class' + CR +
    '  end;' + CR +
    '  TJSONObject = class(TJSONValue)' + CR +
    '    function AddPair(const AName: string; const AValue: TJSONValue): TJSONObject;' + CR +
    '    function ToJSON: string;' + CR +
    '  end;' + CR +
    '  TBox26 = class' + CR +
    '    procedure Fill(const A: Integer);' + CR +
    '  end;' + CR +
    '  TSrv26 = class' + CR +
    '  private' + CR +
    '    FKept: TBox26;' + CR +
    '    procedure SendWrapped(const AId: Integer; const AValue: TJSONObject);' + CR +
    '    procedure FreeAlways(const AId: Integer; const ABox: TBox26);' + CR +
    '    procedure KeepAlways(const ABox: TBox26);' + CR +
    '    procedure FreeSometimes(const ABox: TBox26);' + CR +
    '    procedure FreeAfterExit(const ABox: TBox26);' + CR +
    '    procedure FreeAfterRaise(const ABox: TBox26);' + CR +
    '    procedure FreeOther(ABox: TBox26);' + CR +
    '    procedure KeepLocal(const ABox: TBox26);' + CR +
    '    procedure FreeMember(const ABox: TBox26);' + CR +
    '    procedure Twice(const ABox: TBox26); overload;' + CR +
    '    procedure Twice(const ABox: TBox26; const A: Integer); overload;' + CR +
    '  public' + CR +
    '    procedure DoWrapped(const AId: Integer);' + CR +
    '    procedure DoFreeAlways(const AId: Integer);' + CR +
    '    procedure DoKeepAlways;' + CR +
    '    procedure DoSometimes;' + CR +
    '    procedure DoAfterExit;' + CR +
    '    procedure DoAfterRaise;' + CR +
    '    procedure DoOther;' + CR +
    '    procedure DoKeepLocal;' + CR +
    '    procedure DoFreeMember;' + CR +
    '    procedure DoOverload;' + CR +
    '    procedure DoSecond(const AId: Integer);' + CR +
    '    procedure DoArgCall(const AId: Integer);' + CR +
    '    procedure DoCreatedAgain(const AId: Integer);' + CR +
    '  end;' + CR +
    'implementation' + CR +
    'function TJSONObject.AddPair(const AName: string; const AValue: TJSONValue): TJSONObject;' + CR +
    'begin' + CR +
    '  Result := Self;' + CR +
    'end;' + CR +
    'function TJSONObject.ToJSON: string;' + CR +
    'begin' + CR +
    '  Result := '''';' + CR +
    'end;' + CR +
    'procedure TBox26.Fill(const A: Integer);' + CR +
    'begin' + CR +
    '  Writeln(A);' + CR +
    'end;' + CR +
    'function NextId(const A: Integer): Integer;' + CR +
    'begin' + CR +
    '  Result := A + 1;' + CR +
    'end;' + CR +
    'procedure TSrv26.SendWrapped(const AId: Integer; const AValue: TJSONObject);' + CR +
    'var' + CR +
    '  Reply: TJSONObject;' + CR +
    'begin' + CR +
    '  Reply := TJSONObject.Create;' + CR +
    '  try' + CR +
    '    Reply.AddPair(''id'', nil);' + CR +
    '    Reply.AddPair(''result'', AValue);' + CR +
    '    Writeln(Reply.ToJSON);' + CR +
    '  finally' + CR +
    '    Reply.Free;' + CR +
    '  end;' + CR +
    'end;' + CR +
    'procedure TSrv26.FreeAlways(const AId: Integer; const ABox: TBox26);' + CR +
    'begin' + CR +
    '  try' + CR +
    '    if AId < 0 then Exit;' + CR +
    '    ABox.Fill(AId);' + CR +
    '  finally' + CR +
    '    ABox.Free;' + CR +
    '  end;' + CR +
    'end;' + CR +
    'procedure TSrv26.KeepAlways(const ABox: TBox26);' + CR +
    'begin' + CR +
    '  FKept := ABox;' + CR +
    'end;' + CR +
    'procedure TSrv26.FreeSometimes(const ABox: TBox26);' + CR +
    'begin' + CR +
    '  if ParamCount > 1 then ABox.Free;' + CR +
    'end;' + CR +
    'procedure TSrv26.FreeAfterExit(const ABox: TBox26);' + CR +
    'begin' + CR +
    '  if ParamCount > 1 then Exit;' + CR +
    '  ABox.Free;' + CR +
    'end;' + CR +
    'procedure TSrv26.FreeAfterRaise(const ABox: TBox26);' + CR +
    'begin' + CR +
    '  if ParamCount > 1 then raise Exception.Create(''no'');' + CR +
    '  ABox.Free;' + CR +
    'end;' + CR +
    'procedure TSrv26.FreeOther(ABox: TBox26);' + CR +
    'begin' + CR +
    '  ABox := FKept;' + CR +
    '  ABox.Free;' + CR +
    'end;' + CR +
    'procedure TSrv26.KeepLocal(const ABox: TBox26);' + CR +
    'var' + CR +
    '  Mine: TBox26;' + CR +
    'begin' + CR +
    '  Mine := ABox;' + CR +
    '  Mine.Fill(1);' + CR +
    'end;' + CR +
    'procedure TSrv26.FreeMember(const ABox: TBox26);' + CR +
    'begin' + CR +
    '  ABox.Inner.Free;' + CR +
    '  Writeln(ABox);' + CR +
    'end;' + CR +
    'procedure TSrv26.Twice(const ABox: TBox26);' + CR +
    'begin' + CR +
    '  ABox.Free;' + CR +
    'end;' + CR +
    'procedure TSrv26.Twice(const ABox: TBox26; const A: Integer);' + CR +
    'begin' + CR +
    '  Writeln(A);' + CR +
    'end;' + CR;

  CALLERS =
    'procedure TSrv26.DoWrapped(const AId: Integer);' + CR +
    'var' + CR +
    '  SWrapped: TJSONObject;' + CR +
    'begin' + CR +
    '  SWrapped := TJSONObject.Create;' + CR +
    '  try' + CR +
    '    SendWrapped(AId, SWrapped);' + CR +
    '  except' + CR +
    '    on Exception do ;' + CR +
    '  end;' + CR +
    'end;' + CR +
    'procedure TSrv26.DoFreeAlways(const AId: Integer);' + CR +
    'var' + CR +
    '  SAlways: TBox26;' + CR +
    'begin' + CR +
    '  SAlways := TBox26.Create;' + CR +
    '  try' + CR +
    '    // the call is the first statement' + CR +
    '    Self.FreeAlways(AId, SAlways);' + CR +
    '    Writeln(''sent'');' + CR +
    '  except' + CR +
    '    Writeln(''failed'');' + CR +
    '  end;' + CR +
    'end;' + CR +
    'procedure TSrv26.DoKeepAlways;' + CR +
    'var' + CR +
    '  SKept: TBox26;' + CR +
    'begin' + CR +
    '  SKept := TBox26.Create;' + CR +
    '  try' + CR +
    '    KeepAlways(SKept);' + CR +
    '  except' + CR +
    '    Writeln(''failed'');' + CR +
    '  end;' + CR +
    'end;' + CR +
    'procedure TSrv26.DoSometimes;' + CR +
    'var' + CR +
    '  KSome: TBox26;' + CR +
    'begin' + CR +
    '  KSome := TBox26.Create;' + CR +
    '  try' + CR +
    '    FreeSometimes(KSome);' + CR +
    '  except' + CR +
    '    Writeln(''failed'');' + CR +
    '  end;' + CR +
    'end;' + CR +
    'procedure TSrv26.DoAfterExit;' + CR +
    'var' + CR +
    '  KExit: TBox26;' + CR +
    'begin' + CR +
    '  KExit := TBox26.Create;' + CR +
    '  try' + CR +
    '    FreeAfterExit(KExit);' + CR +
    '  except' + CR +
    '    Writeln(''failed'');' + CR +
    '  end;' + CR +
    'end;' + CR +
    'procedure TSrv26.DoAfterRaise;' + CR +
    'var' + CR +
    '  KRaise: TBox26;' + CR +
    'begin' + CR +
    '  KRaise := TBox26.Create;' + CR +
    '  try' + CR +
    '    FreeAfterRaise(KRaise);' + CR +
    '  except' + CR +
    '    Writeln(''failed'');' + CR +
    '  end;' + CR +
    'end;' + CR +
    'procedure TSrv26.DoOther;' + CR +
    'var' + CR +
    '  KOther: TBox26;' + CR +
    'begin' + CR +
    '  KOther := TBox26.Create;' + CR +
    '  try' + CR +
    '    FreeOther(KOther);' + CR +
    '  except' + CR +
    '    Writeln(''failed'');' + CR +
    '  end;' + CR +
    'end;' + CR +
    'procedure TSrv26.DoKeepLocal;' + CR +
    'var' + CR +
    '  KLocal: TBox26;' + CR +
    'begin' + CR +
    '  KLocal := TBox26.Create;' + CR +
    '  try' + CR +
    '    KeepLocal(KLocal);' + CR +
    '  except' + CR +
    '    Writeln(''failed'');' + CR +
    '  end;' + CR +
    'end;' + CR +
    'procedure TSrv26.DoFreeMember;' + CR +
    'var' + CR +
    '  KMember: TBox26;' + CR +
    'begin' + CR +
    '  KMember := TBox26.Create;' + CR +
    '  try' + CR +
    '    FreeMember(KMember);' + CR +
    '  except' + CR +
    '    Writeln(''failed'');' + CR +
    '  end;' + CR +
    'end;' + CR +
    'procedure TSrv26.DoOverload;' + CR +
    'var' + CR +
    '  KOver: TBox26;' + CR +
    'begin' + CR +
    '  KOver := TBox26.Create;' + CR +
    '  try' + CR +
    '    Twice(KOver);' + CR +
    '  except' + CR +
    '    Writeln(''failed'');' + CR +
    '  end;' + CR +
    'end;' + CR +
    'procedure TSrv26.DoSecond(const AId: Integer);' + CR +
    'var' + CR +
    '  KSecond: TBox26;' + CR +
    'begin' + CR +
    '  KSecond := TBox26.Create;' + CR +
    '  try' + CR +
    '    Writeln(NextId(AId));' + CR +
    '    KeepAlways(KSecond);' + CR +
    '  except' + CR +
    '    Writeln(''failed'');' + CR +
    '  end;' + CR +
    'end;' + CR +
    'procedure TSrv26.DoArgCall(const AId: Integer);' + CR +
    'var' + CR +
    '  KArg: TBox26;' + CR +
    'begin' + CR +
    '  KArg := TBox26.Create;' + CR +
    '  try' + CR +
    '    FreeAlways(NextId(AId), KArg);' + CR +
    '  except' + CR +
    '    Writeln(''failed'');' + CR +
    '  end;' + CR +
    'end;' + CR +
    'procedure TSrv26.DoCreatedAgain(const AId: Integer);' + CR +
    'var' + CR +
    '  KAgain: TBox26;' + CR +
    'begin' + CR +
    '  KAgain := TBox26.Create;' + CR +
    '  try' + CR +
    '    KeepAlways(KAgain);' + CR +
    '  except' + CR +
    '    Writeln(''failed'');' + CR +
    '  end;' + CR +
    '  KAgain := TBox26.Create;' + CR +
    '  KAgain.Fill(AId);' + CR +
    'end;' + CR +
    'end.' + CR;

{ TDLV260LeakXfer26RulesTest }

procedure TDLV260LeakXfer26RulesTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v260leakxfer26');
  FFx.Put('src\uXfer26.pas', CALLEES + CALLERS);
  FFx.Put('empty.json', '{ }');
  Assert.AreEqual(0, TTwinKit.Eng(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', 'none', '--quiet']).ExitCode, 'index exit code');
  var R: TDLRunResult:= TTwinKit.Eng(FFx, ['lint-all', '--db', FFx.Db, '--config', FFx.P('empty.json'), '--quiet', '--no-budget',
    '--library-db', 'none', '--rule', 'object-leak', '--rules-dir', TDLPaths.Repo('rules'), '--json']);
  Assert.IsFalse(R.StdErr.Contains('FATAL'), R.StdErr);  { a run that dies reports nothing: every _Silent test would pass }
  FAll:= TTwinKit.FindsOf(R.StdOut);
  Assert.IsTrue(Length(FAll) > 0, 'the run reported nothing at all');
end;

procedure TDLV260LeakXfer26RulesTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV260LeakXfer26RulesTest.Hits(const pLocal: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in FAll do
    if SameText(F.Rule, 'object-leak') and ContainsText(F.Msg, '"' + pLocal + '"') then Inc(Result);
end;

procedure TDLV260LeakXfer26RulesTest.Wrapped_Silent;
begin
  Assert.AreEqual(0, Hits('SWrapped'));
end;

procedure TDLV260LeakXfer26RulesTest.FreedInFinally_Silent;
begin
  Assert.AreEqual(0, Hits('SAlways'));
end;

procedure TDLV260LeakXfer26RulesTest.StoredInField_Silent;
begin
  Assert.AreEqual(0, Hits('SKept'));
end;

procedure TDLV260LeakXfer26RulesTest.FreedOnOnePath_Reported;
begin
  Assert.AreEqual(1, Hits('KSome'));
end;

procedure TDLV260LeakXfer26RulesTest.ExitBeforeFree_Reported;
begin
  Assert.AreEqual(1, Hits('KExit'));
end;

procedure TDLV260LeakXfer26RulesTest.RaiseBeforeFree_Reported;
begin
  Assert.AreEqual(1, Hits('KRaise'));
end;

procedure TDLV260LeakXfer26RulesTest.ParameterReplaced_Reported;
begin
  Assert.AreEqual(1, Hits('KOther'));
end;

procedure TDLV260LeakXfer26RulesTest.StoredInLocal_Reported;
begin
  Assert.AreEqual(1, Hits('KLocal'));
end;

procedure TDLV260LeakXfer26RulesTest.MemberFreed_Reported;
begin
  Assert.AreEqual(1, Hits('KMember'));
end;

procedure TDLV260LeakXfer26RulesTest.Overloaded_Reported;
begin
  Assert.AreEqual(1, Hits('KOver'));
end;

procedure TDLV260LeakXfer26RulesTest.SecondStatement_Reported;
begin
  Assert.AreEqual(1, Hits('KSecond'));
end;

procedure TDLV260LeakXfer26RulesTest.CallInArgument_Reported;
begin
  Assert.AreEqual(1, Hits('KArg'));
end;

procedure TDLV260LeakXfer26RulesTest.CreatedAgain_Reported;
begin
  Assert.AreEqual(1, Hits('KAgain'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260LeakXfer26RulesTest);

end.