unit DLT.V260enumset26.Rules;

/// <summary>Tests of ENUMSET26: unused-enum-value is no longer silent for a whole enum because a `set of` it exists. A set is an
/// implicit use only where it is read or written by ordinal (cast, RTTI, streamed property, external parameter) or holds
/// a range (`[kA..kC]`, Low..High). A for-in header written over several lines is seen.</summary>
/// <remarks>Fixtures are written into a scratch folder, indexed, and linted with `lint-all --rule`. Category v260enumset26.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One fixture unit per shape; every unit declares `TKind = (kA, kB, kC)`.</summary>
  [TestFixture]
  [Category('v260enumset26')]
  TDLV260EnumSet26Test = class
  strict private
    FFx: TC4Fx;
    procedure Check(const pExpected, pName: string; const pDecl, pImpl: TArray<string>);
  public
    /// <summary>Creates the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A `set of TKind` with named members only: the never named kC is reported (RED on the base).</summary>
    [Test] procedure SetDeclarationDoesNotSilence;
    /// <summary>A variable declared `set of TKind` in place: kC is reported (RED on the base).</summary>
    [Test] procedure InlineSetVariableDoesNotSilence;
    /// <summary>`for K in S` yields only what was put into S: kC is reported (RED on the base).</summary>
    [Test] procedure ForInOverSetDoesNotSilence;
    /// <summary>`for K in S do if K = TKind.kA`: the type only qualifies a value there, it is not what the loop runs over (RED on the base).</summary>
    [Test] procedure ScopedValueOnLoopLineDoesNotSilence;
    /// <summary>Control: `[Low(TKind)..High(TKind)]` holds every member.</summary>
    [Test] procedure FullRangeSetSilences;
    /// <summary>Control: `[kA..kC]` holds kB, so kB is used; `[kA, kC]` does not (next test).</summary>
    [Test] procedure SetRangeNamesTheMiddle;
    /// <summary>`[kA, kC]` leaves kB out: kB is reported (RED on the base).</summary>
    [Test] procedure SetListDoesNotNameTheMiddle;
    /// <summary>Control: a case label `TKind.kA .. TKind.kC` covers kB.</summary>
    [Test] procedure ScopedCaseRangeNamesTheMiddle;
    /// <summary>Control: `Byte(S)` stores the set by ordinal.</summary>
    [Test] procedure SetCastOutSilences;
    /// <summary>Control: `Byte(S)` on a variable declared `set of TKind` in place.</summary>
    [Test] procedure InlineSetCastOutSilences;
    /// <summary>Control: `TKinds(B)` can produce any member.</summary>
    [Test] procedure SetCastInSilences;
    /// <summary>Control: a property of the set type may be streamed by name.</summary>
    [Test] procedure SetPropertySilences;
    /// <summary>Control: TypeInfo of the set type reaches the members by RTTI.</summary>
    [Test] procedure SetTypeInfoSilences;
    /// <summary>Control: a cast through an alias of the set type counts like the set type.</summary>
    [Test] procedure AliasedSetCastSilences;
    /// <summary>Control: a set parameter of an external routine mirrors a foreign header.</summary>
    [Test] procedure ExternalSetParamSilences;
    /// <summary>`for var K: TKind in` / `enumunit.` / `TKind do`: the header spans lines and still iterates the type (RED on the base).</summary>
    [Test] procedure ForInHeaderOverLinesSilences;
    /// <summary>`in (` / `TKind) do`: the parenthesis opens on the line before (RED on the base).</summary>
    [Test] procedure ForInParenthesisedOverLinesSilences;
    /// <summary>Control: a value named only by a ref the index could not bind (the using unit reaches the enum through a unit it cannot
    /// find) counts as named; kC, named nowhere, is still reported.</summary>
    [Test] procedure UnboundRefNamesTheValue;
    /// <summary>Control: a name that happens to spell a value, and binds to nothing, is no proof that the enum is used: an enum none
    /// of whose values is bound anywhere stays silent.</summary>
    [Test] procedure UnboundRefDoesNotProveTheType;
    /// <summary>Control: two units declare a set type of the same name over different enums; a use by that name cannot be told apart,
    /// so both enums stay silent.</summary>
    [Test] procedure SharedSetTypeNameStaysSilent;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4as5.Common;

{ Lints one fixture unit and compares the reported value names, comma separated, with pExpected ('' = silent). }
procedure TDLV260EnumSet26Test.Check(const pExpected, pName: string; const pDecl, pImpl: TArray<string>);
begin
  var Lines: TArray<string>:= ['unit ' + pName + ';', 'interface', 'type', '  TKind = (kA, kB, kC);'] + pDecl
    + ['implementation'] + pImpl + ['end.'];
  FFx.Put(pName + '\' + pName + '.pas', TT45.Ln(Lines));
  var Db: string:= FFx.P(pName + '.sqlite');
  var Ix: TDLProcResult:= TT45.Go(FFx, ['index', FFx.P(pName), '--db', Db]);
  Assert.AreEqual(0, Ix.ExitCode, 'index exits 0');
  Assert.Contains(Ix.StdOut + Ix.StdErr, 'parse-errors=0', 'the fixture parses');
  var R: TDLProcResult:= TT45.Go(FFx, ['lint-all', '--db', Db, '--library-db', 'none', '--rule', 'unused-enum-value']);
  var Found: TArray<string>:= nil;
  for var M: TMatch in TRegEx.Matches(R.StdOut, 'unused-enum-value: Enum value TKind\.(\w+)') do
    Found:= Found + [M.Groups[1].Value];
  Assert.AreEqual(pExpected, string.Join(',', Found), R.StdOut);
end;

procedure TDLV260EnumSet26Test.SetupFixture;
begin
  FFx:= TC4Fx.Create('v260enumset26');
end;

procedure TDLV260EnumSet26Test.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLV260EnumSet26Test.SetDeclarationDoesNotSilence;
begin
  Check('kC', 'setdecl', ['  TKinds = set of TKind;', 'procedure P(const S: TKinds);'],
    ['procedure P(const S: TKinds);', 'begin', '  if kA in S then Exit;', '  if S = [kB] then Exit;', 'end;']);
end;

procedure TDLV260EnumSet26Test.InlineSetVariableDoesNotSilence;
begin
  Check('kC', 'setvar', ['procedure P;'],
    ['procedure P;', 'var S: set of TKind;', 'begin', '  S:= [kA];', '  Include(S, kB);', 'end;']);
end;

procedure TDLV260EnumSet26Test.ForInOverSetDoesNotSilence;
begin
  Check('kC', 'setforin', ['  TKinds = set of TKind;', 'procedure P(const S: TKinds);'],
    ['procedure P(const S: TKinds);', 'var K: TKind;', 'begin', '  for K in S do', '    if K in [kA, kB] then Exit;', 'end;']);
end;

procedure TDLV260EnumSet26Test.ScopedValueOnLoopLineDoesNotSilence;
begin
  Check('kC', 'setscoped', ['  TKinds = set of TKind;', 'procedure P(const S: TKinds);'],
    ['procedure P(const S: TKinds);', 'var K: TKind;', 'begin', '  for K in S do if (K = TKind.kA) or (K = TKind.kB) then Exit;', 'end;']);
end;

procedure TDLV260EnumSet26Test.FullRangeSetSilences;
begin
  Check('', 'setfull', ['  TKinds = set of TKind;', 'procedure P(var S: TKinds);'],
    ['procedure P(var S: TKinds);', 'begin', '  S:= [Low(TKind)..High(TKind)];', '  if kA in S then Exit;', 'end;']);
end;

procedure TDLV260EnumSet26Test.SetRangeNamesTheMiddle;
begin
  Check('', 'setrange', ['  TKinds = set of TKind;', 'procedure P(var S: TKinds);'],
    ['procedure P(var S: TKinds);', 'begin', '  S:= [kA..kC];', 'end;']);
end;

procedure TDLV260EnumSet26Test.SetListDoesNotNameTheMiddle;
begin
  Check('kB', 'setlist', ['  TKinds = set of TKind;', 'procedure P(var S: TKinds);'],
    ['procedure P(var S: TKinds);', 'begin', '  S:= [kA, kC];', 'end;']);
end;

procedure TDLV260EnumSet26Test.ScopedCaseRangeNamesTheMiddle;
begin
  Check('', 'caserange', ['  TKinds = set of TKind;', 'procedure P(K: TKind; const S: TKinds);'],
    ['procedure P(K: TKind; const S: TKinds);', 'begin', '  case K of', '    TKind.kA .. TKind.kC: Exit;', '  end;', 'end;']);
end;

procedure TDLV260EnumSet26Test.SetCastOutSilences;
begin
  Check('', 'setcastout', ['  TKinds = set of TKind;', 'function F(const S: TKinds): Integer;'],
    ['function F(const S: TKinds): Integer;', 'begin', '  Result:= Byte(S);', '  if kA in S then Exit;', 'end;']);
end;

procedure TDLV260EnumSet26Test.InlineSetCastOutSilences;
begin
  Check('', 'setcastinl', ['function F: Integer;'],
    ['function F: Integer;', 'var S: set of TKind;', 'begin', '  S:= [kA];', '  Result:= Byte(S);', 'end;']);
end;

procedure TDLV260EnumSet26Test.SetCastInSilences;
begin
  Check('', 'setcastin', ['  TKinds = set of TKind;', 'function F(B: Byte): Boolean;'],
    ['function F(B: Byte): Boolean;', 'begin', '  Result:= kA in TKinds(B);', 'end;']);
end;

procedure TDLV260EnumSet26Test.SetPropertySilences;
begin
  Check('', 'setprop', ['  TKinds = set of TKind;', '  TC = class', '  private', '    FK: TKinds;', '  published', '    property K: TKinds read FK write FK;', '  end;'],
    ['procedure Q(C: TC);', 'begin', '  C.K:= [kA];', 'end;']);
end;

procedure TDLV260EnumSet26Test.SetTypeInfoSilences;
begin
  Check('', 'settypeinfo', ['  TKinds = set of TKind;', 'function F: Pointer;'],
    ['function F: Pointer;', 'begin', '  Result:= TypeInfo(TKinds);', '  if kA = kA then Exit;', 'end;']);
end;

procedure TDLV260EnumSet26Test.AliasedSetCastSilences;
begin
  Check('', 'setalias', ['  TKinds = set of TKind;', '  TAlias = TKinds;', 'function F(B: Byte): Boolean;'],
    ['function F(B: Byte): Boolean;', 'begin', '  Result:= kA in TAlias(B);', 'end;']);
end;

procedure TDLV260EnumSet26Test.ExternalSetParamSilences;
begin
  Check('', 'setext', ['  TKinds = set of TKind;', 'procedure X(S: TKinds); external ''x.dll'';', 'procedure P;'],
    ['procedure P;', 'begin', '  X([kA]);', 'end;']);
end;

procedure TDLV260EnumSet26Test.ForInHeaderOverLinesSilences;
begin
  Check('', 'forinlines', ['procedure P;'],
    ['procedure P;', 'begin', '  for var K: TKind in', '    forinlines.', '    TKind', '  do', '    if K = kA then Exit;', 'end;']);
end;

procedure TDLV260EnumSet26Test.ForInParenthesisedOverLinesSilences;
begin
  Check('', 'forinparen', ['procedure P;'],
    ['procedure P;', 'begin', '  for var K: TKind in (', '    TKind) do', '    if K = kA then Exit;', 'end;']);
end;

procedure TDLV260EnumSet26Test.UnboundRefNamesTheValue;
begin
  FFx.Put('unbound\userunit.pas', TT45.Ln(['unit userunit;', 'interface', 'uses missingunit;', 'procedure Q;', 'implementation',
    'procedure Q;', 'begin', '  Take([kB]);', 'end;', 'end.']));
  Check('kC', 'unbound', ['  TKinds = set of TKind;', 'procedure P(const S: TKinds);'],
    ['procedure P(const S: TKinds);', 'begin', '  if kA in S then Exit;', 'end;']);
end;

procedure TDLV260EnumSet26Test.UnboundRefDoesNotProveTheType;
begin
  Check('', 'spelled', ['procedure P;'], ['procedure P;', 'begin', '  Take(missingunit.Thing.kA);', '  Take(kA2);', 'end;']);
  FFx.Put('spelled2\userunit2.pas', TT45.Ln(['unit userunit2;', 'interface', 'uses missingunit;', 'procedure Q;', 'implementation',
    'procedure Q;', 'begin', '  Take([kB]);', 'end;', 'end.']));
  Check('', 'spelled2', ['  TKinds = set of TKind;', 'procedure P(const S: TKinds);'],
    ['procedure P(const S: TKinds);', 'begin', 'end;']);
end;

procedure TDLV260EnumSet26Test.SharedSetTypeNameStaysSilent;
begin
  FFx.Put('sharedset\otherset.pas', TT45.Ln(['unit otherset;', 'interface', 'type', '  TOther = (oA, oB);', '  TKinds = set of TOther;',
    'implementation', 'end.']));
  Check('', 'sharedset', ['  TKinds = set of TKind;', 'procedure P(const S: TKinds);'],
    ['procedure P(const S: TKinds);', 'begin', '  if kA in S then Exit;', 'end;']);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260EnumSet26Test);

end.