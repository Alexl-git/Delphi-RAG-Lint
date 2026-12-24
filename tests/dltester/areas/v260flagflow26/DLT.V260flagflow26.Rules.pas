unit DLT.V260flagflow26.Rules;

/// <summary>2.6 FLAGFLOW26: a value assigned only beside a flag, read only under the flag, is not a possible
/// unassigned use.</summary>
/// <remarks>
/// <para>not-assigned-interface: silent when the dereference runs only while a local Boolean is True that is set only
/// beside an assignment of the interface. Controls: every way the flag and the assignment can come apart.</para>
/// <para>out-param-not-set: silent when every returning path that leaves the parameter unset returns False from a
/// Boolean function. Controls: a path that returns True or an unknown value, and routines that are no Boolean
/// function.</para>
/// <para>One index of two units, one lint-all with the two rules. Category v260flagflow26.</para>
/// </remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.Paths,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>One index of the fixture units, one lint-all.</summary>
  [TestFixture]
  [Category('v260flagflow26')]
  TDLV260FlagFlow26RulesTest = class
  strict private
    FFx : TC4Fx;
    FAll: TArray<TTwinFind>;
    function Hits(const pRule, pFile, pQuoted: string): Integer;
  public
    /// <summary>Writes the units, indexes them and runs lint-all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Assigned beside the flag in a loop body, read after `if not Found then Exit`: silent.</summary>
    [Test] procedure Iface_LoopBreakGuard_Silent;
    /// <summary>Read in the then arm of the flag, as a conjunct: silent.</summary>
    [Test] procedure Iface_ThenArmGuard_Silent;
    /// <summary>Control: the flag is also set where nothing is assigned.</summary>
    [Test] procedure Iface_FlagSetOnAnotherPath_Reported;
    /// <summary>Control: the flag itself is never initialised.</summary>
    [Test] procedure Iface_FlagNotInitialised_Reported;
    /// <summary>Control: the flag starts from an expression.</summary>
    [Test] procedure Iface_FlagComputed_Reported;
    /// <summary>Control: the read runs only when the flag is False.</summary>
    [Test] procedure Iface_InvertedGuard_Reported;
    /// <summary>Control: the assignment beside the flag is to an inner variable of the same name.</summary>
    [Test] procedure Iface_RedeclaredName_Reported;
    /// <summary>Control: a nested routine sets the flag.</summary>
    [Test] procedure Iface_FlagSetInNested_Reported;
    /// <summary>Control: the flag does not guard the read.</summary>
    [Test] procedure Iface_NoGuard_Reported;
    /// <summary>Control: the guard is another flag.</summary>
    [Test] procedure Iface_OtherFlag_Reported;
    /// <summary>Control: the flag is set before the assignment, which can raise.</summary>
    [Test] procedure Iface_FlagBeforeAssign_Reported;
    /// <summary>Unset only on the path that returns False after the loop: silent.</summary>
    [Test] procedure Out_LoopExitTrue_Silent;
    /// <summary>Set in `if Result then`: silent.</summary>
    [Test] procedure Out_IfResultThenSet_Silent;
    /// <summary>Set right after `Result := True`: silent.</summary>
    [Test] procedure Out_TrueThenSet_Silent;
    /// <summary>Unset only at `Exit(False)`: silent.</summary>
    [Test] procedure Out_ExitFalseFirst_Silent;
    /// <summary>Unset only after `if not Result then Exit`: silent.</summary>
    [Test] procedure Out_NotResultExit_Silent;
    /// <summary>Control: one path returns True with the parameter unset.</summary>
    [Test] procedure Out_TrueWithoutSet_Reported;
    /// <summary>Control: Result is a comparison the assignment does not follow.</summary>
    [Test] procedure Out_UnknownResult_Reported;
    /// <summary>Control: a False Result becomes True later.</summary>
    [Test] procedure Out_FalseThenTrue_Reported;
    /// <summary>Control: set on the False path only.</summary>
    [Test] procedure Out_SetWhenFalse_Reported;
    /// <summary>Control: not a Boolean function.</summary>
    [Test] procedure Out_IntegerFunction_Reported;
    /// <summary>Control: a procedure.</summary>
    [Test] procedure Out_Procedure_Reported;
    /// <summary>Control: no path sets the parameter, though Result is always False.</summary>
    [Test] procedure Out_NeverSet_Reported;
    /// <summary>Control: an exception between `Result := True` and the assignment is swallowed.</summary>
    [Test] procedure Out_RaisedBetween_Reported;
    /// <summary>Control: a nested routine sets Result.</summary>
    [Test] procedure Out_ResultFromNested_Reported;
    /// <summary>Control: Result is passed to a var parameter.</summary>
    [Test] procedure Out_ResultByVar_Reported;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  CR = #13#10;

  IFACE_UNIT =
    'unit uIface26;' + CR +
    'interface' + CR +
    'type' + CR +
    '  IThing26 = interface' + CR +
    '    procedure Go;' + CR +
    '  end;' + CR +
    'function OpenThing(const A: Integer): IThing26;' + CR +
    'procedure LoopBreak(const AN: Integer);' + CR +
    'procedure ThenArm(const AN: Integer);' + CR +
    'procedure StrayTrueSite(const AN: Integer);' + CR +
    'procedure FlagNoInit(const AN: Integer);' + CR +
    'procedure FlagComputed(const AN: Integer);' + CR +
    'procedure WrongWay(const AN: Integer);' + CR +
    'procedure Redeclared(const AN: Integer);' + CR +
    'procedure FlagFromNested(const AN: Integer);' + CR +
    'procedure NoGuard(const AN: Integer);' + CR +
    'procedure OtherFlag(const AN: Integer);' + CR +
    'procedure FlagBeforeOpen(const AN: Integer);' + CR +
    'implementation' + CR +
    'function OpenThing(const A: Integer): IThing26;' + CR +
    'begin' + CR +
    '  Result := nil;' + CR +
    'end;' + CR +
    'procedure LoopBreak(const AN: Integer);' + CR +
    'var' + CR +
    '  ThLoop: IThing26;' + CR +
    '  I: Integer;' + CR +
    'begin' + CR +
    '  var Found: Boolean := False;' + CR +
    '  for I := 0 to AN do' + CR +
    '  begin' + CR +
    '    if I = 3 then Continue;' + CR +
    '    ThLoop := OpenThing(I);' + CR +
    '    if I < 5 then Continue;' + CR +
    '    Found := True;' + CR +
    '    Break;' + CR +
    '  end;' + CR +
    '  if not Found then' + CR +
    '  begin' + CR +
    '    Writeln(''none'');' + CR +
    '    Exit;' + CR +
    '  end;' + CR +
    '  ThLoop.Go;' + CR +
    'end;' + CR +
    'procedure ThenArm(const AN: Integer);' + CR +
    'var' + CR +
    '  ThThen: IThing26;' + CR +
    '  HasIt: Boolean;' + CR +
    'begin' + CR +
    '  HasIt := False;' + CR +
    '  if AN > 1 then' + CR +
    '  begin' + CR +
    '    ThThen := OpenThing(AN);' + CR +
    '    HasIt := True;' + CR +
    '  end;' + CR +
    '  if HasIt and (AN < 9) then ThThen.Go;' + CR +
    'end;' + CR +
    'procedure StrayTrueSite(const AN: Integer);' + CR +
    'var' + CR +
    '  ThStray: IThing26;' + CR +
    '  Found: Boolean;' + CR +
    'begin' + CR +
    '  Found := False;' + CR +
    '  if AN > 1 then' + CR +
    '  begin' + CR +
    '    ThStray := OpenThing(AN);' + CR +
    '    Found := True;' + CR +
    '  end' + CR +
    '  else if AN < 0 then' + CR +
    '    Found := True;' + CR +
    '  if not Found then Exit;' + CR +
    '  ThStray.Go;' + CR +
    'end;' + CR +
    'procedure FlagNoInit(const AN: Integer);' + CR +
    'var' + CR +
    '  ThNoInit: IThing26;' + CR +
    '  Found: Boolean;' + CR +
    'begin' + CR +
    '  if AN > 1 then' + CR +
    '  begin' + CR +
    '    ThNoInit := OpenThing(AN);' + CR +
    '    Found := True;' + CR +
    '  end;' + CR +
    '  if not Found then Exit;' + CR +
    '  ThNoInit.Go;' + CR +
    'end;' + CR +
    'procedure FlagComputed(const AN: Integer);' + CR +
    'var' + CR +
    '  ThComp: IThing26;' + CR +
    '  Found: Boolean;' + CR +
    'begin' + CR +
    '  Found := AN = 7;' + CR +
    '  if AN > 1 then' + CR +
    '  begin' + CR +
    '    ThComp := OpenThing(AN);' + CR +
    '    Found := True;' + CR +
    '  end;' + CR +
    '  if not Found then Exit;' + CR +
    '  ThComp.Go;' + CR +
    'end;' + CR +
    'procedure WrongWay(const AN: Integer);' + CR +
    'var' + CR +
    '  ThWrong: IThing26;' + CR +
    '  Found: Boolean;' + CR +
    'begin' + CR +
    '  Found := False;' + CR +
    '  if AN > 1 then' + CR +
    '  begin' + CR +
    '    ThWrong := OpenThing(AN);' + CR +
    '    Found := True;' + CR +
    '  end;' + CR +
    '  if Found then Exit;' + CR +
    '  ThWrong.Go;' + CR +
    'end;' + CR +
    'procedure Redeclared(const AN: Integer);' + CR +
    'var' + CR +
    '  ThTwice: IThing26;' + CR +
    '  Found: Boolean;' + CR +
    'begin' + CR +
    '  Found := False;' + CR +
    '  if AN > 5 then ThTwice := OpenThing(1);' + CR +
    '  if AN > 1 then' + CR +
    '  begin' + CR +
    '    var ThTwice: IThing26 := nil;' + CR +
    '    ThTwice := OpenThing(AN);' + CR +
    '    Found := True;' + CR +
    '  end;' + CR +
    '  if not Found then Exit;' + CR +
    '  ThTwice.Go;' + CR +
    'end;' + CR +
    'procedure FlagFromNested(const AN: Integer);' + CR +
    'var' + CR +
    '  ThNested: IThing26;' + CR +
    '  Found: Boolean;' + CR +
    '  procedure Mark;' + CR +
    '  begin' + CR +
    '    Found := True;' + CR +
    '  end;' + CR +
    'begin' + CR +
    '  Found := False;' + CR +
    '  if AN > 1 then' + CR +
    '  begin' + CR +
    '    ThNested := OpenThing(AN);' + CR +
    '    Found := True;' + CR +
    '  end;' + CR +
    '  if AN < 0 then Mark;' + CR +
    '  if not Found then Exit;' + CR +
    '  ThNested.Go;' + CR +
    'end;' + CR +
    'procedure NoGuard(const AN: Integer);' + CR +
    'var' + CR +
    '  ThBare: IThing26;' + CR +
    '  Found: Boolean;' + CR +
    'begin' + CR +
    '  Found := False;' + CR +
    '  if AN > 1 then' + CR +
    '  begin' + CR +
    '    ThBare := OpenThing(AN);' + CR +
    '    Found := True;' + CR +
    '  end;' + CR +
    '  if not Found then Writeln(''none'');' + CR +
    '  ThBare.Go;' + CR +
    'end;' + CR +
    'procedure OtherFlag(const AN: Integer);' + CR +
    'var' + CR +
    '  ThOther: IThing26;' + CR +
    '  Found, Ready: Boolean;' + CR +
    'begin' + CR +
    '  Found := False;' + CR +
    '  Ready := False;' + CR +
    '  if AN > 1 then' + CR +
    '  begin' + CR +
    '    ThOther := OpenThing(AN);' + CR +
    '    Found := True;' + CR +
    '  end;' + CR +
    '  if AN > 0 then Ready := True;' + CR +
    '  if Found then Writeln(''found'');' + CR +
    '  if not Ready then Exit;' + CR +
    '  ThOther.Go;' + CR +
    'end;' + CR +
    'procedure FlagBeforeOpen(const AN: Integer);' + CR +
    'var' + CR +
    '  ThLate: IThing26;' + CR +
    '  Found: Boolean;' + CR +
    'begin' + CR +
    '  Found := False;' + CR +
    '  try' + CR +
    '    Found := True;' + CR +
    '    ThLate := OpenThing(AN);' + CR +
    '  except' + CR +
    '    Writeln(''failed'');' + CR +
    '  end;' + CR +
    '  if not Found then Exit;' + CR +
    '  ThLate.Go;' + CR +
    'end;' + CR +
    'end.' + CR;

  OUT_UNIT =
    'unit uOut26;' + CR +
    'interface' + CR +
    'function LoopExitTrue(const AN: Integer; out OLoop: Integer): Boolean;' + CR +
    'function ResultThenSet(const AN: Integer; out OThen: Integer): Boolean;' + CR +
    'function TrueThenSet(const AN: Integer; out OBeside: Integer): Boolean;' + CR +
    'function ExitFalseFirst(const AN: Integer; out OExit: Integer): Boolean;' + CR +
    'function NotResultExit(const AN: Integer; out ONot: Integer): Boolean;' + CR +
    'function TrueWithoutSet(const AN: Integer; out KTrue: Integer): Boolean;' + CR +
    'function UnknownResult(const AN: Integer; out KUnknown: Integer): Boolean;' + CR +
    'function FalseThenTrue(const AN: Integer; out KLater: Integer): Boolean;' + CR +
    'function SetWhenFalse(const AN: Integer; out KInverted: Integer): Boolean;' + CR +
    'function IntResult(const AN: Integer; out KInt: Integer): Integer;' + CR +
    'procedure PlainProc(const AN: Integer; out KProc: Integer);' + CR +
    'function NeverSet(const AN: Integer; out KNever: Integer): Boolean;' + CR +
    'function RaisedBetween(const AN: Integer; out KRaise: Integer): Boolean;' + CR +
    'function ResultFromNested(const AN: Integer; out KNested: Integer): Boolean;' + CR +
    'function ResultByVar(const AN: Integer; out KByVar: Integer): Boolean;' + CR +
    'implementation' + CR +
    'function Calc(const A: Integer): Integer;' + CR +
    'begin' + CR +
    '  Result := A * 2;' + CR +
    'end;' + CR +
    'procedure Flip(var AFlag: Boolean);' + CR +
    'begin' + CR +
    '  AFlag := not AFlag;' + CR +
    'end;' + CR +
    'function LoopExitTrue(const AN: Integer; out OLoop: Integer): Boolean;' + CR +
    'var' + CR +
    '  I: Integer;' + CR +
    'begin' + CR +
    '  for I := 0 to AN do' + CR +
    '    if Calc(I) = 8 then' + CR +
    '    begin' + CR +
    '      OLoop := I;' + CR +
    '      Exit(True);' + CR +
    '    end;' + CR +
    '  Result := False;' + CR +
    'end;' + CR +
    'function ResultThenSet(const AN: Integer; out OThen: Integer): Boolean;' + CR +
    'begin' + CR +
    '  Result := AN > 0;' + CR +
    '  if Result then OThen := Calc(AN);' + CR +
    'end;' + CR +
    'function TrueThenSet(const AN: Integer; out OBeside: Integer): Boolean;' + CR +
    'begin' + CR +
    '  Result := False;' + CR +
    '  if AN > 4 then' + CR +
    '  begin' + CR +
    '    Result := True;' + CR +
    '    OBeside := AN;' + CR +
    '    Exit;' + CR +
    '  end;' + CR +
    'end;' + CR +
    'function ExitFalseFirst(const AN: Integer; out OExit: Integer): Boolean;' + CR +
    'begin' + CR +
    '  if AN < 0 then Exit(False);' + CR +
    '  OExit := AN;' + CR +
    '  Result := AN > 3;' + CR +
    'end;' + CR +
    'function NotResultExit(const AN: Integer; out ONot: Integer): Boolean;' + CR +
    'begin' + CR +
    '  Result := AN > 0;' + CR +
    '  if not Result then Exit;' + CR +
    '  ONot := AN;' + CR +
    'end;' + CR +
    'function TrueWithoutSet(const AN: Integer; out KTrue: Integer): Boolean;' + CR +
    'begin' + CR +
    '  Result := False;' + CR +
    '  if AN = 1 then Exit(True);' + CR +
    '  if AN = 2 then' + CR +
    '  begin' + CR +
    '    KTrue := AN;' + CR +
    '    Exit(True);' + CR +
    '  end;' + CR +
    'end;' + CR +
    'function UnknownResult(const AN: Integer; out KUnknown: Integer): Boolean;' + CR +
    'begin' + CR +
    '  Result := AN > 0;' + CR +
    '  if AN > 5 then KUnknown := AN;' + CR +
    'end;' + CR +
    'function FalseThenTrue(const AN: Integer; out KLater: Integer): Boolean;' + CR +
    'begin' + CR +
    '  Result := False;' + CR +
    '  if AN > 5 then KLater := AN;' + CR +
    '  if AN > 1 then Result := True;' + CR +
    'end;' + CR +
    'function SetWhenFalse(const AN: Integer; out KInverted: Integer): Boolean;' + CR +
    'begin' + CR +
    '  Result := AN > 0;' + CR +
    '  if not Result then KInverted := AN;' + CR +
    'end;' + CR +
    'function IntResult(const AN: Integer; out KInt: Integer): Integer;' + CR +
    'begin' + CR +
    '  Result := 0;' + CR +
    '  if AN > 5 then KInt := AN;' + CR +
    'end;' + CR +
    'procedure PlainProc(const AN: Integer; out KProc: Integer);' + CR +
    'begin' + CR +
    '  if AN > 5 then KProc := AN;' + CR +
    'end;' + CR +
    'function NeverSet(const AN: Integer; out KNever: Integer): Boolean;' + CR +
    'begin' + CR +
    '  Writeln(AN);' + CR +
    '  Result := False;' + CR +
    'end;' + CR +
    'function RaisedBetween(const AN: Integer; out KRaise: Integer): Boolean;' + CR +
    'begin' + CR +
    '  Result := False;' + CR +
    '  try' + CR +
    '    Result := True;' + CR +
    '    KRaise := Calc(AN);' + CR +
    '  except' + CR +
    '    Writeln(''failed'');' + CR +
    '  end;' + CR +
    'end;' + CR +
    'function ResultFromNested(const AN: Integer; out KNested: Integer): Boolean;' + CR +
    '  procedure Mark;' + CR +
    '  begin' + CR +
    '    Result := True;' + CR +
    '  end;' + CR +
    'begin' + CR +
    '  Result := False;' + CR +
    '  if AN > 5 then KNested := AN;' + CR +
    '  if AN > 1 then Mark;' + CR +
    'end;' + CR +
    'function ResultByVar(const AN: Integer; out KByVar: Integer): Boolean;' + CR +
    'begin' + CR +
    '  Result := False;' + CR +
    '  if AN > 5 then KByVar := AN;' + CR +
    '  if AN > 1 then Flip(Result);' + CR +
    'end;' + CR +
    'end.' + CR;

{ TDLV260FlagFlow26RulesTest }

procedure TDLV260FlagFlow26RulesTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v260flagflow26');
  FFx.Put('src\uIface26.pas', IFACE_UNIT);
  FFx.Put('src\uOut26.pas', OUT_UNIT);
  FFx.Put('empty.json', '{ }');
  Assert.AreEqual(0, TTwinKit.Eng(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', 'none', '--quiet']).ExitCode, 'index exit code');
  var R: TDLRunResult:= TTwinKit.Eng(FFx, ['lint-all', '--db', FFx.Db, '--config', FFx.P('empty.json'), '--quiet', '--no-budget',
    '--library-db', 'none', '--rule', 'not-assigned-interface,out-param-not-set', '--rules-dir', TDLPaths.Repo('rules'), '--json']);
  Assert.IsFalse(R.StdErr.Contains('FATAL'), R.StdErr);  { a run that dies reports nothing: every _Silent test would pass }
  FAll:= TTwinKit.FindsOf(R.StdOut);
  Assert.IsTrue(Length(FAll) > 0, 'the run reported nothing at all');
end;

procedure TDLV260FlagFlow26RulesTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV260FlagFlow26RulesTest.Hits(const pRule, pFile, pQuoted: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in FAll do
    if SameText(F.Rule, pRule) and SameText(F.FileName, pFile) and ContainsText(F.Msg, '"' + pQuoted + '"') then Inc(Result);
end;

procedure TDLV260FlagFlow26RulesTest.Iface_LoopBreakGuard_Silent;
begin
  Assert.AreEqual(0, Hits('not-assigned-interface', 'uIface26.pas', 'ThLoop'));
end;

procedure TDLV260FlagFlow26RulesTest.Iface_ThenArmGuard_Silent;
begin
  Assert.AreEqual(0, Hits('not-assigned-interface', 'uIface26.pas', 'ThThen'));
end;

procedure TDLV260FlagFlow26RulesTest.Iface_FlagSetOnAnotherPath_Reported;
begin
  Assert.AreEqual(1, Hits('not-assigned-interface', 'uIface26.pas', 'ThStray'));
end;

procedure TDLV260FlagFlow26RulesTest.Iface_FlagNotInitialised_Reported;
begin
  Assert.AreEqual(1, Hits('not-assigned-interface', 'uIface26.pas', 'ThNoInit'));
end;

procedure TDLV260FlagFlow26RulesTest.Iface_FlagComputed_Reported;
begin
  Assert.AreEqual(1, Hits('not-assigned-interface', 'uIface26.pas', 'ThComp'));
end;

procedure TDLV260FlagFlow26RulesTest.Iface_InvertedGuard_Reported;
begin
  Assert.AreEqual(1, Hits('not-assigned-interface', 'uIface26.pas', 'ThWrong'));
end;

procedure TDLV260FlagFlow26RulesTest.Iface_RedeclaredName_Reported;
begin
  Assert.AreEqual(1, Hits('not-assigned-interface', 'uIface26.pas', 'ThTwice'));
end;

procedure TDLV260FlagFlow26RulesTest.Iface_FlagSetInNested_Reported;
begin
  Assert.AreEqual(1, Hits('not-assigned-interface', 'uIface26.pas', 'ThNested'));
end;

procedure TDLV260FlagFlow26RulesTest.Iface_NoGuard_Reported;
begin
  Assert.AreEqual(1, Hits('not-assigned-interface', 'uIface26.pas', 'ThBare'));
end;

procedure TDLV260FlagFlow26RulesTest.Iface_OtherFlag_Reported;
begin
  Assert.AreEqual(1, Hits('not-assigned-interface', 'uIface26.pas', 'ThOther'));
end;

procedure TDLV260FlagFlow26RulesTest.Iface_FlagBeforeAssign_Reported;
begin
  Assert.AreEqual(1, Hits('not-assigned-interface', 'uIface26.pas', 'ThLate'));
end;

procedure TDLV260FlagFlow26RulesTest.Out_LoopExitTrue_Silent;
begin
  Assert.AreEqual(0, Hits('out-param-not-set', 'uOut26.pas', 'OLoop'));
end;

procedure TDLV260FlagFlow26RulesTest.Out_IfResultThenSet_Silent;
begin
  Assert.AreEqual(0, Hits('out-param-not-set', 'uOut26.pas', 'OThen'));
end;

procedure TDLV260FlagFlow26RulesTest.Out_TrueThenSet_Silent;
begin
  Assert.AreEqual(0, Hits('out-param-not-set', 'uOut26.pas', 'OBeside'));
end;

procedure TDLV260FlagFlow26RulesTest.Out_ExitFalseFirst_Silent;
begin
  Assert.AreEqual(0, Hits('out-param-not-set', 'uOut26.pas', 'OExit'));
end;

procedure TDLV260FlagFlow26RulesTest.Out_NotResultExit_Silent;
begin
  Assert.AreEqual(0, Hits('out-param-not-set', 'uOut26.pas', 'ONot'));
end;

procedure TDLV260FlagFlow26RulesTest.Out_TrueWithoutSet_Reported;
begin
  Assert.AreEqual(1, Hits('out-param-not-set', 'uOut26.pas', 'KTrue'));
end;

procedure TDLV260FlagFlow26RulesTest.Out_UnknownResult_Reported;
begin
  Assert.AreEqual(1, Hits('out-param-not-set', 'uOut26.pas', 'KUnknown'));
end;

procedure TDLV260FlagFlow26RulesTest.Out_FalseThenTrue_Reported;
begin
  Assert.AreEqual(1, Hits('out-param-not-set', 'uOut26.pas', 'KLater'));
end;

procedure TDLV260FlagFlow26RulesTest.Out_SetWhenFalse_Reported;
begin
  Assert.AreEqual(1, Hits('out-param-not-set', 'uOut26.pas', 'KInverted'));
end;

procedure TDLV260FlagFlow26RulesTest.Out_IntegerFunction_Reported;
begin
  Assert.AreEqual(1, Hits('out-param-not-set', 'uOut26.pas', 'KInt'));
end;

procedure TDLV260FlagFlow26RulesTest.Out_Procedure_Reported;
begin
  Assert.AreEqual(1, Hits('out-param-not-set', 'uOut26.pas', 'KProc'));
end;

procedure TDLV260FlagFlow26RulesTest.Out_NeverSet_Reported;
begin
  Assert.AreEqual(1, Hits('out-param-not-set', 'uOut26.pas', 'KNever'));
end;

procedure TDLV260FlagFlow26RulesTest.Out_RaisedBetween_Reported;
begin
  Assert.AreEqual(1, Hits('out-param-not-set', 'uOut26.pas', 'KRaise'));
end;

procedure TDLV260FlagFlow26RulesTest.Out_ResultFromNested_Reported;
begin
  Assert.AreEqual(1, Hits('out-param-not-set', 'uOut26.pas', 'KNested'));
end;

procedure TDLV260FlagFlow26RulesTest.Out_ResultByVar_Reported;
begin
  Assert.AreEqual(1, Hits('out-param-not-set', 'uOut26.pas', 'KByVar'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260FlagFlow26RulesTest);

end.
